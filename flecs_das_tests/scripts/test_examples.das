// Full Flecs example tests — each test replicates a canonical Flecs usage pattern.
// These are integration-level tests that exercise multiple bindings together.
options gen2
require flecs_core
require flecs_boost
require das_test

// ---------------------------------------------------------------------------
// Example: Hello World (create entity, add tags, iterate)
// ---------------------------------------------------------------------------

struct Human {}
struct Npc {}
struct Warrior {}

def test_example_hello_world() {
    begin_case("Hello World: create entities with tags and iterate them")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let Human_id   = ecs_component_register(world, type<Human>)
    let Npc_id     = ecs_component_register(world, type<Npc>)
    let Warrior_id = ecs_component_register(world, type<Warrior>)

    let alice = ecs_entity_new(world, "Alice")
    ecs_add(world, alice, Human_id)
    ecs_add(world, alice, Warrior_id)

    let bob = ecs_entity_new(world, "Bob")
    ecs_add(world, bob, Human_id)
    ecs_add(world, bob, Npc_id)

    let goblin = ecs_entity_new(world, "Goblin")
    ecs_add(world, goblin, Npc_id)

    // Query: all Humans
    var human_count = 0
    var it          = ecs_each(world, Human_id)
    unsafe {
        while (ecs_each_next(addr(it))) {
            human_count += it.count
        }
    }
    CHECK(human_count == 2, "exactly 2 Human entities")

    // Query: all NPCs
    var npc_count = 0
    var it2       = ecs_each(world, Npc_id)
    unsafe {
        while (ecs_each_next(addr(it2))) {
            npc_count += it2.count
        }
    }
    CHECK(npc_count == 2, "exactly 2 NPC entities")

    // Query: Warriors
    var warrior_count = 0
    var it3           = ecs_each(world, Warrior_id)
    unsafe {
        while (ecs_each_next(addr(it3))) {
            warrior_count += it3.count
        }
    }
    CHECK(warrior_count == 1, "exactly 1 Warrior entity")

    ecs_fini(world)
    end_case()
}

// ---------------------------------------------------------------------------
// Example: Position + Velocity system (the canonical ECS example)
// ---------------------------------------------------------------------------

struct Pos2 {
    x : double
    y : double
}

struct Vel2 {
    x : double
    y : double
}

def test_example_position_velocity() {
    begin_case("Position+Velocity: set, query, and update component data")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let pos_id = ecs_component_register(world, type<Pos2>)
    let vel_id = ecs_component_register(world, type<Vel2>)

    let e1 = ecs_entity_new(world, "e1")
    ecs_set(world, e1, pos_id, Pos2(x = 10.0d, y = 20.0d))
    ecs_set(world, e1, vel_id, Vel2(x = 1.0d, y = 2.0d))

    let e2 = ecs_entity_new(world, "e2")
    ecs_set(world, e2, pos_id, Pos2(x = 10.0d, y = 20.0d))
    ecs_set(world, e2, vel_id, Vel2(x = 3.0d, y = 4.0d))

    // e3 only has Position — must NOT match query
    let e3 = ecs_entity_new(world, "e3")
    ecs_set(world, e3, pos_id, Pos2(x = 5.0d, y = 5.0d))

    // Build query: Position (inout), Velocity (in)
    var terms : array<ecs_term_t>
    terms |> push(ecs_term(pos_id, EcsInOut))
    terms |> push(ecs_term(vel_id, EcsIn))
    let q = ecs_query_builder(world, terms, EcsQueryCacheAuto)
    REQUIRE(q != null, "pos+vel query built successfully")

    var matched = 0
    var it      = ecs_query_iter(world, q)
    while (ecs_query_next_iter(it)) {
        unsafe {
            var p = ecs_field_get(it, type<Pos2>, 0)
            var v = ecs_field_get(it, type<Vel2>, 1)
            for (i in range(it.count)) {
                p[i].x += v[i].x
                p[i].y += v[i].y
                matched++
            }
        }
    }
    CHECK(matched == 2, "only 2 entities matched (e3 has no Velocity)")

    // Verify updated positions
    let p1 = ecs_get(world, e1, pos_id, type<Pos2>)
    REQUIRE(p1 != null, "e1 pos non-null after update")
    CHECK(p1[0].x == 11.0d, "e1 x updated correctly")
    CHECK(p1[0].y == 22.0d, "e1 y updated correctly")

    let p2 = ecs_get(world, e2, pos_id, type<Pos2>)
    REQUIRE(p2 != null, "e2 pos non-null after update")
    CHECK(p2[0].x == 13.0d, "e2 x updated correctly")
    CHECK(p2[0].y == 24.0d, "e2 y updated correctly")

    ecs_query_fini(q)
    ecs_fini(world)
    end_case()
}

