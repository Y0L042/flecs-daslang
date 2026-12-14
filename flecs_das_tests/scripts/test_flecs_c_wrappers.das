// Tests for flecs_c.das wrapper functions (Categories A-H).
options gen2
require flecs_core
require das_test

struct Position {
    x : double
    y : double
}

struct Velocity {
    x : double
    y : double
}

struct Health {
    value : int
}

// ---------------------------------------------------------------------------
// Category A — Simple _id wrappers
// ---------------------------------------------------------------------------

def test_ecs_add_remove() {
    begin_case("ecs_add / ecs_remove delegate to ecs_add_id / ecs_remove_id")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let tag = ecs_new_low_id(world)
    let e   = ecs_new(world)

    CHECK(!ecs_has(world, e, tag), "entity does not have tag before ecs_add")
    ecs_add(world, e, tag)
    CHECK(ecs_has(world, e, tag),  "entity has tag after ecs_add")
    ecs_remove(world, e, tag)
    CHECK(!ecs_has(world, e, tag), "entity loses tag after ecs_remove")

    ecs_fini(world)
    end_case()
}

def test_ecs_has_owns() {
    begin_case("ecs_has / ecs_owns mirror ecs_has_id / ecs_owns_id")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let IsA_id = ecs_lookup(world, "IsA")
    REQUIRE(IsA_id != uint64(0), "EcsIsA found")

    let tag  = ecs_new_low_id(world)
    let base = ecs_new(world)
    let der  = ecs_new(world)
    ecs_add_id(world, base, tag)
    ecs_add_id(world, der, ecs_make_pair(IsA_id, base))

    CHECK(ecs_has(world, base, tag),   "base has tag (direct)")
    CHECK(ecs_has(world, der, tag),    "derived has tag (inherited)")
    CHECK(ecs_owns(world, base, tag),  "base owns tag")
    CHECK(!ecs_owns(world, der, tag),  "derived does not own inherited tag")

    ecs_fini(world)
    end_case()
}

def test_ecs_auto_override() {
    begin_case("ecs_auto_override marks component for auto-override on instantiation")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let comp = ecs_component_register(world, type<Position>)
    let base = ecs_new(world)
    ecs_add(world, base, comp)
    ecs_auto_override(world, base, comp)
    // Just verify no crash — semantic effect is on prefab instantiation
    CHECK(ecs_has(world, base, comp), "base entity still has component after auto_override")

    ecs_fini(world)
    end_case()
}

def test_ecs_modified_no_crash() {
    begin_case("ecs_modified does not crash after a component is set")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let comp = ecs_component_register(world, type<Health>)
    let e    = ecs_new(world)
    ecs_add(world, e, comp)
    ecs_modified(world, e, comp)
    CHECK(ecs_has(world, e, comp), "entity still has component after ecs_modified")

    ecs_fini(world)
    end_case()
}

def test_ecs_count_wrapper() {
    begin_case("ecs_count(world, id) returns entity count with that component")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let tag = ecs_new_low_id(world)
    CHECK(ecs_count(world, tag) == 0, "count is 0 initially")

    let e1 = ecs_new(world)
    let e2 = ecs_new(world)
    ecs_add(world, e1, tag)
    ecs_add(world, e2, tag)
    CHECK(ecs_count(world, tag) == 2, "count is 2 after adding to 2 entities")

    ecs_fini(world)
    end_case()
}

def test_ecs_new_w() {
    begin_case("ecs_new_w creates entity pre-tagged with component")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let tag = ecs_new_low_id(world)
    let e   = ecs_new_w(world, tag)

    CHECK(e != uint64(0),          "ecs_new_w returns non-zero")
    CHECK(ecs_has(world, e, tag),  "new entity already has the tag")

    ecs_fini(world)
    end_case()
}

def test_ecs_bulk_new() {
    begin_case("ecs_bulk_new creates N entities with component")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let tag = ecs_new_low_id(world)
    let arr = ecs_bulk_new(world, tag, 5)

    CHECK(arr != null, "ecs_bulk_new returns non-null")
    CHECK(ecs_count(world, tag) == 5, "5 entities created with the tag")

    ecs_fini(world)
    end_case()
}

