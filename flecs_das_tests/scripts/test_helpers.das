// Tests for flecs_helpers.das (module flecs_boost):
//   ecs_query_builder, ecs_term (all 3 overloads), ecs_set (high-level),
//   ecs_get_mut (high-level), ecs_query_next_iter, ecs_field_get,
//   ecs_field_iter, ecs_children_each (both overloads), ecs_entity_each
options gen2
require flecs_core
require flecs_boost
require das_test

struct Pos {
    x : double
    y : double
}

struct Vel {
    x : double
    y : double
}

struct Mass {
    value : float
}

// ---------------------------------------------------------------------------
// ecs_query_builder
// ---------------------------------------------------------------------------

def test_query_builder_basic() {
    begin_case("ecs_query_builder creates query from term array")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let pos_id = ecs_component_register(world, type<Pos>)
    let vel_id = ecs_component_register(world, type<Vel>)

    var terms : array<ecs_term_t>
    terms |> push(ecs_term(pos_id))
    terms |> push(ecs_term(vel_id, EcsIn))

    let q = ecs_query_builder(world, terms, EcsQueryCacheAuto)
    REQUIRE(q != null, "ecs_query_builder returns non-null")

    // Create a matching entity
    let e = ecs_entity_new(world, "QBBasic")
    ecs_set(world, e, pos_id, Pos(x = 1.0d, y = 0.0d))
    ecs_set(world, e, vel_id, Vel(x = 0.5d, y = 0.0d))

    CHECK(ecs_query_is_true(q), "query_builder query matches entity with both components")

    ecs_query_fini(q)
    ecs_fini(world)
    end_case()
}

def test_query_builder_with_not_operator() {
    begin_case("ecs_query_builder can exclude components via EcsNot")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let pos_id  = ecs_component_register(world, type<Pos>)
    let mass_id = ecs_component_register(world, type<Mass>)

    // Query: has Pos, does NOT have Mass
    var terms : array<ecs_term_t>
    terms |> push(ecs_term(pos_id))
    terms |> push(ecs_term_t(id = mass_id, oper = int16(EcsNot)))

    let q = ecs_query_builder(world, terms, EcsQueryCacheNone)
    REQUIRE(q != null, "query_builder with EcsNot returns non-null")

    // Should NOT match (has both Pos and Mass)
    let e1 = ecs_entity_new(world, "QBNotE1")
    ecs_set(world, e1, pos_id, Pos(x = 0.0d, y = 0.0d))
    ecs_set(world, e1, mass_id, Mass(value = 1.0f))

    // Should match (has Pos, no Mass)
    let e2 = ecs_entity_new(world, "QBNotE2")
    ecs_set(world, e2, pos_id, Pos(x = 0.0d, y = 0.0d))

    var it    = ecs_query_iter(world, q)
    var count = 0
    unsafe {
        while (ecs_query_next(addr(it))) {
            count += it.count
        }
    }
    CHECK(count == 1, "EcsNot query matches only the entity without Mass")

    ecs_query_fini(q)
    ecs_fini(world)
    end_case()
}

def test_query_builder_cache_none() {
    begin_case("ecs_query_builder with EcsQueryCacheNone returns valid query")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let pos_id = ecs_component_register(world, type<Pos>)
    var terms : array<ecs_term_t>
    terms |> push(ecs_term(pos_id))

    let q = ecs_query_builder(world, terms, EcsQueryCacheNone)
    REQUIRE(q != null, "EcsQueryCacheNone query returned non-null")
    ecs_query_fini(q)

    ecs_fini(world)
    end_case()
}

// ---------------------------------------------------------------------------
// ecs_term overloads
// ---------------------------------------------------------------------------

def test_ecs_term_from_id() {
    begin_case("ecs_term(id) creates term with default inout")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let pos_id = ecs_component_register(world, type<Pos>)
    let t      = ecs_term(pos_id)

    CHECK(t.id == pos_id,                     "term id matches component")
    CHECK(int(t.inout) == EcsInOutDefault,    "default inout is EcsInOutDefault")

    ecs_fini(world)
    end_case()
}

def test_ecs_term_from_id_with_inout() {
    begin_case("ecs_term(id, inout) creates term with specified inout")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let pos_id = ecs_component_register(world, type<Pos>)
    let t      = ecs_term(pos_id, EcsIn)

    CHECK(t.id == pos_id,         "term id matches")
    CHECK(int(t.inout) == EcsIn,  "inout is EcsIn")

    ecs_fini(world)
    end_case()
}