// ---------------------------------------------------------------------------
// Example: Prefab / IsA inheritance
// ---------------------------------------------------------------------------

struct Armor {
    defense : int
}

def test_example_prefab_inheritance() {
    begin_case("Prefab: derived entity inherits components from base via IsA")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let armor_id = ecs_component_register(world, type<Armor>)
    let IsA_id   = ecs_lookup(world, "IsA")
    REQUIRE(IsA_id != uint64(0), "EcsIsA found")

    // Create a base entity (acts as prefab)
    let base = ecs_entity_new(world, "BaseWarrior")
    ecs_set(world, base, armor_id, Armor(defense = 50))

    // Derived entity: Alice IsA BaseWarrior
    let alice = ecs_entity_new(world, "Alice2")
    ecs_add_id(world, alice, ecs_make_pair(IsA_id, base))

    // Alice should see Base's armor
    CHECK(ecs_has_id(world, alice, armor_id),   "Alice inherits Armor from base")
    CHECK(!ecs_owns_id(world, alice, armor_id), "Alice does not own Armor (inherited)")

    let armor_ptr = ecs_get(world, alice, armor_id, type<Armor>)
    REQUIRE(armor_ptr != null, "inherited armor component is accessible")
    CHECK(armor_ptr[0].defense == 50, "inherited armor has correct value")

    ecs_fini(world)
    end_case()
}

// ---------------------------------------------------------------------------
// Example: Hierarchy with parent-child relationships
// ---------------------------------------------------------------------------

def test_example_hierarchy() {
    begin_case("Hierarchy: parent-child traversal via ecs_children_each")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let root = ecs_entity_new(world, "HierarchyRoot")
    let c1   = ecs_new_from_path(world, root, "Child1")
    let c2   = ecs_new_from_path(world, root, "Child2")
    let c3   = ecs_new_from_path(world, root, "Child3")
    let gc1  = ecs_new_from_path(world, c1, "Grandchild1")

    // Direct children of root
    var children : array<ecs_entity_t>
    ecs_children_each(world, root) <| $(child : ecs_entity_t) {
        children |> push(child)
    }
    CHECK(length(children) == 3, "root has exactly 3 direct children")

    // Verify grandchild parent chain
    CHECK(ecs_get_parent(world, gc1) == c1,   "gc1 parent is c1")
    CHECK(ecs_get_parent(world, c1) == root,  "c1 parent is root")

    // Path resolution
    let path = ecs_get_path(world, gc1)
    CHECK(path == "HierarchyRoot::Child1::Grandchild1", "full path resolves correctly")

    ecs_fini(world)
    end_case()
}

// ---------------------------------------------------------------------------
// Example: Relationship graph (Likes, Eats, Owns)
// ---------------------------------------------------------------------------

def test_example_relationships() {
    begin_case("Relationships: pair add/has/remove and ecs_get_target")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let Likes  = ecs_entity_new(world, "Likes")
    let Eats   = ecs_entity_new(world, "Eats")
    let Apples = ecs_entity_new(world, "Apples")
    let Pizza  = ecs_entity_new(world, "Pizza")

    let alice = ecs_entity_new(world, "Alice3")
    ecs_add_pair(world, alice, Likes, Apples)
    ecs_add_pair(world, alice, Eats, Pizza)

    CHECK(ecs_has_pair(world, alice, Likes, Apples), "Alice likes Apples")
    CHECK(ecs_has_pair(world, alice, Eats, Pizza),   "Alice eats Pizza")
    CHECK(!ecs_has_pair(world, alice, Likes, Pizza), "Alice does not like Pizza")

    let likes_target = ecs_get_target(world, alice, Likes, 0)
    CHECK(likes_target == Apples, "ecs_get_target for Likes returns Apples")

    ecs_remove_pair(world, alice, Eats, Pizza)
    CHECK(!ecs_has_pair(world, alice, Eats, Pizza), "Alice no longer eats Pizza after remove")

    ecs_fini(world)
    end_case()
}

// ---------------------------------------------------------------------------
// Example: Multiple archetypes — query matches across different component combos
// ---------------------------------------------------------------------------

struct Speed {
    value : float
}

struct Flying {}

