// Tests for query relationship traversal (up / cascade) over ChildOf hierarchies.
//
// These pin down the facts the ecs_query CASCADE macro codegen depends on:
//   * the traversal flag constants survive binding as uint64 (bits 59..63)
//   * a traversed field is a pointer to a SINGLE shared value, not a per-entity
//     array -- so it must be read at [0], never at [i]
//   * cascade orders parents before children; cascade|desc reverses that
//   * a non-optional traversal term drops root entities; optional keeps them
//   * whether ecs_field_get returns null for an unset optional field
options gen2
require flecs_core
require das_test

struct TPos {
    x : double
}

struct TDepth {
    d : int
}

// ---------------------------------------------------------------------------
// Constants
// ---------------------------------------------------------------------------

// If these are ever registered as int rather than uint64, every one of them
// truncates to zero and traversal silently degrades into a plain term -- wrong
// results with no error anywhere. This case is the tripwire for that.
def test_traversal_flag_constants() {
    begin_case("traversal flag constants keep their uint64 bit values")

    CHECK(EcsSelf == (1ul << 63), "EcsSelf is bit 63")
    CHECK(EcsUp == (1ul << 62), "EcsUp is bit 62")
    CHECK(EcsTrav == (1ul << 61), "EcsTrav is bit 61")
    CHECK(EcsCascade == (1ul << 60), "EcsCascade is bit 60")
    CHECK(EcsDesc == (1ul << 59), "EcsDesc is bit 59")

    end_case()
}

def test_ecs_term_up_sets_src_and_trav() {
    begin_case("ecs_term_up writes traversal flags into src.id and sets trav")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let t = ecs_term_up(world, type<TPos>, EcsCascade, EcsChildOf, EcsAnd, EcsIn)
    CHECK(t.src.id == EcsCascade, "src.id carries the cascade flag")
    CHECK(t.trav == EcsChildOf, "trav carries the traversal relationship")

    let t2 = ecs_term_up(world, type<TPos>, EcsCascade | EcsDesc)
    CHECK(t2.src.id == (EcsCascade | EcsDesc), "src.id carries combined flags")
    CHECK(t2.trav == uint64(0), "trav defaults to 0 (flecs then uses EcsChildOf)")

    ecs_fini(world)
    end_case()
}

// ---------------------------------------------------------------------------
// Up traversal
// ---------------------------------------------------------------------------

// The load-bearing case: an up-traversed field is SHARED across the whole
// result, so ecs_field_get returns a pointer to one value. Reading it at [i]
// would run off the end. This asserts both is_self==false and the [0] read.
def test_up_reads_parent_component_at_index_zero() {
    begin_case("EcsUp: traversed field is a single shared value read at [0]")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let pos_id = ecs_component_register(world, type<TPos>)

    let parent = ecs_entity_new(world, "P")
    ecs_set(world, parent, pos_id, TPos(x = 100.0d))

    // two children of the SAME parent, so they land in one result together
    let c1 = ecs_new_w_pair(world, EcsChildOf, parent)
    ecs_set(world, c1, pos_id, TPos(x = 1.0d))
    let c2 = ecs_new_w_pair(world, EcsChildOf, parent)
    ecs_set(world, c2, pos_id, TPos(x = 2.0d))

    var terms : array<ecs_term_t>
    terms |> push(ecs_term(pos_id, EcsInOut))
    terms |> push(ecs_term_up(world, type<TPos>, EcsUp, EcsChildOf, EcsAnd, EcsIn))
    let q = ecs_query_builder(world, terms, EcsQueryCacheAuto)
    REQUIRE(q != null, "up query built successfully")

    var seen = 0
    var parent_reads_ok = true
    var it = ecs_query_iter(world, q)
    while (ecs_query_next_iter(it)) {
        CHECK(ecs_field_is_self(it, 0), "field 0 (own TPos) is self-owned")
        CHECK(!ecs_field_is_self(it, 1), "field 1 (parent TPos) is NOT self-owned")
        unsafe {
            var up = ecs_field_get(it, type<TPos>, 1)
            REQUIRE(up != null, "traversed field pointer is non-null")
            for (i in range(it.count)) {
                // every entity in this result shares the same parent value
                if (up[0].x != 100.0d) { parent_reads_ok = false; }
                seen++
            }
        }
    }

    CHECK(seen == 2, "both children matched the up query")
    CHECK(parent_reads_ok, "parent value read at [0] is the parent's, for every child")

    ecs_query_fini(q)
    ecs_fini(world)
    end_case()
}

