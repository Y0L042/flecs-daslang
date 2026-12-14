// Tests for both flecs hierarchy storages:
//   ChildOf pair storage (fragmenting)  -- ecs_new_w_pair(world, EcsChildOf, p)
//   Parent component storage (4.1.6)    -- ecs_new_w_parent / ecs_set_parent
//
// The storage-agnostic reads (ecs_get_parent, ecs_children) are asserted against
// BOTH storages, since the Hierarchies manual guarantees they work for either.
// Also covers OrderedChildren, ParentDepth, recursive cleanup, and paths.
options gen2
require flecs_core
require das_test

// ---------------------------------------------------------------------------
// ChildOf storage
// ---------------------------------------------------------------------------

def test_childof_get_parent() {
    begin_case("ChildOf: ecs_get_parent returns the parent")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let parent = ecs_entity_new(world, "Ship")
    let child  = ecs_new_w_pair(world, EcsChildOf, parent)

    CHECK(ecs_get_parent(world, child) == parent, "get_parent returns parent for ChildOf child")
    CHECK(ecs_get_parent(world, parent) == uint64(0), "root entity has no parent")

    ecs_fini(world)
    end_case()
}

def test_childof_children_iteration() {
    begin_case("ChildOf: ecs_children_each yields all children")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let parent = ecs_entity_new(world, "Ship")
    let a = ecs_new_w_pair(world, EcsChildOf, parent)
    let b = ecs_new_w_pair(world, EcsChildOf, parent)

    var seen_a = false
    var seen_b = false
    var count  = 0
    ecs_children_each(world, parent) <| $(child : ecs_entity_t) {
        if (child == a) { seen_a = true; }
        if (child == b) { seen_b = true; }
        count++
    }

    CHECK(seen_a, "first ChildOf child was iterated")
    CHECK(seen_b, "second ChildOf child was iterated")
    CHECK(count == 2, "exactly two children iterated")

    ecs_fini(world)
    end_case()
}

def test_childof_parent_in_type() {
    begin_case("ChildOf: parent appears in the child's type")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let parent = ecs_entity_new(world, "Ship")
    let child  = ecs_new_w_pair(world, EcsChildOf, parent)

    let pair = ecs_make_pair(EcsChildOf, parent)
    CHECK(ecs_has_id(world, child, pair), "child has the (ChildOf, parent) pair in its type")

    ecs_fini(world)
    end_case()
}

// ---------------------------------------------------------------------------
// Parent storage (non-fragmenting, 4.1.6)
// ---------------------------------------------------------------------------

def test_parent_get_parent() {
    begin_case("Parent: ecs_get_parent returns the parent")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let parent = ecs_entity_new(world, "Ship")
    let child  = ecs_new_child(world, parent, "Cockpit")

    CHECK(child != uint64(0), "ecs_new_child created a child")
    CHECK(ecs_get_parent(world, child) == parent, "get_parent returns parent for Parent-storage child")

    ecs_fini(world)
    end_case()
}

def test_parent_children_iteration() {
    begin_case("Parent: ecs_children_each yields Parent-storage children")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let parent = ecs_entity_new(world, "Ship")
    let a = ecs_new_child(world, parent, "Cockpit")
    let b = ecs_new_child(world, parent, "Engine")

    var seen_a = false
    var seen_b = false
    ecs_children_each(world, parent) <| $(child : ecs_entity_t) {
        if (child == a) { seen_a = true; }
        if (child == b) { seen_b = true; }
    }

    CHECK(seen_a, "first Parent-storage child was iterated")
    CHECK(seen_b, "second Parent-storage child was iterated")

    ecs_fini(world)
    end_case()
}

def test_parent_not_in_type() {
    begin_case("Parent: parent does NOT appear in the child's type")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let parent = ecs_entity_new(world, "Ship")
    let child  = ecs_new_child(world, parent, "Cockpit")

    // This is the defining difference from ChildOf storage: no (ChildOf, parent)
    // pair is added, so the hierarchy does not fragment the table layout.
    let pair = ecs_make_pair(EcsChildOf, parent)
    CHECK(!ecs_has_id(world, child, pair), "Parent-storage child has no (ChildOf, parent) pair")
    CHECK(ecs_has_parent_component(world, child), "Parent-storage child has the Parent component")

    ecs_fini(world)
    end_case()
}

def test_set_parent_component() {
    begin_case("Parent: ecs_set_parent attaches an existing entity to a parent")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let parent = ecs_entity_new(world, "Ship")
    let child  = ecs_entity_new(world, "Loose")

    CHECK(ecs_get_parent(world, child) == uint64(0), "entity starts with no parent")
    ecs_set_parent(world, child, parent)

    CHECK(ecs_get_parent(world, child) == parent, "ecs_set_parent set the parent")
    CHECK(ecs_get_parent_component(world, child) == parent, "Parent component reads back the parent")

    ecs_fini(world)
    end_case()
}