def test_example_multi_archetype_query() {
    begin_case("Multi-archetype: query matches entities with different component combos")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let speed_id  = ecs_component_register(world, type<Speed>)
    let flying_id = ecs_component_register(world, type<Flying>)

    // Archetype A: Speed only
    let e1 = ecs_entity_new(world, "Runner")
    ecs_set(world, e1, speed_id, Speed(value = 5.0f))

    // Archetype B: Speed + Flying
    let e2 = ecs_entity_new(world, "Eagle")
    ecs_set(world, e2, speed_id, Speed(value = 20.0f))
    ecs_add(world, e2, flying_id)

    // Archetype C: Flying only (no Speed — should not match)
    let e3 = ecs_entity_new(world, "Blimp")
    ecs_add(world, e3, flying_id)

    // Query: has Speed
    var speed_count = 0
    var terms : array<ecs_term_t>
    terms |> push(ecs_term(speed_id))
    let q = ecs_query_builder(world, terms, EcsQueryCacheNone)
    REQUIRE(q != null, "speed query built")

    var it = ecs_query_iter(world, q)
    while (ecs_query_next_iter(it)) {
        speed_count += it.count
    }
    CHECK(speed_count == 2, "exactly 2 entities have Speed (Runner + Eagle)")

    ecs_query_fini(q)
    ecs_fini(world)
    end_case()
}

// ---------------------------------------------------------------------------
// Example: Bulk entity creation + query
// ---------------------------------------------------------------------------

struct Particle {
    lifetime : float
}

def test_example_bulk_entities() {
    begin_case("Bulk creation: ecs_bulk_new + query covers all created entities")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let part_id = ecs_component_register(world, type<Particle>)

    // Create 100 entities at once
    let arr = ecs_bulk_new(world, part_id, 100)
    REQUIRE(arr != null, "ecs_bulk_new returned non-null")

    CHECK(ecs_count(world, part_id) == 100, "100 entities have Particle after bulk_new")

    // Iterate them with a query
    var terms : array<ecs_term_t>
    terms |> push(ecs_term(part_id))
    let q = ecs_query_builder(world, terms, EcsQueryCacheAuto)
    REQUIRE(q != null, "query built")

    var count = 0
    var it    = ecs_query_iter(world, q)
    while (ecs_query_next_iter(it)) {
        count += it.count
    }
    CHECK(count == 100, "query iterates all 100 bulk-created entities")

    ecs_query_fini(q)
    ecs_fini(world)
    end_case()
}

// ---------------------------------------------------------------------------
// Example: Frame-based simulation loop with world info
// ---------------------------------------------------------------------------

def test_example_simulation_loop() {
    begin_case("Simulation loop: frame_begin/end updates world info over 5 frames")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let FRAMES = 5
    for (frame in range(FRAMES)) {
        ecs_frame_begin(world, 0.016f)
        ecs_frame_end(world)
    }

    let info = ecs_get_world_info(world)
    REQUIRE(info != null, "world info non-null")
    CHECK(info.frame_count_total >= int64(FRAMES), "frame_count_total >= 5 after 5 frames")

    ecs_fini(world)
    end_case()
}

// ---------------------------------------------------------------------------
// Example: ECS query expr string — Layer 2b pattern
// ---------------------------------------------------------------------------

struct Coord {
    x : float
    y : float
}

struct Direction {
    angle : float
}

def test_example_expression_query() {
    begin_case("Expression query: ecs_query_str(world, expr) iterates matching entities")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let coord_id = ecs_component_register(world, type<Coord>)
    let dir_id   = ecs_component_register(world, type<Direction>)

    let e1 = ecs_entity_new(world, "Ship1")
    ecs_set(world, e1, coord_id, Coord(x = 0.0f, y = 0.0f))
    ecs_set(world, e1, dir_id, Direction(angle = 90.0f))

    let e2 = ecs_entity_new(world, "Ship2")
    ecs_set(world, e2, coord_id, Coord(x = 5.0f, y = 5.0f))
    ecs_set(world, e2, dir_id, Direction(angle = 180.0f))

    // e3 has coord but no direction
    let e3 = ecs_entity_new(world, "Debris")
    ecs_set(world, e3, coord_id, Coord(x = 1.0f, y = 1.0f))

    let q = ecs_query_str(world, "Coord, [in] Direction")
    REQUIRE(q != null, "expression query init succeeded")

    var matched = 0
    var it      = ecs_query_iter(world, q)
    while (ecs_query_next_iter(it)) {
        matched += it.count
    }
    CHECK(matched == 2, "expression query matched exactly 2 ships")

    ecs_query_fini(q)
    ecs_fini(world)
    end_case()
}

