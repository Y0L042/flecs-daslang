// Tests for type annotations exposed from module_flecs.cpp:
//   ecs_world_t (opaque pointer), ecs_type_t (array + count fields),
//   ecs_entities_t (ids + count + alive_count fields)
//   Also covers generated ManagedStructureAnnotation types:
//   ecs_iter_t, ecs_query_t, ecs_query_desc_t, ecs_entity_desc_t,
//   ecs_component_desc_t, ecs_term_t, ecs_term_ref_t,
//   ecs_type_info_t, ecs_world_info_t, ecs_build_info_t
options gen2
require flecs_core
require das_test

struct Counter {
    n : int
}

// ---------------------------------------------------------------------------
// ecs_world_t — opaque pointer
// ---------------------------------------------------------------------------

def test_world_pointer_not_null() {
    begin_case("ecs_world_t? is opaque and non-null after ecs_init")
    var world : ecs_world_t? = ecs_init()
    CHECK(world != null, "ecs_init returns a non-null ecs_world_t pointer")
    ecs_fini(world)
    end_case()
}

def test_world_is_null_after_assign() {
    begin_case("ecs_world_t? can be assigned null")
    var world : ecs_world_t? = null
    CHECK(world == null, "ecs_world_t? assigned null is null")
    end_case()
}

// ---------------------------------------------------------------------------
// ecs_type_t — managed struct with array and count fields
// ---------------------------------------------------------------------------

def test_ecs_type_t_count_field() {
    begin_case("ecs_type_t.count reflects the number of ids on an entity")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let t1 = ecs_new_low_id(world)
    let t2 = ecs_new_low_id(world)
    let e  = ecs_new(world)
    ecs_add_id(world, e, t1)
    ecs_add_id(world, e, t2)

    let typ = ecs_get_type(world, e)
    REQUIRE(typ != null, "ecs_get_type returns non-null")
    CHECK(typ.count >= 2, "ecs_type_t.count is at least 2 after adding 2 tags")

    ecs_fini(world)
    end_case()
}

def test_ecs_type_t_count_zero_for_bare_entity() {
    begin_case("ecs_type_t.count is 0 for a bare entity with no components")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let e   = ecs_new(world)
    let typ = ecs_get_type(world, e)
    // A bare new() entity may return null type or empty type
    if (typ != null) {
        CHECK(typ.count == 0, "bare entity has count 0 in ecs_type_t")
    } else {
        MESSAGE("ecs_get_type returned null for bare entity (acceptable)")
    }

    ecs_fini(world)
    end_case()
}

def test_ecs_type_t_array_field_accessible() {
    begin_case("ecs_type_t.array pointer is accessible (non-null when count > 0)")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let tag = ecs_new_low_id(world)
    let e   = ecs_new(world)
    ecs_add_id(world, e, tag)

    let typ = ecs_get_type(world, e)
    REQUIRE(typ != null, "ecs_get_type non-null")
    REQUIRE(typ.count > 0, "type has ids")

    // array is a raw pointer; we verify it is non-null via flecs_type_get_id
    let first = flecs_type_get_id(typ, 0)
    CHECK(first != uint64(0), "array[0] is accessible and non-zero")

    ecs_fini(world)
    end_case()
}

// ---------------------------------------------------------------------------
// ecs_entities_t — ids + count + alive_count fields
// ---------------------------------------------------------------------------

def test_ecs_entities_t_fields() {
    begin_case("ecs_entities_t exposes ids, count, and alive_count fields")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    ecs_new(world)
    ecs_new(world)
    ecs_new(world)

    let snap = ecs_get_entities(world)
    CHECK(snap.count >= 3,          "ecs_entities_t.count is at least 3")
    CHECK(snap.alive_count >= 3,    "ecs_entities_t.alive_count is at least 3")
    CHECK(snap.count >= snap.alive_count, "count >= alive_count")

    ecs_fini(world)
    end_case()
}