def test_up_excludes_roots() {
    begin_case("EcsUp: a non-optional traversal term does not match roots")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let pos_id = ecs_component_register(world, type<TPos>)

    let root = ecs_entity_new(world, "Root")
    ecs_set(world, root, pos_id, TPos(x = 100.0d))
    let child = ecs_new_w_pair(world, EcsChildOf, root)
    ecs_set(world, child, pos_id, TPos(x = 1.0d))

    var terms : array<ecs_term_t>
    terms |> push(ecs_term(pos_id, EcsInOut))
    terms |> push(ecs_term_up(world, type<TPos>, EcsUp, EcsChildOf, EcsAnd, EcsIn))
    let q = ecs_query_builder(world, terms, EcsQueryCacheAuto)
    REQUIRE(q != null, "up query built successfully")

    var count = 0
    var it = ecs_query_iter(world, q)
    while (ecs_query_next_iter(it)) {
        count += it.count
    }

    CHECK(count == 1, "only the child matched; the root was excluded")

    ecs_query_fini(q)
    ecs_fini(world)
    end_case()
}

// Answers the open question behind the macro's optional codegen: for a root
// entity, is the optional traversed field null, or non-null-but-invalid?
// If ecs_field_get returns null the macro can bind the pointer directly and
// let the user null-check it; otherwise it must emit an ecs_field_is_set guard.
def test_up_optional_matches_roots_with_unset_field() {
    begin_case("EcsUp + EcsOptional: roots match and their field is unset/null")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let pos_id = ecs_component_register(world, type<TPos>)

    let root = ecs_entity_new(world, "Root")
    ecs_set(world, root, pos_id, TPos(x = 100.0d))
    let child = ecs_new_w_pair(world, EcsChildOf, root)
    ecs_set(world, child, pos_id, TPos(x = 1.0d))

    var terms : array<ecs_term_t>
    terms |> push(ecs_term(pos_id, EcsInOut))
    terms |> push(ecs_term_up(world, type<TPos>, EcsUp, EcsChildOf, EcsOptional, EcsIn))
    let q = ecs_query_builder(world, terms, EcsQueryCacheAuto)
    REQUIRE(q != null, "optional up query built successfully")

    var count = 0
    var root_field_set = true
    var root_field_null = false
    var it = ecs_query_iter(world, q)
    while (ecs_query_next_iter(it)) {
        count += it.count
        if (!ecs_field_is_set(it, 1)) {
            root_field_set = false
            unsafe {
                root_field_null = ecs_field_get(it, type<TPos>, 1) == null
            }
        }
    }

    CHECK(count == 2, "root AND child both matched the optional up query")
    CHECK(!root_field_set, "the root's traversed field reports as unset")
    CHECK(root_field_null, "ecs_field_get returns null for the unset traversed field")

    ecs_query_fini(q)
    ecs_fini(world)
    end_case()
}