def test_ecs_term_from_type() {
    begin_case("ecs_term(world, type<T>) registers component and creates term")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let t = ecs_term(world, type<Pos>)
    CHECK(t.id != uint64(0),                  "term id is non-zero")
    CHECK(int(t.inout) == EcsInOutDefault,    "default inout")

    ecs_fini(world)
    end_case()
}

def test_ecs_term_from_type_with_inout() {
    begin_case("ecs_term(world, type<T>, inout) creates typed term with given inout")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let t = ecs_term(world, type<Vel>, EcsOut)
    CHECK(t.id != uint64(0),      "term id is non-zero")
    CHECK(int(t.inout) == EcsOut, "inout is EcsOut")

    ecs_fini(world)
    end_case()
}

def test_ecs_term_from_type_with_oper() {
    begin_case("ecs_term(world, type<T>, oper, inout) creates term with oper and inout")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let t = ecs_term(world, type<Mass>, EcsOr, EcsIn)
    CHECK(t.id != uint64(0),      "term id is non-zero")
    CHECK(int(t.inout) == EcsIn,  "inout is EcsIn")
    CHECK(int(t.oper) == EcsOr,   "oper is EcsOr")

    ecs_fini(world)
    end_case()
}

// ---------------------------------------------------------------------------
// ecs_set (high-level — auto-register)
// ---------------------------------------------------------------------------

def test_ecs_set_auto_register() {
    begin_case("ecs_set(world, entity, value) auto-registers component and stores data")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let e = ecs_entity_new(world, "SetAutoReg")
    ecs_set(world, e, Pos(x = 7.0d, y = 8.0d))

    let pos_id = ecs_component_register(world, type<Pos>)
    let ptr    = ecs_get(world, e, pos_id, type<Pos>)
    REQUIRE(ptr != null, "ecs_get non-null after ecs_set(auto)")
    CHECK(ptr[0].x == 7.0d, "ecs_set(auto) stored x correctly")
    CHECK(ptr[0].y == 8.0d, "ecs_set(auto) stored y correctly")

    ecs_fini(world)
    end_case()
}

def test_ecs_set_overwrites_previous() {
    begin_case("ecs_set(auto) overwrites previously set value")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let e = ecs_entity_new(world, "SetOverwrite")
    ecs_set(world, e, Pos(x = 1.0d, y = 2.0d))
    ecs_set(world, e, Pos(x = 99.0d, y = 88.0d))

    let pos_id = ecs_component_register(world, type<Pos>)
    let ptr    = ecs_get(world, e, pos_id, type<Pos>)
    REQUIRE(ptr != null, "ecs_get non-null after overwrite")
    CHECK(ptr[0].x == 99.0d, "overwrite x value is visible")
    CHECK(ptr[0].y == 88.0d, "overwrite y value is visible")

    ecs_fini(world)
    end_case()
}

// ---------------------------------------------------------------------------
// ecs_get_mut (high-level — auto-register)
// ---------------------------------------------------------------------------

def test_ecs_get_mut_auto() {
    begin_case("ecs_get_mut(world, entity, type<T>) returns mutable pointer")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let e = ecs_entity_new(world, "GetMutAuto")
    ecs_set(world, e, Pos(x = 5.0d, y = 5.0d))

    let ptr = ecs_get_mut(world, e, type<Pos>)
    REQUIRE(ptr != null, "ecs_get_mut returns non-null")
    ptr[0].x = 42.0d

    let pos_id = ecs_component_register(world, type<Pos>)
    let check  = ecs_get(world, e, pos_id, type<Pos>)
    REQUIRE(check != null, "ecs_get non-null after mut write")
    CHECK(check[0].x == 42.0d, "ecs_get_mut mutation persisted")

    ecs_fini(world)
    end_case()
}

// ---------------------------------------------------------------------------
// ecs_query_next_iter
// ---------------------------------------------------------------------------

