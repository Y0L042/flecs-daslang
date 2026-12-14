// Tests for hand-written C++ helper functions exposed to daslang:
//   flecs_set_id, flecs_field_w_size, flecs_field_self_w_size, flecs_field_at_w_size
//   flecs_query_desc_set_term, flecs_query_desc_set_term_full, flecs_query_desc_set_cache_kind
//   flecs_lookup_path, flecs_get_path_from, flecs_new_from_path, flecs_add_path
//   flecs_type_get_id, flecs_pair_first, flecs_pair_second
//   ecs_query_desc_set_expr (alias for flecs_set_query_expr)
options gen2
require flecs_core
require das_test

struct Vec2 {
    x : double
    y : double
}

// ---------------------------------------------------------------------------
// flecs_set_id + ecs_get_id roundtrip
// ---------------------------------------------------------------------------

def test_flecs_set_id() {
    begin_case("flecs_set_id writes component data readable via ecs_get_id")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let comp_id = ecs_component_register(world, type<Vec2>)
    let e       = ecs_entity_new(world, "SetIdTest")

    var val = Vec2(x = 3.14d, y = 2.71d)
    unsafe {
        flecs_set_id(world, e, comp_id, typeinfo sizeof(type<Vec2>), addr(val))
    }

    let ptr = ecs_get_id(world, e, comp_id)
    CHECK(ptr != null, "ecs_get_id returns non-null after flecs_set_id")
    unsafe {
        let read = reinterpret<Vec2? const>(ptr)
        CHECK(read[0].x == 3.14d, "x field preserved through flecs_set_id")
        CHECK(read[0].y == 2.71d, "y field preserved through flecs_set_id")
    }

    ecs_fini(world)
    end_case()
}

// ---------------------------------------------------------------------------
// flecs_field_w_size — read field data from iterator
// ---------------------------------------------------------------------------

def test_flecs_field_w_size() {
    begin_case("flecs_field_w_size returns typed pointer during query iteration")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let comp_id = ecs_component_register(world, type<Vec2>)
    let e       = ecs_entity_new(world, "FieldSizeTest")

    var val = Vec2(x = 7.0d, y = 11.0d)
    unsafe {
        flecs_set_id(world, e, comp_id, typeinfo sizeof(type<Vec2>), addr(val))
    }

    var desc : ecs_query_desc_t
    flecs_query_desc_set_term(desc, 0, comp_id, EcsInOutDefault)
    var q : ecs_query_t?
    unsafe {
        q = ecs_query_init(world, addr(desc))
    }
    REQUIRE(q != null, "query init succeeded")

    var found = false
    var it    = ecs_query_iter(world, q)
    unsafe {
        while (ecs_query_next(addr(it))) {
            var ptr = reinterpret<Vec2?>(flecs_field_w_size(addr(it), typeinfo sizeof(type<Vec2>), int8(0)))
            for (i in range(it.count)) {
                CHECK(ptr[i].x == 7.0d,  "field x matches via flecs_field_w_size")
                CHECK(ptr[i].y == 11.0d, "field y matches via flecs_field_w_size")
                found = true
            }
        }
    }
    CHECK(found, "iterator visited at least one entity")

    ecs_query_fini(q)
    ecs_fini(world)
    end_case()
}

// ---------------------------------------------------------------------------
// flecs_field_self_w_size
// ---------------------------------------------------------------------------

def test_flecs_field_self_w_size() {
    begin_case("flecs_field_self_w_size returns data for self-owned components")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let comp_id = ecs_component_register(world, type<Vec2>)
    let e       = ecs_entity_new(world, "FieldSelfTest")

    var val = Vec2(x = 5.0d, y = 6.0d)
    unsafe {
        flecs_set_id(world, e, comp_id, typeinfo sizeof(type<Vec2>), addr(val))
    }

    var desc : ecs_query_desc_t
    flecs_query_desc_set_term(desc, 0, comp_id, EcsInOutDefault)
    var q : ecs_query_t?
    unsafe {
        q = ecs_query_init(world, addr(desc))
    }
    REQUIRE(q != null, "query init succeeded")

    var found = false
    var it    = ecs_query_iter(world, q)
    unsafe {
        while (ecs_query_next(addr(it))) {
            var ptr = reinterpret<Vec2?>(flecs_field_self_w_size(addr(it), typeinfo sizeof(type<Vec2>), int8(0)))
            for (i in range(it.count)) {
                CHECK(ptr[i].x == 5.0d, "self field x via flecs_field_self_w_size")
                CHECK(ptr[i].y == 6.0d, "self field y via flecs_field_self_w_size")
                found = true
            }
        }
    }
    CHECK(found, "iterator visited at least one entity")

    ecs_query_fini(q)
    ecs_fini(world)
    end_case()
}

