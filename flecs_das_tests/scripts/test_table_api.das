// Tests for ecs_table_* API bindings (generated in module_flecs_constants.inc).
options gen2
require flecs_core
require das_test

struct Widget {
    value : int
}

struct Gadget {
    score : float
}

// ---------------------------------------------------------------------------
// ecs_get_table / ecs_table_count / ecs_table_size
// ---------------------------------------------------------------------------

def test_get_table_non_null() {
    begin_case("ecs_get_table returns non-null after adding a component")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let comp = ecs_component_register(world, type<Widget>)
    let e    = ecs_entity_new(world, "GtEntity")
    ecs_add(world, e, comp)

    let tbl = ecs_get_table(world, e)
    CHECK(tbl != null, "ecs_get_table returns non-null for entity with component")

    ecs_fini(world)
    end_case()
}

def test_table_count() {
    begin_case("ecs_table_count returns the number of entities in the table")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let comp = ecs_component_register(world, type<Widget>)
    let e1   = ecs_entity_new(world, "TcE1")
    let e2   = ecs_entity_new(world, "TcE2")
    ecs_add(world, e1, comp)
    ecs_add(world, e2, comp)

    let tbl = ecs_get_table(world, e1)
    REQUIRE(tbl != null, "ecs_get_table non-null")

    let cnt = ecs_table_count(tbl)
    CHECK(cnt >= 2, "ecs_table_count >= 2 after adding 2 entities to same archetype")

    ecs_fini(world)
    end_case()
}

def test_table_size() {
    begin_case("ecs_table_size >= ecs_table_count (capacity >= occupancy)")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let comp = ecs_component_register(world, type<Widget>)
    let e    = ecs_entity_new(world, "TsEntity")
    ecs_add(world, e, comp)

    let tbl = ecs_get_table(world, e)
    REQUIRE(tbl != null, "ecs_get_table non-null")

    let sz  = ecs_table_size(tbl)
    let cnt = ecs_table_count(tbl)
    CHECK(sz >= cnt, "ecs_table_size >= ecs_table_count")

    ecs_fini(world)
    end_case()
}

// ---------------------------------------------------------------------------
// ecs_table_get_type / ecs_table_str / ecs_type_str
// ---------------------------------------------------------------------------

def test_table_get_type() {
    begin_case("ecs_table_get_type returns ecs_type_t with count > 0")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let comp = ecs_component_register(world, type<Widget>)
    let e    = ecs_entity_new(world, "TgtEntity")
    ecs_add(world, e, comp)

    let tbl = ecs_get_table(world, e)
    REQUIRE(tbl != null, "ecs_get_table non-null")

    let typ = ecs_table_get_type(tbl)
    CHECK(typ != null,   "ecs_table_get_type returns non-null")
    CHECK(typ.count > 0, "table type has at least one id")

    ecs_fini(world)
    end_case()
}

def test_table_str() {
    begin_case("ecs_table_str returns a non-empty string for a non-empty table")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let comp = ecs_component_register(world, type<Widget>)
    let e    = ecs_entity_new(world, "TstrEntity")
    ecs_add(world, e, comp)

    let tbl = ecs_get_table(world, e)
    REQUIRE(tbl != null, "ecs_get_table non-null")

    let s = ecs_table_str(world, tbl)
    CHECK(s != "", "ecs_table_str returns a non-empty string")

    ecs_fini(world)
    end_case()
}

def test_type_str() {
    begin_case("ecs_type_str returns a non-empty string for an entity type")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let comp = ecs_component_register(world, type<Widget>)
    let e    = ecs_entity_new(world, "TypeStrE")
    ecs_add(world, e, comp)

    let typ = ecs_get_type(world, e)
    REQUIRE(typ != null, "ecs_get_type non-null")

    let s = ecs_type_str(world, typ)
    CHECK(s != "", "ecs_type_str returns a non-empty string")

    ecs_fini(world)
    end_case()
}

// ---------------------------------------------------------------------------
// ecs_table_has_id / ecs_table_get_type_index / ecs_table_get_column_index
// ---------------------------------------------------------------------------