def test_ecs_query_next_iter() {
    begin_case("ecs_query_next_iter advances query iterator correctly")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let pos_id = ecs_component_register(world, type<Pos>)
    for (i in range(5)) {
        let e = ecs_entity_new(world, "NextIterE{i}")
        ecs_set(world, e, pos_id, Pos(x = double(i), y = 0.0d))
    }

    var terms : array<ecs_term_t>
    terms |> push(ecs_term(pos_id))
    let q = ecs_query_builder(world, terms, EcsQueryCacheAuto)
    REQUIRE(q != null, "query init succeeded")

    var count = 0
    var it    = ecs_query_iter(world, q)
    while (ecs_query_next_iter(it)) {
        count += it.count
    }
    CHECK(count == 5, "ecs_query_next_iter iterated all 5 entities")

    ecs_query_fini(q)
    ecs_fini(world)
    end_case()
}

def test_ecs_query_next_iter_empty() {
    begin_case("ecs_query_next_iter returns false immediately for empty query")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let pos_id = ecs_component_register(world, type<Pos>)
    var terms : array<ecs_term_t>
    terms |> push(ecs_term(pos_id))
    let q = ecs_query_builder(world, terms, EcsQueryCacheNone)
    REQUIRE(q != null, "query init succeeded")

    var count = 0
    var it    = ecs_query_iter(world, q)
    while (ecs_query_next_iter(it)) {
        count += it.count
    }
    CHECK(count == 0, "ecs_query_next_iter on empty query yields 0 entities")

    ecs_query_fini(q)
    ecs_fini(world)
    end_case()
}

// ---------------------------------------------------------------------------
// ecs_field_get
// ---------------------------------------------------------------------------

def test_ecs_field_get() {
    begin_case("ecs_field_get returns typed mutable pointer during iteration")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let pos_id = ecs_component_register(world, type<Pos>)
    let e      = ecs_entity_new(world, "FieldGetTest")
    ecs_set(world, e, pos_id, Pos(x = 3.0d, y = 4.0d))

    var terms : array<ecs_term_t>
    terms |> push(ecs_term(pos_id))
    let q = ecs_query_builder(world, terms, EcsQueryCacheNone)
    REQUIRE(q != null, "query init succeeded")

    var found = false
    var it    = ecs_query_iter(world, q)
    while (ecs_query_next_iter(it)) {
        unsafe {
            var ptr = ecs_field_get(it, type<Pos>, 0)
            for (i in range(it.count)) {
                CHECK(ptr[i].x == 3.0d, "ecs_field_get x correct")
                CHECK(ptr[i].y == 4.0d, "ecs_field_get y correct")
                found = true
            }
        }
    }
    CHECK(found, "ecs_field_get iteration found the entity")

    ecs_query_fini(q)
    ecs_fini(world)
    end_case()
}

def test_ecs_field_get_mutation() {
    begin_case("ecs_field_get pointer allows in-place mutation")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let pos_id = ecs_component_register(world, type<Pos>)
    let e      = ecs_entity_new(world, "FieldGetMut")
    ecs_set(world, e, pos_id, Pos(x = 1.0d, y = 1.0d))

    var terms : array<ecs_term_t>
    terms |> push(ecs_term(pos_id, EcsInOut))
    let q = ecs_query_builder(world, terms, EcsQueryCacheNone)
    REQUIRE(q != null, "query init succeeded")

    var it = ecs_query_iter(world, q)
    while (ecs_query_next_iter(it)) {
        unsafe {
            var ptr = ecs_field_get(it, type<Pos>, 0)
            for (i in range(it.count)) {
                ptr[i].x += 5.0d
                ptr[i].y += 10.0d
            }
        }
    }

    let check = ecs_get(world, e, pos_id, type<Pos>)
    REQUIRE(check != null, "ecs_get non-null after field_get mutation")
    CHECK(check[0].x == 6.0d,  "ecs_field_get mutation persisted x")
    CHECK(check[0].y == 11.0d, "ecs_field_get mutation persisted y")

    ecs_query_fini(q)
    ecs_fini(world)
    end_case()
}

// ---------------------------------------------------------------------------
// ecs_children_each
// ---------------------------------------------------------------------------

def test_ecs_children_each_with_parent() {
    begin_case("ecs_children_each(world, parent, blk) invokes block for each child")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let parent = ecs_entity_new(world, "CeParent")
    let c1     = ecs_new_from_path(world, parent, "CeChild1")
    let c2     = ecs_new_from_path(world, parent, "CeChild2")
    let c3     = ecs_new_from_path(world, parent, "CeChild3")

    var count = 0
    ecs_children_each(world, parent) <| $(child : ecs_entity_t) {
        count++
        CHECK(ecs_is_alive(world, child), "child entity is alive in ecs_children_each callback")
    }
    CHECK(count == 3, "ecs_children_each invoked callback exactly 3 times")

    ecs_fini(world)
    end_case()
}