def test_ecs_each_wrapper() {
    begin_case("ecs_each(world, id) iterates entities — wraps ecs_each_id")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let tag = ecs_new_low_id(world)
    for (i in range(3)) {
        let e = ecs_new(world)
        ecs_add(world, e, tag)
    }

    var it    = ecs_each(world, tag)
    var count = 0
    unsafe {
        while (ecs_each_next(addr(it))) {
            count += it.count
        }
    }
    CHECK(count == 3, "ecs_each iterates exactly 3 matching entities")

    ecs_fini(world)
    end_case()
}

def test_ecs_get_target_for() {
    begin_case("ecs_get_target_for wraps ecs_get_target_for_id")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let rel = ecs_new_low_id(world)
    let tgt = ecs_new(world)
    let e   = ecs_new(world)
    ecs_add_id(world, e, ecs_make_pair(rel, tgt))

    let result = ecs_get_target_for(world, e, rel, tgt)
    CHECK(result != uint64(0), "ecs_get_target_for returns non-zero for matched relation")

    ecs_fini(world)
    end_case()
}

// ---------------------------------------------------------------------------
// Category B — Pair wrappers
// ---------------------------------------------------------------------------

def test_ecs_add_remove_pair() {
    begin_case("ecs_add_pair / ecs_remove_pair / ecs_has_pair")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let rel    = ecs_new_low_id(world)
    let target = ecs_new(world)
    let e      = ecs_new(world)

    CHECK(!ecs_has_pair(world, e, rel, target), "no pair before ecs_add_pair")
    ecs_add_pair(world, e, rel, target)
    CHECK(ecs_has_pair(world, e, rel, target),  "has pair after ecs_add_pair")
    ecs_remove_pair(world, e, rel, target)
    CHECK(!ecs_has_pair(world, e, rel, target), "no pair after ecs_remove_pair")

    ecs_fini(world)
    end_case()
}

def test_ecs_owns_pair() {
    begin_case("ecs_owns_pair distinguishes own vs inherited pairs")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let IsA_id = ecs_lookup(world, "IsA")
    REQUIRE(IsA_id != uint64(0), "EcsIsA found")

    let rel    = ecs_new_low_id(world)
    let target = ecs_new(world)
    let base   = ecs_new(world)
    let der    = ecs_new(world)

    ecs_add_pair(world, base, rel, target)
    ecs_add_id(world, der, ecs_make_pair(IsA_id, base))

    CHECK(ecs_owns_pair(world, base, rel, target),  "base owns pair")
    CHECK(!ecs_owns_pair(world, der, rel, target),  "derived does not own inherited pair")
    CHECK(ecs_has_pair(world, der, rel, target),    "derived has pair via inheritance")

    ecs_fini(world)
    end_case()
}

def test_ecs_new_w_pair() {
    begin_case("ecs_new_w_pair creates entity with a pair")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let rel    = ecs_new_low_id(world)
    let target = ecs_new(world)
    let e      = ecs_new_w_pair(world, rel, target)

    CHECK(e != uint64(0),                        "ecs_new_w_pair returns non-zero")
    CHECK(ecs_has_pair(world, e, rel, target),   "entity has pair after ecs_new_w_pair")

    ecs_fini(world)
    end_case()
}

def test_ecs_each_pair() {
    begin_case("ecs_each_pair iterates entities with a specific pair")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let rel    = ecs_new_low_id(world)
    let target = ecs_new(world)

    for (i in range(4)) {
        let e = ecs_new(world)
        ecs_add_pair(world, e, rel, target)
    }

    var it    = ecs_each_pair(world, rel, target)
    var count = 0
    unsafe {
        while (ecs_each_next(addr(it))) {
            count += it.count
        }
    }
    CHECK(count == 4, "ecs_each_pair iterates exactly 4 entities")

    ecs_fini(world)
    end_case()
}