// ---------------------------------------------------------------------------
// flecs_field_at_w_size — access specific row
// ---------------------------------------------------------------------------

def test_flecs_field_at_w_size() {
    begin_case("flecs_field_at_w_size reads specific row from iterator")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let comp_id = ecs_component_register(world, type<Vec2>)

    // Two entities in the same archetype
    let e1 = ecs_entity_new(world, "AtE1")
    let e2 = ecs_entity_new(world, "AtE2")
    var v1 = Vec2(x = 100.0d, y = 200.0d)
    var v2 = Vec2(x = 300.0d, y = 400.0d)
    unsafe {
        flecs_set_id(world, e1, comp_id, typeinfo sizeof(type<Vec2>), addr(v1))
        flecs_set_id(world, e2, comp_id, typeinfo sizeof(type<Vec2>), addr(v2))
    }

    var desc : ecs_query_desc_t
    flecs_query_desc_set_term(desc, 0, comp_id, EcsInOutDefault)
    var q : ecs_query_t?
    unsafe {
        q = ecs_query_init(world, addr(desc))
    }
    REQUIRE(q != null, "query init succeeded")

    var total = 0
    var it    = ecs_query_iter(world, q)
    unsafe {
        while (ecs_query_next(addr(it))) {
            for (i in range(it.count)) {
                var ptr = reinterpret<Vec2?>(flecs_field_at_w_size(addr(it), typeinfo sizeof(type<Vec2>), int8(0), i))
                CHECK(ptr != null, "flecs_field_at_w_size returns non-null per row")
                total++
            }
        }
    }
    CHECK(total == 2, "visited exactly 2 entities with flecs_field_at_w_size")

    ecs_query_fini(q)
    ecs_fini(world)
    end_case()
}

// ---------------------------------------------------------------------------
// flecs_query_desc_set_term — set id and inout by index
// ---------------------------------------------------------------------------

def test_flecs_query_desc_set_term() {
    begin_case("flecs_query_desc_set_term configures query terms correctly")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let tag = ecs_new_low_id(world)
    ecs_set_name(world, tag, "SetTermTag")

    var desc : ecs_query_desc_t
    flecs_query_desc_set_term(desc, 0, tag, EcsIn)

    var q : ecs_query_t?
    unsafe {
        q = ecs_query_init(world, addr(desc))
    }
    REQUIRE(q != null, "query with set term init succeeded")

    // Add entity and verify query matches
    let e = ecs_new(world)
    ecs_add_id(world, e, tag)
    CHECK(ecs_query_is_true(q), "query matches after entity added")

    ecs_query_fini(q)
    ecs_fini(world)
    end_case()
}

// ---------------------------------------------------------------------------
// flecs_query_desc_set_term_full — set id, inout, and oper
// ---------------------------------------------------------------------------

def test_flecs_query_desc_set_term_full() {
    begin_case("flecs_query_desc_set_term_full configures operator field")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let tag = ecs_new_low_id(world)
    ecs_set_name(world, tag, "FullTermTag")

    var desc : ecs_query_desc_t
    flecs_query_desc_set_term_full(desc, 0, tag, EcsInOutDefault, EcsAnd)

    var q : ecs_query_t?
    unsafe {
        q = ecs_query_init(world, addr(desc))
    }
    REQUIRE(q != null, "query with full term init succeeded")

    let e = ecs_new(world)
    ecs_add_id(world, e, tag)
    CHECK(ecs_query_is_true(q), "query with full term matches")

    ecs_query_fini(q)
    ecs_fini(world)
    end_case()
}

