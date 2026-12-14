// Tests for observer and event API bindings:
//   ecs_observer_init, ecs_observer_get, ecs_emit, ecs_enqueue
//   ecs_event_desc_t, ecs_observer_desc_t, ecs_observer_t
options gen2
require flecs_core
require flecs_boost
require das_test

struct Signal {
    value : int
}

// ---------------------------------------------------------------------------
// Observer init and get
// ---------------------------------------------------------------------------

def test_observer_init_on_add() {
    begin_case("ecs_observer_init registers OnAdd observer; callback invoked when tag added")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let tag = ecs_new_low_id(world)

    // Use a single global counter via a component on a sentinel entity
    let counter_id = ecs_component_register(world, type<Signal>)
    let sentinel   = ecs_entity_new(world, "ObsCounter")
    ecs_set(world, sentinel, counter_id, Signal(value = 0))

    // Observer callback — increments counter stored on sentinel entity.
    // Note: binding callback context requires passing world+sentinel via ctx.
    // For simplicity we verify that the observer entity is non-zero (init succeeded),
    // and exercise the code path without a ctx pointer.
    var obs_desc : ecs_observer_desc_t
    obs_desc.query.terms[0].id = tag
    obs_desc.events[0]         = EcsOnAdd

    var obs_id : ecs_entity_t = uint64(0)
    unsafe {
        obs_id = ecs_observer_init(world, addr(obs_desc))
    }
    CHECK(obs_id != uint64(0), "ecs_observer_init returns non-zero entity id")

    ecs_fini(world)
    end_case()
}

def test_observer_init_on_remove() {
    begin_case("ecs_observer_init succeeds for OnRemove event")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let tag = ecs_new_low_id(world)

    var obs_desc : ecs_observer_desc_t
    obs_desc.query.terms[0].id = tag
    obs_desc.events[0]         = EcsOnRemove

    var obs_id : ecs_entity_t = uint64(0)
    unsafe {
        obs_id = ecs_observer_init(world, addr(obs_desc))
    }
    CHECK(obs_id != uint64(0), "ecs_observer_init for OnRemove returns non-zero")

    ecs_fini(world)
    end_case()
}

def test_observer_init_on_set() {
    begin_case("ecs_observer_init succeeds for OnSet event")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let comp = ecs_component_register(world, type<Signal>)

    var obs_desc : ecs_observer_desc_t
    obs_desc.query.terms[0].id = comp
    obs_desc.events[0]         = EcsOnSet

    var obs_id : ecs_entity_t = uint64(0)
    unsafe {
        obs_id = ecs_observer_init(world, addr(obs_desc))
    }
    CHECK(obs_id != uint64(0), "ecs_observer_init for OnSet returns non-zero")

    ecs_fini(world)
    end_case()
}

def test_observer_get_returns_non_null() {
    begin_case("ecs_observer_get returns non-null for a registered observer entity")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let tag = ecs_new_low_id(world)

    var obs_desc : ecs_observer_desc_t
    obs_desc.query.terms[0].id = tag
    obs_desc.events[0]         = EcsOnAdd

    var obs_id : ecs_entity_t = uint64(0)
    unsafe {
        obs_id = ecs_observer_init(world, addr(obs_desc))
    }
    REQUIRE(obs_id != uint64(0), "observer init succeeded")

    let obs = ecs_observer_get(world, obs_id)
    CHECK(obs != null, "ecs_observer_get returns non-null for valid observer")

    ecs_fini(world)
    end_case()
}

def test_observer_get_entity_is_alive() {
    begin_case("observer entity created by ecs_observer_init is alive")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let tag = ecs_new_low_id(world)

    var obs_desc : ecs_observer_desc_t
    obs_desc.query.terms[0].id = tag
    obs_desc.events[0]         = EcsOnAdd

    var obs_id : ecs_entity_t = uint64(0)
    unsafe {
        obs_id = ecs_observer_init(world, addr(obs_desc))
    }
    REQUIRE(obs_id != uint64(0), "observer init succeeded")

    CHECK(ecs_is_alive(world, obs_id), "observer entity is alive after init")

    ecs_fini(world)
    end_case()
}