def test_ecs_auto_override_pair() {
    begin_case("ecs_auto_override_pair does not crash")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let rel    = ecs_new_low_id(world)
    let target = ecs_new(world)
    let e      = ecs_new_w_pair(world, rel, target)
    ecs_auto_override_pair(world, e, rel, target)
    CHECK(ecs_has_pair(world, e, rel, target), "pair still present after auto_override_pair")

    ecs_fini(world)
    end_case()
}

def test_ecs_modified_pair_no_crash() {
    begin_case("ecs_modified_pair does not crash")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let rel    = ecs_new_low_id(world)
    let target = ecs_new(world)
    let e      = ecs_new_w_pair(world, rel, target)
    ecs_modified_pair(world, e, rel, target)
    CHECK(ecs_has_pair(world, e, rel, target), "pair still present after ecs_modified_pair")

    ecs_fini(world)
    end_case()
}

// ---------------------------------------------------------------------------
// Category C — Pointer-returning generics
// ---------------------------------------------------------------------------

def test_ecs_get_typed() {
    begin_case("ecs_get<T> returns correctly typed const pointer")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let comp = ecs_component_register(world, type<Position>)
    let e    = ecs_entity_new(world, "GetTyped")

    var val = Position(x = 1.5d, y = 2.5d)
    unsafe {
        flecs_set_id(world, e, comp, typeinfo sizeof(type<Position>), addr(val))
    }

    let ptr = ecs_get(world, e, comp, type<Position>)
    CHECK(ptr != null,      "ecs_get returns non-null")
    unsafe {
        CHECK(ptr[0].x == 1.5d, "ecs_get returns correct x value")
        CHECK(ptr[0].y == 2.5d, "ecs_get returns correct y value")
    }

    ecs_fini(world)
    end_case()
}

def test_ecs_get_returns_null_for_missing() {
    begin_case("ecs_get returns null when component is absent")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let comp = ecs_component_register(world, type<Position>)
    let e    = ecs_new(world)  // no Position added

    let ptr = ecs_get(world, e, comp, type<Position>)
    CHECK(ptr == null, "ecs_get returns null for missing component")

    ecs_fini(world)
    end_case()
}

def test_ecs_get_mut_typed() {
    begin_case("ecs_get_mut<T> returns mutable pointer and writes persist")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let comp = ecs_component_register(world, type<Health>)
    let e    = ecs_entity_new(world, "GetMutTyped")

    var init = Health(value = 10)
    unsafe {
        flecs_set_id(world, e, comp, typeinfo sizeof(type<Health>), addr(init))
    }

    var mut_ptr = ecs_get_mut(world, e, comp, type<Health>)
    REQUIRE(mut_ptr != null, "ecs_get_mut returns non-null")
    unsafe {
        (*mut_ptr).value = 99
    }

    let check_ptr = ecs_get(world, e, comp, type<Health>)
    REQUIRE(check_ptr != null, "ecs_get returns non-null after mutation")
    unsafe {
        CHECK(check_ptr[0].value == 99, "mutation via ecs_get_mut is visible through ecs_get")
    }

    ecs_fini(world)
    end_case()
}

def test_ecs_ensure_typed() {
    begin_case("ecs_ensure<T> creates component if missing and returns mutable pointer")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let comp = ecs_component_register(world, type<Health>)
    let e    = ecs_new(world)  // no Health added yet

    var ptr = ecs_ensure(world, e, comp, type<Health>)
    REQUIRE(ptr != null, "ecs_ensure returns non-null")
    CHECK(ecs_has(world, e, comp), "entity now has component after ecs_ensure")
    unsafe {
        ptr[0].value = 42
    }

    let check_ptr = ecs_get(world, e, comp, type<Health>)
    REQUIRE(check_ptr != null, "ecs_get returns non-null after ecs_ensure write")
    unsafe {
        CHECK(check_ptr[0].value == 42, "written value persists after ecs_ensure")
    }

    ecs_fini(world)
    end_case()
}