// ---------------------------------------------------------------------------
// Example: Raw Layer 1 — full Position/Velocity using only C bindings
// ---------------------------------------------------------------------------

struct PosRaw {
    x : double
    y : double
}

struct VelRaw {
    x : double
    y : double
}

def test_example_raw_layer1() {
    begin_case("Raw Layer 1: component register + query + iterate using only C bindings")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    // Register Position
    let pos_edesc = ecs_entity_desc_t(name = "PosRaw", use_low_id = true)
    var pos_e : ecs_entity_t
    unsafe {
        pos_e = ecs_entity_init(world, addr(pos_edesc))
    }
    var pos_cdesc = ecs_component_desc_t(
        entity = pos_e,
        vtype  = ecs_type_info_t(size = typeinfo sizeof(type<PosRaw>), alignment = typeinfo alignof(type<PosRaw>))
    )
    var pos_id : ecs_entity_t
    unsafe {
        pos_id = ecs_component_init(world, addr(pos_cdesc))
    }

    // Register Velocity
    let vel_edesc = ecs_entity_desc_t(name = "VelRaw", use_low_id = true)
    var vel_e : ecs_entity_t
    unsafe {
        vel_e = ecs_entity_init(world, addr(vel_edesc))
    }
    var vel_cdesc : ecs_component_desc_t
    vel_cdesc.entity      = vel_e
    vel_cdesc.vtype.size      = typeinfo sizeof(type<VelRaw>)
    vel_cdesc.vtype.alignment = typeinfo alignof(type<VelRaw>)
    var vel_id : ecs_entity_t
    unsafe {
        vel_id = ecs_component_init(world, addr(vel_cdesc))
    }

    // Build query
    var q_desc : ecs_query_desc_t
    flecs_query_desc_set_term(q_desc, 0, pos_id, EcsInOutDefault)
    flecs_query_desc_set_term(q_desc, 1, vel_id, EcsIn)
    flecs_query_desc_set_cache_kind(q_desc, EcsQueryCacheAuto)
    var q : ecs_query_t?
    unsafe {
        q = ecs_query_init(world, addr(q_desc))
    }
    REQUIRE(q != null, "raw layer1 query init succeeded")

    // Create e1
    let e1_desc = ecs_entity_desc_t(name = "RawE1")
    var e1 : ecs_entity_t
    unsafe {
        e1 = ecs_entity_init(world, addr(e1_desc))
    }
    var e1_pos = PosRaw(x = 10.0d, y = 20.0d)
    var e1_vel = VelRaw(x = 1.0d, y = 2.0d)
    unsafe {
        flecs_set_id(world, e1, pos_id, typeinfo sizeof(type<PosRaw>), addr(e1_pos))
        flecs_set_id(world, e1, vel_id, typeinfo sizeof(type<VelRaw>), addr(e1_vel))
    }

    // Create e2 (Pos only — won't match)
    let e2_desc = ecs_entity_desc_t(name = "RawE2")
    var e2 : ecs_entity_t
    unsafe {
        e2 = ecs_entity_init(world, addr(e2_desc))
    }
    var e2_pos = PosRaw(x = 5.0d, y = 5.0d)
    unsafe {
        flecs_set_id(world, e2, pos_id, typeinfo sizeof(type<PosRaw>), addr(e2_pos))
    }

    // Iterate and update
    var matched = 0
    var it      = ecs_query_iter(world, q)
    unsafe {
        while (ecs_query_next(addr(it))) {
            var p = reinterpret<PosRaw?>(flecs_field_w_size(addr(it), typeinfo sizeof(type<PosRaw>), int8(0)))
            var v = reinterpret<VelRaw?>(flecs_field_w_size(addr(it), typeinfo sizeof(type<VelRaw>), int8(1)))
            for (i in range(it.count)) {
                p[i].x += v[i].x
                p[i].y += v[i].y
                matched++
            }
        }
    }
    CHECK(matched == 1, "raw layer1 query matched exactly 1 entity")

    // Verify updated e1
    let p1 = ecs_get(world, e1, pos_id, type<PosRaw>)
    REQUIRE(p1 != null, "e1 pos readable after raw update")
    CHECK(p1[0].x == 11.0d, "raw e1 x updated correctly")
    CHECK(p1[0].y == 22.0d, "raw e1 y updated correctly")

    ecs_query_fini(q)
    ecs_fini(world)
    end_case()
}

// ---------------------------------------------------------------------------
// Example: Optional component in query (EcsOptional)
// ---------------------------------------------------------------------------

struct Shield {
    block : int
}

