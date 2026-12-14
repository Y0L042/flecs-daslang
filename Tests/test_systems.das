options gen2

require flecs_boost
require dn_application

/// @file test_systems.das
/// @brief flecs-daslang system-binding tests, run headless via:
///   duinrt /path/to/Tests/test_systems.das --headless
///
/// All checks run in game_ready; the app is told to quit afterwards so the
/// headless run terminates on its own.

// Components use float so they match flecs' ecs_ftime_t (it.delta_time is float).
struct Position {
    x : float
    y : float
}

struct Velocity {
    x : float
    y : float
}

// Module-level observations for the Func-path callbacks (a @@fn cannot capture).
var g_seen_count : int
var g_last_dt : float
var g_last_param : int

var g_pass : int
var g_fail : int

def check(cond : bool; msg : string) : void {
    if (cond) {
        g_pass++
        print("  [PASS] {msg}\n")
    } else {
        g_fail++
        print("  [FAIL] {msg}\n")
    }
}

// No-capture system callback (Func path). Integrates Position by Velocity *
// delta_time and records observations.
def move_system(var it : ecs_iter_t?) : void {
    g_last_dt = it.delta_time
    unsafe {
        var p = reinterpret<Position?>(flecs_field_w_size(it, typeinfo sizeof(type<Position>), int8(0)))
        var v = reinterpret<Velocity?>(flecs_field_w_size(it, typeinfo sizeof(type<Velocity>), int8(1)))
        for (i in range(it.count)) {
            p[i].x += v[i].x * it.delta_time
            p[i].y += v[i].y * it.delta_time
            g_seen_count++
        }
        if (it.param != null) {
            g_last_param = (reinterpret<int?>(it.param))[0]
        }
    }
}

def make_world_with_movers(var world : ecs_world_t?&) {
    world = ecs_init()
    let pos_id = ecs_component_register(world, type<Position>)
    let vel_id = ecs_component_register(world, type<Velocity>)

    let e1 = ecs_entity_new(world, "e1")
    ecs_set(world, e1, Position(x = 0.0f, y = 0.0f))
    ecs_set(world, e1, Velocity(x = 1.0f, y = 2.0f))

    let e2 = ecs_entity_new(world, "e2")
    ecs_set(world, e2, Position(x = 0.0f, y = 0.0f))
    ecs_set(world, e2, Velocity(x = 3.0f, y = 4.0f))

    // e3 has Position only and must NOT match a (Position, Velocity) system.
    let e3 = ecs_entity_new(world, "e3")
    ecs_set(world, e3, Position(x = 0.0f, y = 0.0f))
}

// Build terms directly (the ecs_term(world, type, int) helper overloads are
// ambiguous: inout-default vs oper-default collide on the same signature).
def system_terms(world : ecs_world_t?) : array<ecs_term_t> {
    let pos_id = ecs_component_register(world, type<Position>)
    let vel_id = ecs_component_register(world, type<Velocity>)
    return <- [
        ecs_term_t(id = pos_id, inout = int16(EcsInOut)),
        ecs_term_t(id = vel_id, inout = int16(EcsIn))
    ]
}

// 1. Non-zero system id; callback fires per matched entity on ecs_progress;
//    delta_time propagates.
def test_progress() {
    var world : ecs_world_t?
    make_world_with_movers(world)
    g_seen_count = 0
    g_last_dt = 0.0f

    let sys = ecs_system_builder(world, "Move", EcsOnUpdate, system_terms(world), @@move_system)
    check(sys != 0ul, "ecs_system_builder returns non-zero system id")

    ecs_progress(world, 0.5f)
    check(g_seen_count == 2, "system ran once per matched entity on ecs_progress (expected 2)")
    check(g_last_dt == 0.5f, "delta_time propagated to the callback (expected 0.5)")

    ecs_fini(world)
}

// 2. Phase-0 system is not run by the pipeline; ecs_run invokes it manually and
//    the param pointer passes through.
def test_manual_run_and_param() {
    var world : ecs_world_t?
    make_world_with_movers(world)
    g_seen_count = 0
    g_last_param = 0

    let sys = ecs_system_builder(world, "ManualMove", 0ul, system_terms(world), @@move_system)
    check(sys != 0ul, "manual (phase 0) system created")

    ecs_progress(world, 0.016f)
    check(g_seen_count == 0, "phase-0 system not run by ecs_progress")

    var payload = 77
    unsafe {
        ecs_run(world, sys, 0.0f, reinterpret<void?>(addr(payload)))
    }
    check(g_seen_count == 2, "ecs_run invoked the system manually (expected 2)")
    check(g_last_param == 77, "param pointer passed through to the callback")

    ecs_fini(world)
}

// 3. Capturing-lambda path: the lambda captures a local accumulator and must
//    survive across multiple ecs_progress calls (GcRootLambda pinning).
def test_capturing_lambda() {
    var world : ecs_world_t?
    make_world_with_movers(world)

    var hits = 0
    let sys = ecs_system_builder(world, "LambdaMove", EcsOnUpdate, system_terms(world),
        unsafe (
            @ capture(&hits) (var it : ecs_iter_t?) {
                hits += it.count
            })
        )
    check(sys != 0ul, "capturing-lambda system created")

    ecs_progress(world, 0.016f)
    ecs_progress(world, 0.016f)
    check(hits == 4, "capturing lambda survived multiple frames (expected 2+2=4, got {hits})")

    ecs_fini(world)
}

[export]
def game_ready() : void {
    g_pass = 0
    g_fail = 0
    print("=== flecs system bindings: tests ===\n")
    test_progress()
    test_manual_run_and_param()
    test_capturing_lambda()
    print("=== done: {g_pass} passed, {g_fail} failed ===\n")

    // Terminate the headless run.
    dn_set_game_should_quit()
}

[export]
def game_update(delta : double) : void {
}

[export]
def game_physics_update(delta : double) : void {
}

[export]
def game_draw() : void {
}

[export]
def game_draw_ui() : void {
}