// ---------------------------------------------------------------------------
// flecs_query_desc_set_cache_kind
// ---------------------------------------------------------------------------

def test_flecs_query_desc_set_cache_kind() {
    begin_case("flecs_query_desc_set_cache_kind applies cache policy to descriptor")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let tag = ecs_new_low_id(world)
    ecs_set_name(world, tag, "CacheKindTag")

    var desc : ecs_query_desc_t
    flecs_query_desc_set_term(desc, 0, tag, EcsInOutDefault)
    flecs_query_desc_set_cache_kind(desc, EcsQueryCacheAuto)

    var q : ecs_query_t?
    unsafe {
        q = ecs_query_init(world, addr(desc))
    }
    REQUIRE(q != null, "query with cache kind Auto init succeeded")
    ecs_query_fini(q)

    // Repeat with EcsQueryCacheNone
    var desc2 : ecs_query_desc_t
    flecs_query_desc_set_term(desc2, 0, tag, EcsInOutDefault)
    flecs_query_desc_set_cache_kind(desc2, EcsQueryCacheNone)

    var q2 : ecs_query_t?
    unsafe {
        q2 = ecs_query_init(world, addr(desc2))
    }
    REQUIRE(q2 != null, "query with cache kind None init succeeded")
    ecs_query_fini(q2)

    ecs_fini(world)
    end_case()
}

// ---------------------------------------------------------------------------
// ecs_query_desc_set_expr (alias for flecs_set_query_expr)
// ---------------------------------------------------------------------------

def test_set_query_expr() {
    begin_case("ecs_query_desc_set_expr sets expression and query compiles")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let tag = ecs_new_low_id(world)
    ecs_set_name(world, tag, "ExprTag")

    var desc : ecs_query_desc_t
    ecs_query_desc_set_expr(desc, "ExprTag")

    var q : ecs_query_t?
    unsafe {
        q = ecs_query_init(world, addr(desc))
    }
    REQUIRE(q != null, "expression-based query init succeeded")
    let qstr = ecs_query_str(q)
    CHECK(qstr != "", "ecs_query_str returns non-empty for expression query")

    ecs_query_fini(q)
    ecs_fini(world)
    end_case()
}

// ---------------------------------------------------------------------------
// flecs_lookup_path
// ---------------------------------------------------------------------------

def test_flecs_lookup_path() {
    begin_case("flecs_lookup_path finds entity by path with :: separator")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let parent = ecs_entity_new(world, "PathParent")
    let child  = ecs_new_from_path(world, parent, "PathChild")

    let found = flecs_lookup_path(world, uint64(0), "PathParent::PathChild", true)
    CHECK(found == child, "flecs_lookup_path finds child by full :: path")

    ecs_fini(world)
    end_case()
}

def test_flecs_lookup_path_not_found() {
    begin_case("flecs_lookup_path returns 0 for nonexistent path")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let found = flecs_lookup_path(world, uint64(0), "DoesNotExist::AtAll", true)
    CHECK(found == uint64(0), "flecs_lookup_path returns 0 for nonexistent path")

    ecs_fini(world)
    end_case()
}

// ---------------------------------------------------------------------------
// flecs_get_path_from
// ---------------------------------------------------------------------------

def test_flecs_get_path_from() {
    begin_case("flecs_get_path_from returns :: separated path string")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let parent = ecs_entity_new(world, "GpParent")
    let child  = ecs_new_from_path(world, parent, "GpChild")

    let path = flecs_get_path_from(world, uint64(0), child)
    CHECK(path != "", "flecs_get_path_from returns non-empty path")
    CHECK(path == "GpParent::GpChild", "path contains parent and child names with :: separator")

    ecs_fini(world)
    end_case()
}

// ---------------------------------------------------------------------------
// flecs_new_from_path
// ---------------------------------------------------------------------------

def test_flecs_new_from_path() {
    begin_case("flecs_new_from_path creates entity under parent via path")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let parent = ecs_entity_new(world, "NfpParent")
    let child  = flecs_new_from_path(world, parent, "NfpChild")

    CHECK(child != uint64(0), "flecs_new_from_path returns non-zero entity")
    let got_parent = ecs_get_parent(world, child)
    CHECK(got_parent == parent, "created entity has correct parent")

    ecs_fini(world)
    end_case()
}