def test_ecs_emplace_typed() {
    begin_case("ecs_emplace<T> places component and signals new creation")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let comp  = ecs_component_register(world, type<Health>)
    let e     = ecs_new(world)

    var is_new = false
    var ptr   = ecs_emplace(world, e, comp, unsafe(addr(is_new)), type<Health>)
    REQUIRE(ptr != null, "ecs_emplace returns non-null")
    CHECK(is_new,         "ecs_emplace signals is_new for first placement")
    unsafe {
        ptr[0].value = 77
    }

    let check = ecs_get(world, e, comp, type<Health>)
    REQUIRE(check != null, "ecs_get after ecs_emplace non-null")
    unsafe {
        CHECK(check[0].value == 77, "ecs_emplace-placed value is accessible via ecs_get")
    }

    ecs_fini(world)
    end_case()
}

def test_ecs_table_get_typed() {
    begin_case("ecs_table_get<T> retrieves component from table by offset")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let comp = ecs_component_register(world, type<Health>)
    let e    = ecs_entity_new(world, "TableGetTest")

    var val = Health(value = 55)
    unsafe {
        flecs_set_id(world, e, comp, typeinfo sizeof(type<Health>), addr(val))
    }

    let tbl = ecs_get_table(world, e)
    REQUIRE(tbl != null, "ecs_get_table returns non-null")

    let col_idx = ecs_table_get_column_index(world, tbl, comp)
    CHECK(col_idx >= 0, "component has a valid column index in table")

    let tbl_ptr = ecs_table_get(world, tbl, comp, 0, type<Health>)
    REQUIRE(tbl_ptr != null, "ecs_table_get returns non-null")
    unsafe {
        CHECK(tbl_ptr[0].value == 55, "ecs_table_get returns correct component value")
    }

    ecs_fini(world)
    end_case()
}

// ---------------------------------------------------------------------------
// Category D — Value-setting
// ---------------------------------------------------------------------------

def test_ecs_set_by_value() {
    begin_case("ecs_set(world, entity, id, value) stores and retrieves component")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let comp = ecs_component_register(world, type<Position>)
    let e    = ecs_entity_new(world, "SetByValue")
    ecs_set(world, e, comp, Position(x = 9.9d, y = 8.8d))

    let ptr = ecs_get(world, e, comp, type<Position>)
    REQUIRE(ptr != null, "ecs_get returns non-null after ecs_set")
    unsafe {
        CHECK(ptr[0].x == 9.9d, "ecs_set stored x correctly")
        CHECK(ptr[0].y == 8.8d, "ecs_set stored y correctly")
    }

    ecs_fini(world)
    end_case()
}

def test_ecs_set_ptr() {
    begin_case("ecs_set_ptr writes raw pointer data for a component")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let comp = ecs_component_register(world, type<Health>)
    let e    = ecs_entity_new(world, "SetPtrTest")

    var raw = Health(value = 33)
    unsafe {
        ecs_set_ptr(world, e, comp, typeinfo sizeof(type<Health>), addr(raw))
    }

    let ptr = ecs_get(world, e, comp, type<Health>)
    REQUIRE(ptr != null, "ecs_get non-null after ecs_set_ptr")
    unsafe {
        CHECK(ptr[0].value == 33, "ecs_set_ptr correctly stored value")
    }

    ecs_fini(world)
    end_case()
}

// ---------------------------------------------------------------------------
// Category E — Iterator field access
// ---------------------------------------------------------------------------