def test_remove_parent() {
    begin_case("Parent: ecs_remove_parent detaches the child")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let parent = ecs_entity_new(world, "Ship")
    let child  = ecs_new_child(world, parent, "Cockpit")
    REQUIRE(ecs_get_parent(world, child) == parent, "child starts attached")

    ecs_remove_parent(world, child)

    CHECK(ecs_get_parent(world, child) == uint64(0), "child has no parent after remove")
    CHECK(!ecs_has_parent_component(world, child), "Parent component removed")

    ecs_fini(world)
    end_case()
}

def test_get_parent_component_on_childof() {
    begin_case("Parent: ecs_get_parent_component returns 0 for a ChildOf child")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let parent = ecs_entity_new(world, "Ship")
    let child  = ecs_new_w_pair(world, EcsChildOf, parent)

    // Storage-specific read: only sees the Parent component, not ChildOf pairs.
    CHECK(ecs_get_parent_component(world, child) == uint64(0),
          "Parent-component read is 0 for a ChildOf child")
    CHECK(ecs_get_parent(world, child) == parent,
          "storage-agnostic read still finds the parent")

    ecs_fini(world)
    end_case()
}

// ---------------------------------------------------------------------------
// ParentDepth
// ---------------------------------------------------------------------------

def test_parent_depth() {
    begin_case("Parent: ecs_get_parent_depth reports hierarchy depth")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let root  = ecs_entity_new(world, "Root")
    let lvl1  = ecs_new_child(world, root, "L1")
    let lvl2  = ecs_new_child(world, lvl1, "L2")

    CHECK(ecs_get_parent_depth(world, root) == 0, "root is at depth 0")
    CHECK(ecs_get_parent_depth(world, lvl1) == 1, "first-level child is at depth 1")
    CHECK(ecs_get_parent_depth(world, lvl2) == 2, "second-level child is at depth 2")

    ecs_fini(world)
    end_case()
}

def test_parent_depth_childof_is_zero() {
    begin_case("ParentDepth is 0 for ChildOf children (pair not used by that storage)")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let parent = ecs_entity_new(world, "Ship")
    let child  = ecs_new_w_pair(world, EcsChildOf, parent)

    CHECK(ecs_get_parent_depth(world, child) == 0, "ChildOf child has no ParentDepth pair")

    ecs_fini(world)
    end_case()
}

// ---------------------------------------------------------------------------
// Recursive cleanup (both storages)
// ---------------------------------------------------------------------------

def test_childof_recursive_cleanup() {
    begin_case("ChildOf: deleting a parent deletes descendants")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let spaceship = ecs_entity_new(world, "Spaceship")
    let cockpit   = ecs_new_w_pair(world, EcsChildOf, spaceship)
    let pilot     = ecs_new_w_pair(world, EcsChildOf, cockpit)

    ecs_delete(world, spaceship)

    CHECK(!ecs_is_alive(world, spaceship), "parent deleted")
    CHECK(!ecs_is_alive(world, cockpit),   "child deleted")
    CHECK(!ecs_is_alive(world, pilot),     "grandchild deleted")

    ecs_fini(world)
    end_case()
}

def test_parent_recursive_cleanup() {
    begin_case("Parent: deleting a parent deletes descendants")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let spaceship = ecs_entity_new(world, "Spaceship")
    let cockpit   = ecs_new_child(world, spaceship, "Cockpit")
    let pilot     = ecs_new_child(world, cockpit, "Pilot")

    ecs_delete(world, spaceship)

    CHECK(!ecs_is_alive(world, spaceship), "parent deleted")
    CHECK(!ecs_is_alive(world, cockpit),   "child deleted")
    CHECK(!ecs_is_alive(world, pilot),     "grandchild deleted")

    ecs_fini(world)
    end_case()
}

// ---------------------------------------------------------------------------
// Recursive traversal helpers
// ---------------------------------------------------------------------------

def test_children_each_recursive() {
    begin_case("ecs_children_each_recursive visits all descendants depth-first")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let root = ecs_entity_new(world, "Root")
    let a    = ecs_new_w_pair(world, EcsChildOf, root)
    let b    = ecs_new_w_pair(world, EcsChildOf, root)
    let a1   = ecs_new_w_pair(world, EcsChildOf, a)

    var count = 0
    var seen_a1 = false
    ecs_children_each_recursive(world, root) <| $(child : ecs_entity_t) {
        if (child == a1) { seen_a1 = true; }
        count++
    }

    CHECK(count == 3, "visited all three descendants")
    CHECK(seen_a1, "nested grandchild was visited")

    ecs_fini(world)
    end_case()
}

def test_children_count_and_array() {
    begin_case("ecs_children_count / ecs_children_array report direct children")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let root = ecs_entity_new(world, "Root")
    ecs_new_w_pair(world, EcsChildOf, root)
    ecs_new_w_pair(world, EcsChildOf, root)

    CHECK(ecs_children_count(world, root) == 2, "child count is 2")

    var kids <- ecs_children_array(world, root)
    CHECK(length(kids) == 2, "children array has 2 entries")
    delete kids

    ecs_fini(world)
    end_case()
}