def test_self_up_prefers_own_component() {
    begin_case("EcsSelf|EcsUp: own component wins, else inherited from ancestor")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let pos_id = ecs_component_register(world, type<TPos>)
    let dep_id = ecs_component_register(world, type<TDepth>)

    let parent = ecs_entity_new(world, "P")
    ecs_set(world, parent, pos_id, TPos(x = 100.0d))
    ecs_set(world, parent, dep_id, TDepth(d = 0))

    // has its own TPos -> should read its own value
    let owner = ecs_new_w_pair(world, EcsChildOf, parent)
    ecs_set(world, owner, dep_id, TDepth(d = 1))
    ecs_set(world, owner, pos_id, TPos(x = 7.0d))

    // has no TPos -> should inherit the parent's
    let inheritor = ecs_new_w_pair(world, EcsChildOf, parent)
    ecs_set(world, inheritor, dep_id, TDepth(d = 2))

    var terms : array<ecs_term_t>
    terms |> push(ecs_term(dep_id, EcsIn))
    terms |> push(ecs_term_up(world, type<TPos>, EcsSelf | EcsUp, EcsChildOf, EcsAnd, EcsIn))
    let q = ecs_query_builder(world, terms, EcsQueryCacheAuto)
    REQUIRE(q != null, "self|up query built successfully")

    var owner_x = -1.0d
    var inheritor_x = -1.0d
    var it = ecs_query_iter(world, q)
    while (ecs_query_next_iter(it)) {
        let is_self = ecs_field_is_self(it, 1)
        unsafe {
            var d = ecs_field_get(it, type<TDepth>, 0)
            var p = ecs_field_get(it, type<TPos>, 1)
            for (i in range(it.count)) {
                // self-owned fields are arrays; traversed ones are single values
                let x = is_self ? p[i].x : p[0].x
                if (d[i].d == 1) { owner_x = x; }
                if (d[i].d == 2) { inheritor_x = x; }
            }
        }
    }

    CHECK(owner_x == 7.0d, "entity with its own TPos reads its own value")
    CHECK(inheritor_x == 100.0d, "entity without TPos inherits the parent's value")

    ecs_query_fini(q)
    ecs_fini(world)
    end_case()
}

// ---------------------------------------------------------------------------
// Cascade ordering
// ---------------------------------------------------------------------------

def test_cascade_orders_parents_before_children() {
    begin_case("EcsCascade: entities are visited breadth-first, parents first")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let pos_id = ecs_component_register(world, type<TPos>)
    let dep_id = ecs_component_register(world, type<TDepth>)

    // root -> mid -> leaf, each carrying its depth
    let root = ecs_entity_new(world, "Root")
    ecs_set(world, root, pos_id, TPos(x = 0.0d))
    ecs_set(world, root, dep_id, TDepth(d = 0))

    let mid = ecs_new_w_pair(world, EcsChildOf, root)
    ecs_set(world, mid, pos_id, TPos(x = 0.0d))
    ecs_set(world, mid, dep_id, TDepth(d = 1))

    let leaf = ecs_new_w_pair(world, EcsChildOf, mid)
    ecs_set(world, leaf, pos_id, TPos(x = 0.0d))
    ecs_set(world, leaf, dep_id, TDepth(d = 2))

    var terms : array<ecs_term_t>
    terms |> push(ecs_term(dep_id, EcsIn))
    terms |> push(ecs_term_up(world, type<TPos>, EcsCascade, EcsChildOf, EcsOptional, EcsIn))
    let q = ecs_query_builder(world, terms, EcsQueryCacheAuto)
    REQUIRE(q != null, "cascade query built successfully")

    var order : array<int>
    var it = ecs_query_iter(world, q)
    while (ecs_query_next_iter(it)) {
        unsafe {
            var d = ecs_field_get(it, type<TDepth>, 0)
            for (i in range(it.count)) {
                order |> push(d[i].d)
            }
        }
    }

    REQUIRE(length(order) == 3, "all three hierarchy levels matched")
    var monotonic = true
    for (i in range(1, length(order))) {
        if (order[i] < order[i - 1]) { monotonic = false; }
    }
    CHECK(monotonic, "depths are non-decreasing: parents visited before children")

    ecs_query_fini(q)
    ecs_fini(world)
    end_case()
}