def test_ecs_field_typed() {
    begin_case("ecs_field<T>(it, type<T>, index) returns pointer to field data")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let comp = ecs_component_register(world, type<Velocity>)
    let e    = ecs_entity_new(world, "FieldTyped")
    ecs_set(world, e, comp, Velocity(x = 3.0d, y = 4.0d))

    var desc : ecs_query_desc_t
    flecs_query_desc_set_term(desc, 0, comp, EcsInOutDefault)
    var q : ecs_query_t?
    unsafe {
        q = ecs_query_init(world, addr(desc))
    }
    REQUIRE(q != null, "query init succeeded")

    var found = false
    var it    = ecs_query_iter(world, q)
    unsafe {
        while (ecs_query_next(addr(it))) {
            var ptr = ecs_field(it, type<Velocity>, int8(0))
            for (i in range(it.count)) {
                CHECK(ptr[i].x == 3.0d, "ecs_field x value correct")
                CHECK(ptr[i].y == 4.0d, "ecs_field y value correct")
                found = true
            }
        }
    }
    CHECK(found, "ecs_field iteration found the entity")

    ecs_query_fini(q)
    ecs_fini(world)
    end_case()
}

def test_ecs_field_self_typed() {
    begin_case("ecs_field_self<T> returns self-owned field data")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let comp = ecs_component_register(world, type<Velocity>)
    let e    = ecs_entity_new(world, "FieldSelfTyped")
    ecs_set(world, e, comp, Velocity(x = 5.0d, y = 6.0d))

    var desc : ecs_query_desc_t
    flecs_query_desc_set_term(desc, 0, comp, EcsInOutDefault)
    var q : ecs_query_t?
    unsafe {
        q = ecs_query_init(world, addr(desc))
    }
    REQUIRE(q != null, "query init succeeded")

    var found = false
    var it    = ecs_query_iter(world, q)
    unsafe {
        while (ecs_query_next(addr(it))) {
            var ptr = ecs_field_self(it, type<Velocity>, int8(0))
            for (i in range(it.count)) {
                CHECK(ptr[i].x == 5.0d, "ecs_field_self x correct")
                CHECK(ptr[i].y == 6.0d, "ecs_field_self y correct")
                found = true
            }
        }
    }
    CHECK(found, "ecs_field_self found the entity")

    ecs_query_fini(q)
    ecs_fini(world)
    end_case()
}

def test_ecs_field_at_typed() {
    begin_case("ecs_field_at<T> reads single row from iterator")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let comp = ecs_component_register(world, type<Velocity>)
    for (i in range(3)) {
        let e = ecs_entity_new(world, "FieldAtE{i}")
        ecs_set(world, e, comp, Velocity(x = double(i + 1), y = double(i + 1)))
    }

    var desc : ecs_query_desc_t
    flecs_query_desc_set_term(desc, 0, comp, EcsInOutDefault)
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
                var ptr = ecs_field_at(it, type<Velocity>, int8(0), i)
                CHECK(ptr != null, "ecs_field_at returns non-null for each row")
                total++
            }
        }
    }
    CHECK(total == 3, "ecs_field_at visited all 3 entities")

    ecs_query_fini(q)
    ecs_fini(world)
    end_case()
}

def test_ecs_field_mut() {
    begin_case("ecs_field_mut allows in-place mutation of component data")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let comp = ecs_component_register(world, type<Position>)
    let e    = ecs_entity_new(world, "FieldMutTest")
    ecs_set(world, e, comp, Position(x = 1.0d, y = 1.0d))

    var desc : ecs_query_desc_t
    flecs_query_desc_set_term(desc, 0, comp, EcsInOut)
    var q : ecs_query_t?
    unsafe {
        q = ecs_query_init(world, addr(desc))
    }
    REQUIRE(q != null, "query init succeeded")

    var it = ecs_query_iter(world, q)
    unsafe {
        while (ecs_query_next(addr(it))) {
            var ptr = reinterpret<Position?>(ecs_field_mut(addr(it), typeinfo sizeof(type<Position>), int8(0)))
            for (i in range(it.count)) {
                ptr[i].x += 10.0d
                ptr[i].y += 20.0d
            }
        }
    }

    let check = ecs_get(world, e, comp, type<Position>)
    REQUIRE(check != null, "ecs_get non-null after mutation")
    unsafe {
        CHECK(check[0].x == 11.0d, "ecs_field_mut x mutation persisted")
        CHECK(check[0].y == 21.0d, "ecs_field_mut y mutation persisted")
    }

    ecs_query_fini(q)
    ecs_fini(world)
    end_case()
}