def test_ecs_children_each_no_children() {
    begin_case("ecs_children_each on leaf entity invokes block 0 times")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let leaf  = ecs_entity_new(world, "CeLeaf")
    var count = 0
    ecs_children_each(world, leaf) <| $(child : ecs_entity_t) {
        count++
    }
    CHECK(count == 0, "ecs_children_each on leaf invokes block 0 times")

    ecs_fini(world)
    end_case()
}

def test_ecs_children_each_root() {
    begin_case("ecs_children_each(world, blk) iterates root-level entities")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    // Create a named root entity (no parent)
    let r1 = ecs_entity_new(world, "CeRoot1")
    let r2 = ecs_entity_new(world, "CeRoot2")

    var count = 0
    ecs_children_each(world) <| $(child : ecs_entity_t) {
        count++
    }
    // count ≥ 2 since we added at least 2 named root entities
    CHECK(count >= 2, "root iteration visits at least the 2 created named root entities")

    ecs_fini(world)
    end_case()
}

def test_ecs_children_each_nested_only_direct() {
    begin_case("ecs_children_each only visits direct children, not grandchildren")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let gp    = ecs_entity_new(world, "CeGrandparent")
    let p     = ecs_new_from_path(world, gp, "CeParent2")
    let child = ecs_new_from_path(world, p, "CeGrandchild")

    var count = 0
    ecs_children_each(world, gp) <| $(c : ecs_entity_t) {
        count++
    }
    CHECK(count == 1, "ecs_children_each on grandparent visits only 1 direct child")

    ecs_fini(world)
    end_case()
}

// ---------------------------------------------------------------------------
// ecs_entity_each
// ---------------------------------------------------------------------------

def test_ecs_entity_each() {
    begin_case("ecs_entity_each invokes block for each id on an entity")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let pos_id  = ecs_component_register(world, type<Pos>)
    let mass_id = ecs_component_register(world, type<Mass>)
    let e       = ecs_entity_new(world, "EntityEach")
    ecs_add(world, e, pos_id)
    ecs_add(world, e, mass_id)

    var count     = 0
    var found_pos  = false
    var found_mass = false
    ecs_entity_each(world, e) <| $(id : ecs_entity_t) {
        count++
        if (id == pos_id) {
            found_pos = true
        }
        if (id == mass_id) {
            found_mass = true
        }
    }
    CHECK(count >= 2,    "ecs_entity_each invoked at least 2 times (pos + mass)")
    CHECK(found_pos,     "ecs_entity_each visited Pos id")
    CHECK(found_mass,    "ecs_entity_each visited Mass id")

    ecs_fini(world)
    end_case()
}

def test_ecs_entity_each_no_components() {
    begin_case("ecs_entity_each on empty entity invokes block 0 times")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let e     = ecs_new(world)
    var count = 0
    ecs_entity_each(world, e) <| $(id : ecs_entity_t) {
        count++
    }
    CHECK(count == 0, "ecs_entity_each on bare entity invokes block 0 times")

    ecs_fini(world)
    end_case()
}

[export]
def run_helper_tests() {
    begin_suite("flecs_helpers.das (flecs_boost) — Helper Layer")
    // ecs_query_builder
    test_query_builder_basic()
    test_query_builder_with_not_operator()
    test_query_builder_cache_none()
    // ecs_term overloads
    test_ecs_term_from_id()
    test_ecs_term_from_id_with_inout()
    test_ecs_term_from_type()
    test_ecs_term_from_type_with_inout()
    test_ecs_term_from_type_with_oper()
    // ecs_set auto-register
    test_ecs_set_auto_register()
    test_ecs_set_overwrites_previous()
    // ecs_get_mut auto-register
    test_ecs_get_mut_auto()
    // ecs_query_next_iter
    test_ecs_query_next_iter()
    test_ecs_query_next_iter_empty()
    // ecs_field_get
    test_ecs_field_get()
    test_ecs_field_get_mutation()
    // ecs_children_each
    test_ecs_children_each_with_parent()
    test_ecs_children_each_no_children()
    test_ecs_children_each_root()
    test_ecs_children_each_nested_only_direct()
    // ecs_entity_each
    test_ecs_entity_each()
    test_ecs_entity_each_no_components()
    end_suite()
}