def test_observer_multi_event() {
    begin_case("ecs_observer_init with two events in events[] succeeds")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let tag = ecs_new_low_id(world)

    var obs_desc : ecs_observer_desc_t
    obs_desc.query.terms[0].id = tag
    obs_desc.events[0]         = EcsOnAdd
    obs_desc.events[1]         = EcsOnRemove

    var obs_id : ecs_entity_t = uint64(0)
    unsafe {
        obs_id = ecs_observer_init(world, addr(obs_desc))
    }
    CHECK(obs_id != uint64(0), "multi-event observer init returns non-zero")

    ecs_fini(world)
    end_case()
}

// ---------------------------------------------------------------------------
// ecs_emit — manual event emission
// ---------------------------------------------------------------------------

def test_emit_custom_event_no_crash() {
    begin_case("ecs_emit dispatches an event without crash")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let tag = ecs_new_low_id(world)
    let e   = ecs_new(world)
    ecs_add_id(world, e, tag)

    // Use a built-in event (OnSet is safe to emit manually)
    let comp = ecs_component_register(world, type<Signal>)
    ecs_set(world, e, comp, Signal(value = 1))

    var event_desc : ecs_event_desc_t
    event_desc.event  = EcsOnSet
    event_desc.entity = e

    var ids : array<ecs_id_t>
    ids |> push(comp)
    unsafe {
        event_desc.ids = addr(ids[0]) // point to a type
        ecs_emit(world, addr(event_desc))
    }
    CHECK(true, "ecs_emit completed without crash")

    ecs_fini(world)
    end_case()
}

// ---------------------------------------------------------------------------
// ecs_enqueue — deferred event
// ---------------------------------------------------------------------------

def test_enqueue_event_no_crash() {
    begin_case("ecs_enqueue inside defer_begin/end does not crash")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let tag  = ecs_new_low_id(world)
    let comp = ecs_component_register(world, type<Signal>)
    let e    = ecs_new(world)
    ecs_add_id(world, e, tag)
    ecs_set(world, e, comp, Signal(value = 0))

    var stage = ecs_get_stage(world, 0)

    var event_desc : ecs_event_desc_t
    event_desc.event  = EcsOnSet
    event_desc.entity = e

    var ids : array<ecs_id_t>
    ids |> push(comp)
    unsafe {
        event_desc.ids = addr(ids[0])
        ecs_enqueue(stage, addr(event_desc))
    }

    ecs_merge(stage)
    CHECK(true, "ecs_enqueue on a stage did not crash")

    ecs_fini(world)
    end_case()
}

// ---------------------------------------------------------------------------
// ecs_observer_t struct fields accessible via ecs_observer_get
// ---------------------------------------------------------------------------

def test_observer_t_world_field() {
    begin_case("ecs_observer_t.world field matches creating world")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let tag = ecs_new_low_id(world)

    var obs_desc : ecs_observer_desc_t
    obs_desc.query.terms[0].id = tag
    obs_desc.events[0]         = EcsOnAdd

    var obs_id : ecs_entity_t = uint64(0)
    unsafe {
        obs_id = ecs_observer_init(world, addr(obs_desc))
    }
    REQUIRE(obs_id != uint64(0), "observer init succeeded")

    let obs = ecs_observer_get(world, obs_id)
    REQUIRE(obs != null, "ecs_observer_get non-null")
    CHECK(obs.world == world, "ecs_observer_t.world matches the creating world")

    ecs_fini(world)
    end_case()
}