// ---------------------------------------------------------------------------
// flecs_add_path
// ---------------------------------------------------------------------------

def test_flecs_add_path() {
    begin_case("flecs_add_path assigns hierarchical path to existing entity")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let parent = ecs_entity_new(world, "ApParent")
    let e      = ecs_new(world)
    flecs_add_path(world, e, parent, "ApChild")

    let name = ecs_get_name(world, e)
    CHECK(name == "ApChild", "flecs_add_path assigns the child name")

    let got_parent = ecs_get_parent(world, e)
    CHECK(got_parent == parent, "flecs_add_path assigns the correct parent")

    ecs_fini(world)
    end_case()
}

// ---------------------------------------------------------------------------
// flecs_type_get_id
// ---------------------------------------------------------------------------

def test_flecs_type_get_id() {
    begin_case("flecs_type_get_id returns id from ecs_type_t by index")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let tag = ecs_new_low_id(world)
    let e   = ecs_new(world)
    ecs_add_id(world, e, tag)

    let typ = ecs_get_type(world, e)
    REQUIRE(typ != null,   "ecs_get_type returns non-null")
    REQUIRE(typ.count > 0, "type has at least one id")

    var found_tag = false
    for (i in range(typ.count)) {
        let id = flecs_type_get_id(typ, i)
        if (id == tag) {
            found_tag = true
        }
    }
    CHECK(found_tag, "flecs_type_get_id can retrieve the added tag from the type")

    ecs_fini(world)
    end_case()
}

def test_flecs_type_get_id_out_of_range() {
    begin_case("flecs_type_get_id returns 0 for out-of-range index")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let tag = ecs_new_low_id(world)
    let e   = ecs_new(world)
    ecs_add_id(world, e, tag)

    let typ = ecs_get_type(world, e)
    REQUIRE(typ != null, "type non-null")

    let oob = flecs_type_get_id(typ, 9999)
    CHECK(oob == uint64(0), "flecs_type_get_id returns 0 for out-of-bounds index")

    ecs_fini(world)
    end_case()
}

// ---------------------------------------------------------------------------
// flecs_pair_first / flecs_pair_second
// ---------------------------------------------------------------------------

def test_flecs_pair_first_second() {
    begin_case("flecs_pair_first and flecs_pair_second decompose a pair id")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let rel    = ecs_new_low_id(world)
    let target = ecs_new(world)
    let pair   = ecs_make_pair(rel, target)

    let got_first  = flecs_pair_first(world, pair)
    let got_second = flecs_pair_second(world, pair)

    CHECK(got_first == rel,     "flecs_pair_first returns the relation entity")
    CHECK(got_second == target, "flecs_pair_second returns the target entity")

    ecs_fini(world)
    end_case()
}

def test_flecs_pair_first_second_named() {
    begin_case("flecs_pair_first/second work with named relation and target")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let rel    = ecs_entity_new(world, "PairRel")
    let target = ecs_entity_new(world, "PairTarget")
    let pair   = ecs_make_pair(rel, target)

    CHECK(flecs_pair_first(world, pair) == rel,     "pair_first matches named relation")
    CHECK(flecs_pair_second(world, pair) == target, "pair_second matches named target")

    ecs_fini(world)
    end_case()
}

[export]
def run_raw_helper_tests() {
    begin_suite("Raw C++ Helper Bindings")
    test_flecs_set_id()
    test_flecs_field_w_size()
    test_flecs_field_self_w_size()
    test_flecs_field_at_w_size()
    test_flecs_query_desc_set_term()
    test_flecs_query_desc_set_term_full()
    test_flecs_query_desc_set_cache_kind()
    test_set_query_expr()
    test_flecs_lookup_path()
    test_flecs_lookup_path_not_found()
    test_flecs_get_path_from()
    test_flecs_new_from_path()
    test_flecs_add_path()
    test_flecs_type_get_id()
    test_flecs_type_get_id_out_of_range()
    test_flecs_pair_first_second()
    test_flecs_pair_first_second_named()
    end_suite()
}
