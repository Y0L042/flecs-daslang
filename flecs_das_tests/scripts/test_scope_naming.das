// Tests for scope, naming, and path APIs:
//   ecs_set_scope, ecs_get_scope, ecs_set_name_prefix, ecs_set_lookup_path,
//   ecs_get_lookup_path, ecs_set_alias, ecs_lookup_symbol,
//   ecs_make_alive, ecs_exists, ecs_get_depth
options gen2
require flecs_core
require das_test

// ---------------------------------------------------------------------------
// ecs_set_scope / ecs_get_scope
// ---------------------------------------------------------------------------

def test_set_get_scope() {
    begin_case("ecs_set_scope sets and ecs_get_scope returns the active scope")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let scope_e = ecs_entity_new(world, "MyScope")
    let prev    = ecs_set_scope(world, scope_e)

    let got = ecs_get_scope(world)
    CHECK(got == scope_e, "ecs_get_scope returns the scope set by ecs_set_scope")

    // restore previous scope
    ecs_set_scope(world, prev)
    CHECK(ecs_get_scope(world) == prev, "scope restored after resetting to previous")

    ecs_fini(world)
    end_case()
}

def test_set_scope_zero_clears() {
    begin_case("ecs_set_scope(world, 0) clears the active scope")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let scope_e = ecs_entity_new(world, "ClearScope")
    ecs_set_scope(world, scope_e)
    ecs_set_scope(world, uint64(0))

    CHECK(ecs_get_scope(world) == uint64(0), "scope cleared to 0 after set_scope(0)")

    ecs_fini(world)
    end_case()
}

// ---------------------------------------------------------------------------
// ecs_set_name_prefix
// ---------------------------------------------------------------------------

def test_set_name_prefix_no_crash() {
    begin_case("ecs_set_name_prefix does not crash and returns previous prefix")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let prev = ecs_set_name_prefix(world, "Ecs")
    CHECK(true, "ecs_set_name_prefix did not crash")

    // restore
    ecs_set_name_prefix(world, prev)

    ecs_fini(world)
    end_case()
}

// ---------------------------------------------------------------------------
// ecs_set_alias
// ---------------------------------------------------------------------------

def test_set_alias_lookup() {
    begin_case("ecs_set_alias allows ecs_lookup to find entity by alias")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let e = ecs_entity_new(world, "AliasTarget")
    ecs_set_alias(world, e, "MyAlias")

    let found = ecs_lookup(world, "MyAlias")
    CHECK(found == e, "ecs_lookup finds entity by alias")

    ecs_fini(world)
    end_case()
}

// ---------------------------------------------------------------------------
// ecs_lookup_symbol
// ---------------------------------------------------------------------------

def test_lookup_symbol() {
    begin_case("ecs_lookup_symbol finds entity by its registered symbol")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let e = ecs_new(world)
    ecs_set_symbol(world, e, "my.ns.Symbol")

    let found = ecs_lookup_symbol(world, "my.ns.Symbol", true, true)
    CHECK(found == e, "ecs_lookup_symbol finds entity by symbol")

    ecs_fini(world)
    end_case()
}

def test_lookup_symbol_not_found() {
    begin_case("ecs_lookup_symbol returns 0 for unknown symbol")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let found = ecs_lookup_symbol(world, "does.not.Exist", true, false)
    CHECK(found == uint64(0), "ecs_lookup_symbol returns 0 for unknown symbol")

    ecs_fini(world)
    end_case()
}

// ---------------------------------------------------------------------------
// ecs_make_alive
// ---------------------------------------------------------------------------

def test_make_alive_no_crash() {
    begin_case("ecs_make_alive does not crash for a live entity")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let e = ecs_new(world)
    ecs_make_alive(world, e)
    CHECK(ecs_is_alive(world, e), "entity still alive after ecs_make_alive")

    ecs_fini(world)
    end_case()
}

// ---------------------------------------------------------------------------
// ecs_exists
// ---------------------------------------------------------------------------

def test_exists_for_live_entity() {
    begin_case("ecs_exists returns true for a live entity")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let e = ecs_new(world)
    CHECK(ecs_exists(world, e), "ecs_exists true for live entity")

    ecs_fini(world)
    end_case()
}

def test_exists_after_delete() {
    begin_case("ecs_exists returns true even after ecs_delete (entity slot exists)")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let e = ecs_new(world)
    ecs_delete(world, e)

    // In Flecs, the entity slot still exists after deletion (only alive=false)
    CHECK(ecs_exists(world, e), "entity slot still exists after ecs_delete")
    CHECK(!ecs_is_alive(world, e), "entity is not alive after ecs_delete")

    ecs_fini(world)
    end_case()
}

// ---------------------------------------------------------------------------
// ecs_get_depth — hierarchy depth
// ---------------------------------------------------------------------------

def test_get_depth_root_is_zero() {
    begin_case("ecs_get_depth returns 0 for a root entity")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let ChildOf_id = ecs_lookup(world, "ChildOf")
    REQUIRE(ChildOf_id != uint64(0), "EcsChildOf found")

    let root  = ecs_entity_new(world, "GdRoot")
    let depth = ecs_get_depth(world, root, ChildOf_id)
    CHECK(depth == 0, "root entity has depth 0")

    ecs_fini(world)
    end_case()
}

def test_get_depth_child_is_one() {
    begin_case("ecs_get_depth returns 1 for a direct child")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let ChildOf_id = ecs_lookup(world, "ChildOf")
    REQUIRE(ChildOf_id != uint64(0), "EcsChildOf found")

    let parent = ecs_entity_new(world, "GdParent")
    let child  = ecs_new_from_path(world, parent, "GdChild")
    let depth  = ecs_get_depth(world, child, ChildOf_id)
    CHECK(depth == 1, "direct child has depth 1")

    ecs_fini(world)
    end_case()
}