def test_table_has_id() {
    begin_case("ecs_table_has_id returns true for a component that is on the table")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let comp = ecs_component_register(world, type<Widget>)
    let e    = ecs_entity_new(world, "ThiE")
    ecs_add(world, e, comp)

    let tbl = ecs_get_table(world, e)
    REQUIRE(tbl != null, "ecs_get_table non-null")

    CHECK(ecs_table_has_id(world, tbl, comp), "ecs_table_has_id true for Widget")

    ecs_fini(world)
    end_case()
}

def test_table_has_id_false_for_absent_component() {
    begin_case("ecs_table_has_id returns false for absent component")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let comp1 = ecs_component_register(world, type<Widget>)
    let comp2 = ecs_component_register(world, type<Gadget>)
    let e     = ecs_entity_new(world, "ThiFalseE")
    ecs_add(world, e, comp1)  // only comp1

    let tbl = ecs_get_table(world, e)
    REQUIRE(tbl != null, "ecs_get_table non-null")

    CHECK(!ecs_table_has_id(world, tbl, comp2), "ecs_table_has_id false for absent Gadget")

    ecs_fini(world)
    end_case()
}

def test_table_get_type_index() {
    begin_case("ecs_table_get_type_index returns valid index for present component")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let comp = ecs_component_register(world, type<Widget>)
    let e    = ecs_entity_new(world, "TgtiE")
    ecs_add(world, e, comp)

    let tbl = ecs_get_table(world, e)
    REQUIRE(tbl != null, "ecs_get_table non-null")

    let idx = ecs_table_get_type_index(world, tbl, comp)
    CHECK(idx >= 0, "ecs_table_get_type_index returns non-negative for present component")

    ecs_fini(world)
    end_case()
}

def test_table_get_column_index() {
    begin_case("ecs_table_get_column_index returns non-negative for component with data")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let comp = ecs_component_register(world, type<Widget>)
    let e    = ecs_entity_new(world, "TgciE")
    ecs_add(world, e, comp)

    let tbl = ecs_get_table(world, e)
    REQUIRE(tbl != null, "ecs_get_table non-null")

    let col = ecs_table_get_column_index(world, tbl, comp)
    CHECK(col >= 0, "ecs_table_get_column_index returns non-negative for Widget")

    ecs_fini(world)
    end_case()
}

// ---------------------------------------------------------------------------
// ecs_table_column_count / ecs_table_type_to_column_index / ecs_table_column_to_type_index
// ---------------------------------------------------------------------------

def test_table_column_count() {
    begin_case("ecs_table_column_count returns count of data-bearing columns")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let comp = ecs_component_register(world, type<Widget>)
    let e    = ecs_entity_new(world, "TccE")
    ecs_add(world, e, comp)

    let tbl = ecs_get_table(world, e)
    REQUIRE(tbl != null, "ecs_get_table non-null")

    let col_cnt = ecs_table_column_count(tbl)
    CHECK(col_cnt >= 1, "column count is at least 1 for an entity with a component")

    ecs_fini(world)
    end_case()
}

def test_table_type_to_column_index_and_back() {
    begin_case("ecs_table_type_to_column_index and ecs_table_column_to_type_index are inverses")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let comp = ecs_component_register(world, type<Widget>)
    let e    = ecs_entity_new(world, "TtcE")
    ecs_add(world, e, comp)

    let tbl      = ecs_get_table(world, e)
    REQUIRE(tbl != null, "ecs_get_table non-null")

    let type_idx = ecs_table_get_type_index(world, tbl, comp)
    REQUIRE(type_idx >= 0, "type index non-negative")

    let col_idx  = ecs_table_type_to_column_index(tbl, type_idx)
    CHECK(col_idx >= 0, "column index non-negative from type_to_column")

    let back_type_idx = ecs_table_column_to_type_index(tbl, col_idx)
    CHECK(back_type_idx == type_idx, "column_to_type_index returns original type index")

    ecs_fini(world)
    end_case()
}

// ---------------------------------------------------------------------------
// ecs_table_get_column / ecs_table_get_column_size
// ---------------------------------------------------------------------------