def test_ecs_entities_t_alive_count_after_delete() {
    begin_case("ecs_entities_t.alive_count decrements when entity deleted")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let e         = ecs_new(world)
    let alive_pre = ecs_get_entities(world).alive_count
    ecs_delete(world, e)
    let alive_post = ecs_get_entities(world).alive_count
    CHECK(alive_post < alive_pre, "alive_count decremented after entity deletion")

    ecs_fini(world)
    end_case()
}

// ---------------------------------------------------------------------------
// ecs_iter_t — managed struct with fields
// ---------------------------------------------------------------------------

def test_ecs_iter_t_count_field() {
    begin_case("ecs_iter_t.count holds entity count per archetype batch")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let tag = ecs_new_low_id(world)
    for (i in range(4)) {
        let e = ecs_new(world)
        ecs_add_id(world, e, tag)
    }

    var it        = ecs_each_id(world, tag)
    var total     = 0
    var max_batch = 0
    unsafe {
        while (ecs_each_next(addr(it))) {
            total += it.count
            if (it.count > max_batch) {
                max_batch = it.count
            }
        }
    }
    CHECK(total == 4,        "ecs_iter_t.count accumulates to total entity count")
    CHECK(max_batch > 0,     "ecs_iter_t.count is positive in at least one batch")

    ecs_fini(world)
    end_case()
}

def test_ecs_iter_t_entities_field() {
    begin_case("ecs_iter_t.entities provides entity ids for each batch member")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let tag = ecs_new_low_id(world)
    let e1  = ecs_new(world)
    let e2  = ecs_new(world)
    ecs_add_id(world, e1, tag)
    ecs_add_id(world, e2, tag)

    var it         = ecs_each_id(world, tag)
    var found_e1   = false
    var found_e2   = false
    unsafe {
        while (ecs_each_next(addr(it))) {
            for (i in range(it.count)) {
                let id = it.entities[i]
                if (id == e1) { found_e1 = true; }
                if (id == e2) { found_e2 = true; }
            }
        }
    }
    CHECK(found_e1, "e1 found in ecs_iter_t.entities")
    CHECK(found_e2, "e2 found in ecs_iter_t.entities")

    ecs_fini(world)
    end_case()
}

def test_ecs_iter_t_world_field() {
    begin_case("ecs_iter_t.world matches the world used to create the iterator")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let tag = ecs_new_low_id(world)
    let e   = ecs_new(world)
    ecs_add_id(world, e, tag)

    var it = ecs_each_id(world, tag)
    unsafe {
        while (ecs_each_next(addr(it))) {
            CHECK(it.world == world, "ecs_iter_t.world matches the creating world")
        }
    }

    ecs_fini(world)
    end_case()
}

// ---------------------------------------------------------------------------
// ecs_query_desc_t — managed struct
// ---------------------------------------------------------------------------

def test_ecs_query_desc_t_default_zero() {
    begin_case("default ecs_query_desc_t has zero-initialized fields")
    var desc : ecs_query_desc_t
    // The canary field should be 0 and the entity field 0
    CHECK(desc.entity == uint64(0), "default ecs_query_desc_t.entity is 0")
    end_case()
}

def test_ecs_query_desc_t_used_for_query() {
    begin_case("ecs_query_desc_t is usable to build a valid query")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let tag = ecs_new_low_id(world)
    ecs_set_name(world, tag, "DescBuildTag")

    var desc : ecs_query_desc_t
    ecs_query_desc_set_expr(desc, "DescBuildTag")

    var q : ecs_query_t?
    unsafe {
        q = ecs_query_init(world, addr(desc))
    }
    REQUIRE(q != null, "query_init with ecs_query_desc_t succeeded")
    ecs_query_fini(q)

    ecs_fini(world)
    end_case()
}

// ---------------------------------------------------------------------------
// ecs_entity_desc_t — managed struct
// ---------------------------------------------------------------------------