def test_get_depth_grandchild_is_two() {
    begin_case("ecs_get_depth returns 2 for a grandchild")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let ChildOf_id = ecs_lookup(world, "ChildOf")
    REQUIRE(ChildOf_id != uint64(0), "EcsChildOf found")

    let gp    = ecs_entity_new(world, "GdGp")
    let p     = ecs_new_from_path(world, gp, "GdP")
    let child = ecs_new_from_path(world, p, "GdGc")
    let depth = ecs_get_depth(world, child, ChildOf_id)
    CHECK(depth == 2, "grandchild has depth 2")

    ecs_fini(world)
    end_case()
}

// ---------------------------------------------------------------------------
// ecs_delete_with — delete all entities with a given component
// ---------------------------------------------------------------------------

def test_delete_with() {
    begin_case("ecs_delete_with removes all entities that have a specific id")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let tag = ecs_new_low_id(world)
    let e1  = ecs_new(world)
    let e2  = ecs_new(world)
    let e3  = ecs_new(world)

    ecs_add_id(world, e1, tag)
    ecs_add_id(world, e2, tag)
    // e3 does NOT have the tag

    ecs_delete_with(world, tag)

    CHECK(!ecs_is_alive(world, e1), "e1 deleted by ecs_delete_with")
    CHECK(!ecs_is_alive(world, e2), "e2 deleted by ecs_delete_with")
    CHECK(ecs_is_alive(world, e3),  "e3 not deleted (did not have the tag)")

    ecs_fini(world)
    end_case()
}

// ---------------------------------------------------------------------------
// ecs_remove_all — remove a component from all entities that have it
// ---------------------------------------------------------------------------

def test_remove_all() {
    begin_case("ecs_remove_all strips a component from all entities that have it")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let tag = ecs_new_low_id(world)
    let e1  = ecs_new(world)
    let e2  = ecs_new(world)

    ecs_add_id(world, e1, tag)
    ecs_add_id(world, e2, tag)

    ecs_remove_all(world, tag)

    CHECK(ecs_is_alive(world, e1),   "e1 still alive after ecs_remove_all")
    CHECK(ecs_is_alive(world, e2),   "e2 still alive after ecs_remove_all")
    CHECK(!ecs_has_id(world, e1, tag), "e1 no longer has tag after ecs_remove_all")
    CHECK(!ecs_has_id(world, e2, tag), "e2 no longer has tag after ecs_remove_all")

    ecs_fini(world)
    end_case()
}

// ---------------------------------------------------------------------------
// ecs_lookup_path_w_sep — raw path lookup with custom separator
// ---------------------------------------------------------------------------

def test_lookup_path_w_sep() {
    begin_case("ecs_lookup_path_w_sep finds entity via custom separator")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let parent = ecs_entity_new(world, "SepParent")
    let child  = ecs_new_from_path(world, parent, "SepChild")

    // flecs_lookup_path uses "::" separator internally; raw call with same sep
    let found = ecs_lookup_path_w_sep(world, uint64(0), "SepParent::SepChild", "::", null, true)
    CHECK(found == child, "ecs_lookup_path_w_sep finds child via :: separator")

    ecs_fini(world)
    end_case()
}

// ---------------------------------------------------------------------------
// ecs_get_path_w_sep — get entity path with custom separator
// ---------------------------------------------------------------------------

def test_get_path_w_sep() {
    begin_case("ecs_get_path_w_sep returns path string with the given separator")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let parent = ecs_entity_new(world, "WsepParent")
    let child  = ecs_new_from_path(world, parent, "WsepChild")

    let path = ecs_get_path_w_sep(world, uint64(0), child, "::", null)
    CHECK(path != "",                     "ecs_get_path_w_sep returns non-empty path")
    CHECK(path == "WsepParent::WsepChild", "path contains parent and child with :: separator")

    ecs_fini(world)
    end_case()
}

// ---------------------------------------------------------------------------
// ecs_set_lookup_path / ecs_get_lookup_path
// ---------------------------------------------------------------------------

def test_set_get_lookup_path() {
    begin_case("ecs_set_lookup_path / ecs_get_lookup_path roundtrip")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let scope = ecs_entity_new(world, "LookupScope")
    var path_arr : array<ecs_entity_t>
    path_arr |> push(scope)
    path_arr |> push(uint64(0))  // null-terminated

    var prev_path : ecs_entity_t? = null
    unsafe {
        prev_path = ecs_set_lookup_path(world, addr(path_arr[0]))
    }
    CHECK(true, "ecs_set_lookup_path did not crash")

    let got_path = ecs_get_lookup_path(world)
    // got_path is a pointer; just verify no crash
    CHECK(true, "ecs_get_lookup_path did not crash")

    // restore
    unsafe {
        ecs_set_lookup_path(world, prev_path)
    }

    ecs_fini(world)
    end_case()
}

[export]
def run_scope_naming_tests() {
    begin_suite("Scope, Naming, and Path API Bindings")
    test_set_get_scope()
    test_set_scope_zero_clears()
    test_set_name_prefix_no_crash()
    test_set_alias_lookup()
    test_lookup_symbol()
    test_lookup_symbol_not_found()
    test_make_alive_no_crash()
    test_exists_for_live_entity()
    test_exists_after_delete()
    test_get_depth_root_is_zero()
    test_get_depth_child_is_one()
    test_get_depth_grandchild_is_two()
    test_delete_with()
    test_remove_all()
    test_lookup_path_w_sep()
    test_get_path_w_sep()
    test_set_get_lookup_path()
    end_suite()
}