def test_cascade_desc_reverses_order() {
    begin_case("EcsCascade|EcsDesc: children are visited before parents")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let pos_id = ecs_component_register(world, type<TPos>)
    let dep_id = ecs_component_register(world, type<TDepth>)

    let root = ecs_entity_new(world, "Root")
    ecs_set(world, root, pos_id, TPos(x = 0.0d))
    ecs_set(world, root, dep_id, TDepth(d = 0))

    let mid = ecs_new_w_pair(world, EcsChildOf, root)
    ecs_set(world, mid, pos_id, TPos(x = 0.0d))
    ecs_set(world, mid, dep_id, TDepth(d = 1))

    let leaf = ecs_new_w_pair(world, EcsChildOf, mid)
    ecs_set(world, leaf, pos_id, TPos(x = 0.0d))
    ecs_set(world, leaf, dep_id, TDepth(d = 2))

    var terms : array<ecs_term_t>
    terms |> push(ecs_term(dep_id, EcsIn))
    terms |> push(ecs_term_up(world, type<TPos>, EcsCascade | EcsDesc, EcsChildOf, EcsOptional, EcsIn))
    let q = ecs_query_builder(world, terms, EcsQueryCacheAuto)
    REQUIRE(q != null, "cascade|desc query built successfully")

    var order : array<int>
    var it = ecs_query_iter(world, q)
    while (ecs_query_next_iter(it)) {
        unsafe {
            var d = ecs_field_get(it, type<TDepth>, 0)
            for (i in range(it.count)) {
                order |> push(d[i].d)
            }
        }
    }

    REQUIRE(length(order) == 3, "all three hierarchy levels matched")
    var monotonic = true
    for (i in range(1, length(order))) {
        if (order[i] > order[i - 1]) { monotonic = false; }
    }
    CHECK(monotonic, "depths are non-increasing: children visited before parents")

    ecs_query_fini(q)
    ecs_fini(world)
    end_case()
}

// ---------------------------------------------------------------------------
// Regression: ecs_query_builder used to drop `oper`
// ---------------------------------------------------------------------------

// ecs_query_builder called flecs_query_desc_set_term (no oper), so an
// EcsOptional term silently behaved as EcsAnd and filtered out non-holders.
def test_query_builder_preserves_oper() {
    begin_case("ecs_query_builder preserves EcsOptional on a plain term")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let pos_id = ecs_component_register(world, type<TPos>)
    let dep_id = ecs_component_register(world, type<TDepth>)

    let both = ecs_entity_new(world, "both")
    ecs_set(world, both, dep_id, TDepth(d = 0))
    ecs_set(world, both, pos_id, TPos(x = 1.0d))

    let only_dep = ecs_entity_new(world, "only_dep")
    ecs_set(world, only_dep, dep_id, TDepth(d = 1))

    var terms : array<ecs_term_t>
    terms |> push(ecs_term(dep_id, EcsIn))
    terms |> push(ecs_term(world, type<TPos>, EcsOptional, EcsIn))
    let q = ecs_query_builder(world, terms, EcsQueryCacheAuto)
    REQUIRE(q != null, "optional query built successfully")

    var count = 0
    var it = ecs_query_iter(world, q)
    while (ecs_query_next_iter(it)) {
        count += it.count
    }

    CHECK(count == 2, "optional term matches entities with AND without the component")

    ecs_query_fini(q)
    ecs_fini(world)
    end_case()
}

// ---------------------------------------------------------------------------

[export]
def run_traversal_tests() {
    begin_suite("Query relationship traversal (up / cascade)")

    // Constants and term construction
    test_traversal_flag_constants()
    test_ecs_term_up_sets_src_and_trav()

    // Up traversal
    test_up_reads_parent_component_at_index_zero()
    test_up_excludes_roots()
    test_up_optional_matches_roots_with_unset_field()
    test_self_up_prefers_own_component()

    // Cascade ordering
    test_cascade_orders_parents_before_children()
    test_cascade_desc_reverses_order()

    // Regressions
    test_query_builder_preserves_oper()

    end_suite()
}