// ---------------------------------------------------------------------------
// Category F — Component registration
// ---------------------------------------------------------------------------

def test_ecs_component_register() {
    begin_case("ecs_component_register returns non-zero id and enables ecs_get type info")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let comp = ecs_component_register(world, type<Position>)
    CHECK(comp != uint64(0), "ecs_component_register returns non-zero id")

    let ti = ecs_get_type_info(world, comp)
    REQUIRE(ti != null, "ecs_get_type_info returns non-null for registered component")
    CHECK(ti.size == typeinfo sizeof(type<Position>), "type_info.size matches sizeof(Position)")
    CHECK(ti.alignment == typeinfo alignof(type<Position>), "type_info.alignment matches alignof(Position)")

    ecs_fini(world)
    end_case()
}

def test_ecs_component_register_idempotent() {
    begin_case("ecs_component_register called twice returns the same id")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let comp1 = ecs_component_register(world, type<Velocity>)
    let comp2 = ecs_component_register(world, type<Velocity>)
    CHECK(comp1 == comp2, "repeated registration returns the same component id")

    ecs_fini(world)
    end_case()
}

// ---------------------------------------------------------------------------
// Category G — Init shorthands
// ---------------------------------------------------------------------------

def test_ecs_entity_new() {
    begin_case("ecs_entity_new creates a named entity")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let e = ecs_entity_new(world, "NewShorthand")
    CHECK(e != uint64(0),                         "ecs_entity_new returns non-zero")
    CHECK(ecs_get_name(world, e) == "NewShorthand", "ecs_entity_new sets name correctly")

    ecs_fini(world)
    end_case()
}

def test_ecs_query_str_shorthand() {
    begin_case("ecs_query_str(world, expr) builds query from string expression")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let comp = ecs_component_register(world, type<Position>)
    let q    = ecs_query_str(world, "Position")

    REQUIRE(q != null, "ecs_query_str returns non-null")
    CHECK(ecs_query_str(q) != "", "ecs_query_str returns non-empty plan string")

    let e = ecs_entity_new(world, "QStrEntity")
    ecs_set(world, e, comp, Position(x = 0.0d, y = 0.0d))
    CHECK(ecs_query_is_true(q), "query built from string matches an entity")

    ecs_query_fini(q)
    ecs_fini(world)
    end_case()
}

// ---------------------------------------------------------------------------
// Category H — Path shorthands
// ---------------------------------------------------------------------------

def test_ecs_lookup_from() {
    begin_case("ecs_lookup_from finds child by path under a parent")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let parent = ecs_entity_new(world, "LFParent")
    let child  = ecs_new_from_path(world, parent, "LFChild")

    let found = ecs_lookup_from(world, uint64(0), "LFParent::LFChild")
    CHECK(found == child, "ecs_lookup_from resolves :: path")

    ecs_fini(world)
    end_case()
}

def test_ecs_get_path_from() {
    begin_case("ecs_get_path_from returns path relative to a parent")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let parent = ecs_entity_new(world, "GpfParent")
    let child  = ecs_new_from_path(world, parent, "GpfChild")

    let path = ecs_get_path_from(world, parent, child)
    CHECK(path == "GpfChild", "path relative to parent is just the child name")

    ecs_fini(world)
    end_case()
}

def test_ecs_get_path() {
    begin_case("ecs_get_path returns full :: path from world root")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let parent = ecs_entity_new(world, "GpRoot")
    let child  = ecs_new_from_path(world, parent, "GpLeaf")

    let path = ecs_get_path(world, child)
    CHECK(path == "GpRoot::GpLeaf", "ecs_get_path returns full path from root")

    ecs_fini(world)
    end_case()
}

def test_ecs_new_from_path_shorthand() {
    begin_case("ecs_new_from_path creates child entity via path")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let parent = ecs_entity_new(world, "NfpShParent")
    let child  = ecs_new_from_path(world, parent, "NfpShChild")

    CHECK(child != uint64(0),                          "ecs_new_from_path returns non-zero")
    CHECK(ecs_get_parent(world, child) == parent,      "child entity has correct parent")
    CHECK(ecs_get_name(world, child) == "NfpShChild",  "child entity has correct name")

    ecs_fini(world)
    end_case()
}