def test_table_get_column() {
    begin_case("ecs_table_get_column returns non-null data pointer for a component column")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let comp = ecs_component_register(world, type<Widget>)
    let e    = ecs_entity_new(world, "TgcDataE")
    ecs_add(world, e, comp)

    let tbl     = ecs_get_table(world, e)
    REQUIRE(tbl != null, "ecs_get_table non-null")

    let col_idx = ecs_table_get_column_index(world, tbl, comp)
    REQUIRE(col_idx >= 0, "column index non-negative")

    let col_ptr = ecs_table_get_column(tbl, col_idx, 0)
    CHECK(col_ptr != null, "ecs_table_get_column returns non-null pointer")

    ecs_fini(world)
    end_case()
}

def test_table_get_column_size() {
    begin_case("ecs_table_get_column_size returns component size")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let comp = ecs_component_register(world, type<Widget>)
    let e    = ecs_entity_new(world, "TgcSizeE")
    ecs_add(world, e, comp)

    let tbl     = ecs_get_table(world, e)
    REQUIRE(tbl != null, "ecs_get_table non-null")

    let col_idx = ecs_table_get_column_index(world, tbl, comp)
    REQUIRE(col_idx >= 0, "column index non-negative")

    let sz = ecs_table_get_column_size(tbl, col_idx)
    CHECK(sz == typeinfo sizeof(type<Widget>), "column size matches sizeof(Widget)")

    ecs_fini(world)
    end_case()
}

// ---------------------------------------------------------------------------
// ecs_table_entities
// ---------------------------------------------------------------------------

def test_table_entities() {
    begin_case("ecs_table_entities returns non-null entity array for non-empty table")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let comp = ecs_component_register(world, type<Widget>)
    let e    = ecs_entity_new(world, "TeEntities")
    ecs_add(world, e, comp)

    let tbl = ecs_get_table(world, e)
    REQUIRE(tbl != null, "ecs_get_table non-null")

    let ents = ecs_table_entities(tbl)
    CHECK(ents != null, "ecs_table_entities returns non-null for occupied table")

    ecs_fini(world)
    end_case()
}

// ---------------------------------------------------------------------------
// ecs_table_get_target
// ---------------------------------------------------------------------------

def test_table_get_target() {
    begin_case("ecs_table_get_target returns target for a pair relationship")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let rel    = ecs_new_low_id(world)
    let target = ecs_new(world)
    let e      = ecs_new_w_pair(world, rel, target)

    let tbl = ecs_get_table(world, e)
    REQUIRE(tbl != null, "ecs_get_table non-null")

    let got = ecs_table_get_target(world, tbl, rel, 0)
    CHECK(got == target, "ecs_table_get_target returns correct target for relation")

    ecs_fini(world)
    end_case()
}

// ---------------------------------------------------------------------------
// ecs_table_lock / ecs_table_unlock
// ---------------------------------------------------------------------------

def test_table_lock_unlock() {
    begin_case("ecs_table_lock / ecs_table_unlock do not crash")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let comp = ecs_component_register(world, type<Widget>)
    let e    = ecs_entity_new(world, "TluE")
    ecs_add(world, e, comp)

    let tbl = ecs_get_table(world, e)
    REQUIRE(tbl != null, "ecs_get_table non-null")

    ecs_table_lock(world, tbl)
    ecs_table_unlock(world, tbl)
    CHECK(true, "ecs_table_lock/unlock completed without crash")

    ecs_fini(world)
    end_case()
}

// ---------------------------------------------------------------------------
// ecs_search / ecs_search_offset / ecs_search_relation
// ---------------------------------------------------------------------------

def test_ecs_search() {
    begin_case("ecs_search finds component id index in a table type")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let comp = ecs_component_register(world, type<Widget>)
    let e    = ecs_entity_new(world, "SearchE")
    ecs_add(world, e, comp)

    let tbl = ecs_get_table(world, e)
    REQUIRE(tbl != null, "ecs_get_table non-null")

    var found_id : ecs_id_t = uint64(0)
    let idx = ecs_search(world, tbl, comp, addr(found_id))
    CHECK(idx >= 0, "ecs_search returns non-negative index for present component")
    CHECK(found_id == comp, "ecs_search sets found_id to the searched component")

    ecs_fini(world)
    end_case()
}