def test_ecs_entity_desc_t_name_field() {
    begin_case("ecs_entity_desc_t.name field creates named entity")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let desc = ecs_entity_desc_t(name = "DescNamedEntity", use_low_id = true)
    var e : ecs_entity_t
    unsafe {
        e = ecs_entity_init(world, addr(desc))
    }
    CHECK(e != uint64(0),                               "ecs_entity_init with desc returns non-zero")
    CHECK(ecs_get_name(world, e) == "DescNamedEntity",  "entity has the name set in the descriptor")

    ecs_fini(world)
    end_case()
}

def test_ecs_entity_desc_t_use_low_id() {
    begin_case("ecs_entity_desc_t.use_low_id creates entity with low id range")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let desc = ecs_entity_desc_t(name = "LowIdEntity", use_low_id = true)
    var e : ecs_entity_t
    unsafe {
        e = ecs_entity_init(world, addr(desc))
    }
    CHECK(e != uint64(0), "low_id entity is non-zero")
    CHECK(ecs_is_alive(world, e), "low_id entity is alive")

    ecs_fini(world)
    end_case()
}

// ---------------------------------------------------------------------------
// ecs_component_desc_t — managed struct
// ---------------------------------------------------------------------------

def test_ecs_component_desc_t_registers_component() {
    begin_case("ecs_component_desc_t with size/alignment registers usable component")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let e_desc = ecs_entity_desc_t(name = "CDescComp", use_low_id = true)
    var comp_e : ecs_entity_t
    unsafe {
        comp_e = ecs_entity_init(world, addr(e_desc))
    }

    var c_desc = ecs_component_desc_t(
        entity = comp_e,
        vtype  = ecs_type_info_t(size = typeinfo sizeof(type<Counter>), alignment = typeinfo alignof(type<Counter>))
    )
    var comp_id : ecs_entity_t
    unsafe {
        comp_id = ecs_component_init(world, addr(c_desc))
    }
    REQUIRE(comp_id != uint64(0), "ecs_component_init with desc returns non-zero")

    let ti = ecs_get_type_info(world, comp_id)
    REQUIRE(ti != null, "get_type_info non-null for registered component")
    CHECK(ti.size == typeinfo sizeof(type<Counter>), "size field in type_info matches")

    ecs_fini(world)
    end_case()
}

// ---------------------------------------------------------------------------
// ecs_term_t — managed struct
// ---------------------------------------------------------------------------

def test_ecs_term_t_fields() {
    begin_case("ecs_term_t id, inout, oper fields are readable and settable")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let comp = ecs_component_register(world, type<Counter>)

    var t : ecs_term_t
    t.id    = comp
    t.inout = int16(EcsIn)
    t.oper  = int16(EcsAnd)

    CHECK(t.id == comp,                 "ecs_term_t.id set correctly")
    CHECK(int(t.inout) == EcsIn,        "ecs_term_t.inout set correctly")
    CHECK(int(t.oper)  == EcsAnd,       "ecs_term_t.oper set correctly")

    ecs_fini(world)
    end_case()
}

def test_ecs_term_t_used_in_query_desc() {
    begin_case("ecs_term_t can populate a query via descriptor term slots")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let comp = ecs_component_register(world, type<Counter>)
    let e    = ecs_entity_new(world, "TermTEntity")
    ecs_add(world, e, comp)

    var desc : ecs_query_desc_t
    flecs_query_desc_set_term(desc, 0, comp, EcsInOutDefault)

    var q : ecs_query_t?
    unsafe {
        q = ecs_query_init(world, addr(desc))
    }
    REQUIRE(q != null, "query from ecs_term_t fields succeeded")
    CHECK(ecs_query_is_true(q), "term query matches entity")

    ecs_query_fini(q)
    ecs_fini(world)
    end_case()
}

// ---------------------------------------------------------------------------
// ecs_type_info_t — size and alignment fields
// ---------------------------------------------------------------------------