def test_ecs_add_path_shorthand() {
    begin_case("ecs_add_path assigns name and parent to existing entity")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let parent = ecs_entity_new(world, "ApShParent")
    let e      = ecs_new(world)
    ecs_add_path(world, e, parent, "ApShChild")

    CHECK(ecs_get_name(world, e) == "ApShChild",   "ecs_add_path sets name")
    CHECK(ecs_get_parent(world, e) == parent,      "ecs_add_path sets parent")

    ecs_fini(world)
    end_case()
}

def test_ecs_add_fullpath() {
    begin_case("ecs_add_fullpath assigns deep path from world root")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let parent = ecs_entity_new(world, "AfpParent")
    let e      = ecs_new(world)
    ecs_add_fullpath(world, e, "AfpParent::AfpDeep")

    let name = ecs_get_name(world, e)
    CHECK(name == "AfpDeep", "ecs_add_fullpath sets leaf name")

    ecs_fini(world)
    end_case()
}

// ---------------------------------------------------------------------------
// enable_component / is_enabled pair wrappers
// ---------------------------------------------------------------------------

def test_ecs_enable_component_pair() {
    begin_case("ecs_enable_pair / ecs_is_enabled_pair toggle pair enabled state")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let can_toggle = ecs_lookup(world, "CanToggle")
    REQUIRE(can_toggle != uint64(0), "EcsCanToggle found")

    let rel    = ecs_new_low_id(world)
    let target = ecs_new(world)
    ecs_add_id(world, rel, can_toggle)

    let e = ecs_new_w_pair(world, rel, target)
    CHECK(ecs_is_enabled_pair(world, e, rel, target),  "pair enabled by default")
    ecs_enable_pair(world, e, rel, target, false)
    CHECK(!ecs_is_enabled_pair(world, e, rel, target), "pair disabled after enable_pair(false)")
    ecs_enable_pair(world, e, rel, target, true)
    CHECK(ecs_is_enabled_pair(world, e, rel, target),  "pair re-enabled after enable_pair(true)")

    ecs_fini(world)
    end_case()
}

[export]
def run_flecs_c_wrapper_tests() {
    begin_suite("flecs_c.das — C Wrapper Functions")
    // Category A
    test_ecs_add_remove()
    test_ecs_has_owns()
    test_ecs_auto_override()
    test_ecs_modified_no_crash()
    test_ecs_count_wrapper()
    test_ecs_new_w()
    test_ecs_bulk_new()
    test_ecs_each_wrapper()
    test_ecs_get_target_for()
    // Category B
    test_ecs_add_remove_pair()
    test_ecs_owns_pair()
    test_ecs_new_w_pair()
    test_ecs_each_pair()
    test_ecs_auto_override_pair()
    test_ecs_modified_pair_no_crash()
    // Category C
    test_ecs_get_typed()
    test_ecs_get_returns_null_for_missing()
    test_ecs_get_mut_typed()
    test_ecs_ensure_typed()
    test_ecs_emplace_typed()
    test_ecs_table_get_typed()
    // Category D
    test_ecs_set_by_value()
    test_ecs_set_ptr()
    // Category E
    test_ecs_field_typed()
    test_ecs_field_self_typed()
    test_ecs_field_at_typed()
    test_ecs_field_mut()
    // Category F
    test_ecs_component_register()
    test_ecs_component_register_idempotent()
    // Category G
    test_ecs_entity_new()
    test_ecs_query_str_shorthand()
    // Category H
    test_ecs_lookup_from()
    test_ecs_get_path_from()
    test_ecs_get_path()
    test_ecs_new_from_path_shorthand()
    test_ecs_add_path_shorthand()
    test_ecs_add_fullpath()
    // enable/is_enabled pair
    test_ecs_enable_component_pair()
    end_suite()
}