def test_ecs_search_offset() {
    begin_case("ecs_search_offset with offset 0 finds the component")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let comp = ecs_component_register(world, type<Widget>)
    let e    = ecs_entity_new(world, "SearchOffE")
    ecs_add(world, e, comp)

    let tbl = ecs_get_table(world, e)
    REQUIRE(tbl != null, "ecs_get_table non-null")

    var found_id : ecs_id_t = uint64(0)
    let idx = ecs_search_offset(world, tbl, 0, comp, addr(found_id))
    CHECK(idx >= 0, "ecs_search_offset(0) finds the component")

    ecs_fini(world)
    end_case()
}

// ---------------------------------------------------------------------------
// ecs_table_add_id / ecs_table_remove_id
// ---------------------------------------------------------------------------

def test_table_add_id() {
    begin_case("ecs_table_add_id returns a table that has the new id")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let comp1 = ecs_component_register(world, type<Widget>)
    let comp2 = ecs_component_register(world, type<Gadget>)
    let e     = ecs_entity_new(world, "TaiE")
    ecs_add(world, e, comp1)

    let tbl      = ecs_get_table(world, e)
    REQUIRE(tbl != null, "ecs_get_table non-null")
    let new_tbl  = ecs_table_add_id(world, tbl, comp2)
    REQUIRE(new_tbl != null, "ecs_table_add_id returns non-null")
    CHECK(ecs_table_has_id(world, new_tbl, comp2), "new table has comp2")

    ecs_fini(world)
    end_case()
}

def test_table_remove_id() {
    begin_case("ecs_table_remove_id returns a table that no longer has the removed id")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let comp1 = ecs_component_register(world, type<Widget>)
    let comp2 = ecs_component_register(world, type<Gadget>)
    let e     = ecs_entity_new(world, "TriE")
    ecs_add(world, e, comp1)
    ecs_add(world, e, comp2)

    let tbl      = ecs_get_table(world, e)
    REQUIRE(tbl != null, "ecs_get_table non-null")
    let new_tbl  = ecs_table_remove_id(world, tbl, comp2)
    REQUIRE(new_tbl != null, "ecs_table_remove_id returns non-null")
    CHECK(!ecs_table_has_id(world, new_tbl, comp2), "new table does not have removed comp2")

    ecs_fini(world)
    end_case()
}

// ---------------------------------------------------------------------------
// ecs_table_find
// ---------------------------------------------------------------------------

def test_table_find() {
    begin_case("ecs_table_find locates or creates a table for given ids")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let comp = ecs_component_register(world, type<Widget>)
    let e    = ecs_entity_new(world, "TfindE")
    ecs_add(world, e, comp)

    let entity_tbl = ecs_get_table(world, e)
    REQUIRE(entity_tbl != null, "ecs_get_table non-null")

    var ids : array<ecs_id_t>
    ids |> push(comp)
    var tbl : ecs_table_t?
    unsafe {
        tbl = ecs_table_find(world, addr(ids[0]), length(ids))
    }
    REQUIRE(tbl != null, "ecs_table_find returns non-null for valid id list")
    CHECK(ecs_table_has_id(world, tbl, comp), "found table has the Widget component")

    ecs_fini(world)
    end_case()
}

[export]
def run_table_api_tests() {
    begin_suite("Table API Bindings")
    test_get_table_non_null()
    test_table_count()
    test_table_size()
    test_table_get_type()
    test_table_str()
    test_type_str()
    test_table_has_id()
    test_table_has_id_false_for_absent_component()
    test_table_get_type_index()
    test_table_get_column_index()
    test_table_column_count()
    test_table_type_to_column_index_and_back()
    test_table_get_column()
    test_table_get_column_size()
    test_table_entities()
    test_table_get_target()
    test_table_lock_unlock()
    test_ecs_search()
    test_ecs_search_offset()
    test_table_add_id()
    test_table_remove_id()
    test_table_find()
    end_suite()
}