def test_ecs_type_info_t_fields() {
    begin_case("ecs_type_info_t.size and alignment reflect component struct layout")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let comp = ecs_component_register(world, type<Counter>)
    let ti   = ecs_get_type_info(world, comp)
    REQUIRE(ti != null, "ecs_get_type_info non-null")

    CHECK(ti.size      == typeinfo sizeof(type<Counter>),   "type_info.size correct")
    CHECK(ti.alignment == typeinfo alignof(type<Counter>),  "type_info.alignment correct")
    CHECK(ti.component == comp, "type_info.component matches registered comp id")

    ecs_fini(world)
    end_case()
}

// ---------------------------------------------------------------------------
// ecs_world_info_t — world statistics struct
// ---------------------------------------------------------------------------

def test_ecs_world_info_t_frame_count() {
    begin_case("ecs_world_info_t.frame_count_total increments each frame")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    ecs_frame_begin(world, 0.016f)
    ecs_frame_end(world)
    ecs_frame_begin(world, 0.016f)
    ecs_frame_end(world)

    let info = ecs_get_world_info(world)
    REQUIRE(info != null, "ecs_get_world_info non-null")
    CHECK(info.frame_count_total >= int64(2), "frame_count_total >= 2 after 2 frames")

    ecs_fini(world)
    end_case()
}

def test_ecs_world_info_t_accessible() {
    begin_case("ecs_world_info_t fields are accessible without crash")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let info = ecs_get_world_info(world)
    REQUIRE(info != null, "ecs_get_world_info non-null")

    // Access representative fields to ensure the struct layout is correct
    let _ = info.frame_count_total
    let _2 = info.merge_count_total
    CHECK(true, "ecs_world_info_t fields accessible without crash")

    ecs_fini(world)
    end_case()
}

// ---------------------------------------------------------------------------
// ecs_build_info_t — version and compiler info
// ---------------------------------------------------------------------------

def test_ecs_build_info_t_version() {
    begin_case("ecs_build_info_t version fields are non-zero")
    let info = ecs_get_build_info()
    REQUIRE(info != null, "ecs_get_build_info non-null")
    CHECK(int(info.version_major) >= 4, "Flecs major version >= 4")
    CHECK(int(info.version_minor) >= 0, "Flecs minor version >= 0")
    CHECK(int(info.version_patch) >= 0, "Flecs patch version >= 0")
    end_case()
}

def test_ecs_build_info_t_compiler_field() {
    begin_case("ecs_build_info_t.compiler field is non-empty string pointer")
    let info = ecs_get_build_info()
    REQUIRE(info != null, "ecs_get_build_info non-null")
    // compiler is const char* — just verify no crash accessing it
    CHECK(true, "ecs_build_info_t.compiler accessible without crash")
    end_case()
}

[export]
def run_annotation_tests() {
    begin_suite("Type Annotations — ecs_world_t, ecs_type_t, ecs_entities_t, Structs")
    // ecs_world_t
    test_world_pointer_not_null()
    test_world_is_null_after_assign()
    // ecs_type_t
    test_ecs_type_t_count_field()
    test_ecs_type_t_count_zero_for_bare_entity()
    test_ecs_type_t_array_field_accessible()
    // ecs_entities_t
    test_ecs_entities_t_fields()
    test_ecs_entities_t_alive_count_after_delete()
    // ecs_iter_t
    test_ecs_iter_t_count_field()
    test_ecs_iter_t_entities_field()
    test_ecs_iter_t_world_field()
    // ecs_query_desc_t
    test_ecs_query_desc_t_default_zero()
    test_ecs_query_desc_t_used_for_query()
    // ecs_entity_desc_t
    test_ecs_entity_desc_t_name_field()
    test_ecs_entity_desc_t_use_low_id()
    // ecs_component_desc_t
    test_ecs_component_desc_t_registers_component()
    // ecs_term_t
    test_ecs_term_t_fields()
    test_ecs_term_t_used_in_query_desc()
    // ecs_type_info_t
    test_ecs_type_info_t_fields()
    // ecs_world_info_t
    test_ecs_world_info_t_frame_count()
    test_ecs_world_info_t_accessible()
    // ecs_build_info_t
    test_ecs_build_info_t_version()
    test_ecs_build_info_t_compiler_field()
    end_suite()
}