def test_example_optional_component() {
    begin_case("Optional component: query with EcsOptional matches entities with and without it")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let comp1 = ecs_component_register(world, type<Armor>)
    let comp2 = ecs_component_register(world, type<Shield>)

    let e1 = ecs_entity_new(world, "OptE1")
    ecs_add(world, e1, comp1)
    ecs_add(world, e1, comp2)

    let e2 = ecs_entity_new(world, "OptE2")
    ecs_add(world, e2, comp1)  // no shield

    var terms : array<ecs_term_t>
    terms |> push(ecs_term(comp1))
    terms |> push(ecs_term_t(id = comp2, inout = int16(EcsIn), oper = int16(EcsOptional)))

    let q = ecs_query_builder(world, terms, EcsQueryCacheNone)
    REQUIRE(q != null, "optional query built")

    var matched = 0
    var it      = ecs_query_iter(world, q)
    while (ecs_query_next_iter(it)) {
        matched += it.count
    }
    CHECK(matched == 2, "optional query matches both entities (with and without Shield)")

    ecs_query_fini(q)
    ecs_fini(world)
    end_case()
}

// ---------------------------------------------------------------------------
// Example: Deferred operations in a simulated system
// ---------------------------------------------------------------------------

struct Dead {}

def test_example_deferred_system() {
    begin_case("Deferred system: delete dead entities after iteration completes")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let alive_id = ecs_component_register(world, type<Particle>)
    let dead_id  = ecs_component_register(world, type<Dead>)

    // Create 5 entities; mark 2 as dead
    var entities : array<ecs_entity_t>
    for (i in range(5)) {
        let e = ecs_entity_new(world, "DeferE{i}")
        ecs_add(world, e, alive_id)
        entities |> push(e)
    }
    ecs_add(world, entities[1], dead_id)
    ecs_add(world, entities[3], dead_id)

    // Collect dead entities during iteration, delete after
    var terms : array<ecs_term_t>
    terms |> push(ecs_term(dead_id))
    let q = ecs_query_builder(world, terms, EcsQueryCacheNone)
    REQUIRE(q != null, "dead query built")

    var to_delete : array<ecs_entity_t>
    var it        = ecs_query_iter(world, q)
    while (ecs_query_next_iter(it)) {
        for (i in range(it.count)) {
            to_delete |> push(it.entities[i])
        }
    }

    var stage = ecs_get_stage(world, 0)
    for (dead_e in to_delete) {
        ecs_delete(stage, dead_e)
    }
    ecs_merge(stage)

    CHECK(ecs_count(world, alive_id) == 3, "3 alive entities remain after deleting 2 dead ones")
    CHECK(ecs_count(world, dead_id) == 0,  "no dead entities remain after deferred delete")

    ecs_query_fini(q)
    ecs_fini(world)
    end_case()
}

// ---------------------------------------------------------------------------
// Example: ecs_entity_each — inspect all components on an entity
// ---------------------------------------------------------------------------

def test_example_entity_inspection() {
    begin_case("Entity inspection: ecs_entity_each lists all component ids")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let comp1 = ecs_component_register(world, type<Pos2>)
    let comp2 = ecs_component_register(world, type<Vel2>)
    let tag   = ecs_new_low_id(world)

    let e = ecs_entity_new(world, "InspectEntity")
    ecs_add(world, e, comp1)
    ecs_add(world, e, comp2)
    ecs_add(world, e, tag)

    var ids_found : array<ecs_id_t>
    ecs_entity_each(world, e) <| $(id : ecs_entity_t) {
        ids_found |> push(id)
    }

    var found_c1 = false
    var found_c2 = false
    var found_tg = false
    for (id in ids_found) {
        if (id == comp1) { found_c1 = true; }
        if (id == comp2) { found_c2 = true; }
        if (id == tag)   { found_tg = true; }
    }

    CHECK(found_c1, "ecs_entity_each found Pos2 id")
    CHECK(found_c2, "ecs_entity_each found Vel2 id")
    CHECK(found_tg, "ecs_entity_each found the tag id")

    ecs_fini(world)
    end_case()
}

[export]
def run_example_tests() {
    begin_suite("Complete Flecs Examples")
    test_example_hello_world()
    test_example_position_velocity()
    test_example_prefab_inheritance()
    test_example_hierarchy()
    test_example_relationships()
    test_example_multi_archetype_query()
    test_example_bulk_entities()
    test_example_simulation_loop()
    test_example_expression_query()
    test_example_raw_layer1()
    test_example_optional_component()
    test_example_deferred_system()
    test_example_entity_inspection()
    end_suite()
}