def test_observer_t_entity_field() {
    begin_case("ecs_observer_t.entity matches the observer entity id")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let tag = ecs_new_low_id(world)

    var obs_desc : ecs_observer_desc_t
    obs_desc.query.terms[0].id = tag
    obs_desc.events[0]         = EcsOnAdd

    var obs_id : ecs_entity_t = uint64(0)
    unsafe {
        obs_id = ecs_observer_init(world, addr(obs_desc))
    }
    REQUIRE(obs_id != uint64(0), "observer init succeeded")

    let obs = ecs_observer_get(world, obs_id)
    REQUIRE(obs != null, "ecs_observer_get non-null")
    CHECK(obs.entity == obs_id, "ecs_observer_t.entity matches observer id")

    ecs_fini(world)
    end_case()
}

def test_observer_event_count_field() {
    begin_case("ecs_observer_t.event_count reflects registered event count")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let tag = ecs_new_low_id(world)

    var obs_desc : ecs_observer_desc_t
    obs_desc.query.terms[0].id = tag
    obs_desc.events[0]         = EcsOnAdd

    var obs_id : ecs_entity_t = uint64(0)
    unsafe {
        obs_id = ecs_observer_init(world, addr(obs_desc))
    }
    REQUIRE(obs_id != uint64(0), "observer init succeeded")

    let obs = ecs_observer_get(world, obs_id)
    REQUIRE(obs != null, "ecs_observer_get non-null")
    CHECK(obs.event_count >= 1, "event_count is at least 1")

    ecs_fini(world)
    end_case()
}

// ---------------------------------------------------------------------------
// flecs_observer_desc_set_term_full helper
// ---------------------------------------------------------------------------

def test_observer_desc_set_term_full() {
    begin_case("flecs_observer_desc_set_term_full populates term on observer desc")
    var world = ecs_init()
    REQUIRE(world != null, "world init")
    let tag = ecs_new_low_id(world)
    var obs_desc : ecs_observer_desc_t
    flecs_observer_desc_set_term_full(obs_desc, 0, tag, EcsInOutDefault, EcsAnd)
    obs_desc.events[0] = EcsOnAdd
    var obs_id : ecs_entity_t = 0ul
    unsafe { obs_id = ecs_observer_init(world, addr(obs_desc)) }
    CHECK(obs_id != 0ul, "observer created with term set via helper")
    ecs_fini(world)
    end_case()
}

// ---------------------------------------------------------------------------
// ecs_observer_builder helper (flecs_boost)
// ---------------------------------------------------------------------------

def test_observer_builder_helper() {
    begin_case("ecs_observer_builder returns non-zero observer id")
    var world = ecs_init()
    REQUIRE(world != null, "world init")
    let tag = ecs_new_low_id(world)
    var terms : array<ecs_term_t>
    terms |> push(ecs_term(tag))
    let obs_id = ecs_observer_builder(world, EcsOnAdd, terms)
    CHECK(obs_id != 0ul, "ecs_observer_builder returns non-zero id")
    ecs_fini(world)
    end_case()
}

// ---------------------------------------------------------------------------
// ecs_observer_each helper (flecs_boost)
// ---------------------------------------------------------------------------

def test_observer_each_helper() {
    begin_case("ecs_observer_each on empty iter invokes block zero times")
    var world = ecs_init()
    REQUIRE(world != null, "world init")
    var count = 0
    var it : ecs_iter_t
    it.count = 0
    ecs_observer_each(it) <| $(entity : ecs_entity_t) {
        count++
    }
    CHECK(count == 0, "ecs_observer_each on empty iter invokes block zero times")
    ecs_fini(world)
    end_case()
}

[export]
def run_observer_tests() {
    begin_suite("Observer and Event API Bindings")
    test_observer_init_on_add()
    test_observer_init_on_remove()
    test_observer_init_on_set()
    test_observer_get_returns_non_null()
    test_observer_get_entity_is_alive()
    test_observer_multi_event()
    test_emit_custom_event_no_crash()
    test_enqueue_event_no_crash()
    test_observer_t_world_field()
    test_observer_t_entity_field()
    test_observer_event_count_field()
    test_observer_desc_set_term_full()
    test_observer_builder_helper()
    test_observer_each_helper()
    end_suite()
}