// ---------------------------------------------------------------------------
// OrderedChildren
// ---------------------------------------------------------------------------

def test_ordered_children() {
    begin_case("OrderedChildren: ecs_get_ordered_children preserves creation order")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let parent = ecs_entity_new(world, "Ship")
    ecs_mark_ordered_children(world, parent)

    let first  = ecs_new_w_pair(world, EcsChildOf, parent)
    let second = ecs_new_w_pair(world, EcsChildOf, parent)
    let third  = ecs_new_w_pair(world, EcsChildOf, parent)

    var ordered <- ecs_ordered_children_array(world, parent)
    REQUIRE(length(ordered) == 3, "three ordered children returned")
    CHECK(ordered[0] == first,  "first child is in position 0")
    CHECK(ordered[1] == second, "second child is in position 1")
    CHECK(ordered[2] == third,  "third child is in position 2")
    delete ordered

    ecs_fini(world)
    end_case()
}

def test_set_children_order() {
    begin_case("OrderedChildren: ecs_set_children_order applies a custom order")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let parent = ecs_entity_new(world, "Ship")
    ecs_mark_ordered_children(world, parent)

    let a = ecs_new_w_pair(world, EcsChildOf, parent)
    let b = ecs_new_w_pair(world, EcsChildOf, parent)

    // Reverse the order.
    var desired : array<ecs_entity_t>
    desired |> push(b)
    desired |> push(a)
    ecs_set_children_order(world, parent, desired)
    delete desired

    var ordered <- ecs_ordered_children_array(world, parent)
    REQUIRE(length(ordered) == 2, "two ordered children returned")
    CHECK(ordered[0] == b, "custom order placed b first")
    CHECK(ordered[1] == a, "custom order placed a second")
    delete ordered

    ecs_fini(world)
    end_case()
}

// ---------------------------------------------------------------------------
// Paths and lookup (work with both storages)
// ---------------------------------------------------------------------------

def test_childof_path_roundtrip() {
    begin_case("ChildOf: ecs_get_path / ecs_lookup_from round-trip")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let parent = ecs_entity_new(world, "Ship")
    let child  = ecs_new_from_path(world, parent, "Cockpit")

    let path = ecs_get_path(world, child)
    CHECK(path == "Ship::Cockpit", "path is Ship::Cockpit")
    CHECK(ecs_lookup_from(world, uint64(0), path) == child, "lookup by full path returns the child")

    ecs_fini(world)
    end_case()
}

def test_parent_path_roundtrip() {
    begin_case("Parent: named Parent-storage child resolves by path")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let parent = ecs_entity_new(world, "Ship")
    let child  = ecs_new_child(world, parent, "Cockpit")

    // Name lookups are documented to work with both storages.
    CHECK(ecs_lookup_from(world, parent, "Cockpit") == child,
          "child resolves by name relative to its parent")

    ecs_fini(world)
    end_case()
}

// ---------------------------------------------------------------------------
// Mixed storage under one parent
// ---------------------------------------------------------------------------

def test_mixed_storage_children() {
    begin_case("A single parent may mix ChildOf and Parent children")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let parent   = ecs_entity_new(world, "Ship")
    let childof  = ecs_new_w_pair(world, EcsChildOf, parent)
    let parented = ecs_new_child(world, parent, "Engine")

    var seen_childof  = false
    var seen_parented = false
    ecs_children_each(world, parent) <| $(child : ecs_entity_t) {
        if (child == childof)  { seen_childof = true; }
        if (child == parented) { seen_parented = true; }
    }

    CHECK(seen_childof,  "ChildOf child iterated")
    CHECK(seen_parented, "Parent-storage child iterated")

    ecs_fini(world)
    end_case()
}

[export]
def run_hierarchy_tests() {
    begin_suite("Hierarchy APIs (ChildOf and Parent storage)")

    // ChildOf storage
    test_childof_get_parent()
    test_childof_children_iteration()
    test_childof_parent_in_type()

    // Parent storage
    test_parent_get_parent()
    test_parent_children_iteration()
    test_parent_not_in_type()
    test_set_parent_component()
    test_remove_parent()
    test_get_parent_component_on_childof()

    // ParentDepth
    test_parent_depth()
    test_parent_depth_childof_is_zero()

    // Recursive cleanup
    test_childof_recursive_cleanup()
    test_parent_recursive_cleanup()

    // Traversal helpers
    test_children_each_recursive()
    test_children_count_and_array()

    // OrderedChildren
    test_ordered_children()
    test_set_children_order()

    // Paths
    test_childof_path_roundtrip()
    test_parent_path_roundtrip()

    // Mixed
    test_mixed_storage_children()

    end_suite()
}
