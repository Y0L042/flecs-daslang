// Tests for flecs.das — typedef aliases and enum constants.
options gen2
require flecs_core
require das_test

// ---------------------------------------------------------------------------
// typedef numeric sizes (verify they are not zero and have expected width)
// ---------------------------------------------------------------------------

def test_typedef_sizes() {
    begin_case("ecs_id_t / ecs_entity_t are 8-byte unsigned types")
    var id : ecs_id_t = uint64(0xFFFFFFFFFFFFFFFFul)
    var entity : ecs_entity_t = uint64(0xFFFFFFFFFFFFFFFFul)
    CHECK(id == uint64(0xFFFFFFFFFFFFFFFFul), "ecs_id_t holds 64-bit max")
    CHECK(entity == uint64(0xFFFFFFFFFFFFFFFFul), "ecs_entity_t holds 64-bit max")
    end_case()
}

def test_flags8_range() {
    begin_case("ecs_flags8_t holds 8-bit max value")
    var f : ecs_flags8_t = uint8(255u)
    CHECK(f == uint8(255u), "ecs_flags8_t holds 0xFF")
    end_case()
}

def test_flags16_range() {
    begin_case("ecs_flags16_t holds 16-bit max value")
    var f : ecs_flags16_t = uint16(65535u)
    CHECK(f == uint16(65535u), "ecs_flags16_t holds 0xFFFF")
    end_case()
}

def test_flags32_range() {
    begin_case("ecs_flags32_t holds 32-bit max value")
    var f : ecs_flags32_t = uint(0xFFFFFFFFu)
    CHECK(f == uint(0xFFFFFFFFu), "ecs_flags32_t holds 0xFFFFFFFF")
    end_case()
}

def test_flags64_range() {
    begin_case("ecs_flags64_t holds 64-bit max value")
    var f : ecs_flags64_t = uint64(0xFFFFFFFFFFFFFFFFul)
    CHECK(f == uint64(0xFFFFFFFFFFFFFFFFul), "ecs_flags64_t holds full 64-bit")
    end_case()
}

// ---------------------------------------------------------------------------
// ecs_inout_kind_t constants — values must match Flecs C enum
// ---------------------------------------------------------------------------

def test_inout_constants() {
    begin_case("ecs_inout_kind_t constants have correct ordinal values")
    CHECK(EcsInOutDefault == 0, "EcsInOutDefault == 0")
    CHECK(EcsInOutNone == 1,    "EcsInOutNone == 1")
    CHECK(EcsInOutFilter == 2,  "EcsInOutFilter == 2")
    CHECK(EcsInOut == 3,        "EcsInOut == 3")
    CHECK(EcsIn == 4,           "EcsIn == 4")
    CHECK(EcsOut == 5,          "EcsOut == 5")
    end_case()
}

def test_inout_distinct() {
    begin_case("ecs_inout_kind_t constants are all distinct")
    let vals = fixed_array(EcsInOutDefault, EcsInOutNone, EcsInOutFilter, EcsInOut, EcsIn, EcsOut)
    for (i in range(length(vals))) {
        for (j in range(length(vals))) {
            if (i != j) {
                CHECK(vals[i] != vals[j], "inout constants are pairwise distinct")
            }
        }
    }
    end_case()
}

// ---------------------------------------------------------------------------
// ecs_oper_kind_t constants
// ---------------------------------------------------------------------------

def test_oper_constants() {
    begin_case("ecs_oper_kind_t constants have correct ordinal values")
    CHECK(EcsAnd == 0,     "EcsAnd == 0")
    CHECK(EcsOr == 1,      "EcsOr == 1")
    CHECK(EcsNot == 2,     "EcsNot == 2")
    CHECK(EcsOptional == 3, "EcsOptional == 3")
    CHECK(EcsAndFrom == 4, "EcsAndFrom == 4")
    CHECK(EcsOrFrom == 5,  "EcsOrFrom == 5")
    CHECK(EcsNotFrom == 6, "EcsNotFrom == 6")
    end_case()
}

def test_oper_distinct() {
    begin_case("ecs_oper_kind_t constants are all distinct")
    let vals = fixed_array(EcsAnd, EcsOr, EcsNot, EcsOptional, EcsAndFrom, EcsOrFrom, EcsNotFrom)
    for (i in range(length(vals))) {
        for (j in range(length(vals))) {
            if (i != j) {
                CHECK(vals[i] != vals[j], "oper constants are pairwise distinct")
            }
        }
    }
    end_case()
}

// ---------------------------------------------------------------------------
// ecs_query_cache_kind_t constants
// ---------------------------------------------------------------------------

def test_cache_kind_constants() {
    begin_case("ecs_query_cache_kind_t constants have correct ordinal values")
    CHECK(EcsQueryCacheDefault == 0, "EcsQueryCacheDefault == 0")
    CHECK(EcsQueryCacheAuto == 1,    "EcsQueryCacheAuto == 1")
    CHECK(EcsQueryCacheAll == 2,     "EcsQueryCacheAll == 2")
    CHECK(EcsQueryCacheNone == 3,    "EcsQueryCacheNone == 3")
    end_case()
}

def test_cache_kind_distinct() {
    begin_case("ecs_query_cache_kind_t constants are all distinct")
    let vals = fixed_array(EcsQueryCacheDefault, EcsQueryCacheAuto, EcsQueryCacheAll, EcsQueryCacheNone)
    for (i in range(length(vals))) {
        for (j in range(length(vals))) {
            if (i != j) {
                CHECK(vals[i] != vals[j], "cache_kind constants are pairwise distinct")
            }
        }
    }
    end_case()
}

// ---------------------------------------------------------------------------
// World-level constant accessors (generated constants)
// ---------------------------------------------------------------------------

def test_builtin_entity_constants() {
    begin_case("built-in entity constants are non-zero")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    CHECK(EcsWildcard != uint64(0), "EcsWildcard is non-zero")
    CHECK(EcsAny != uint64(0),      "EcsAny is non-zero")
    CHECK(EcsThis != uint64(0),     "EcsThis is non-zero")
    CHECK(EcsChildOf != uint64(0),  "EcsChildOf is non-zero")
    CHECK(EcsIsA != uint64(0),      "EcsIsA is non-zero")
    CHECK(EcsModule != uint64(0),   "EcsModule is non-zero")
    CHECK(EcsPrefab != uint64(0),   "EcsPrefab is non-zero")
    CHECK(EcsDisabled != uint64(0), "EcsDisabled is non-zero")

    ecs_fini(world)
    end_case()
}

def test_builtin_event_constants() {
    begin_case("built-in lifecycle event constants are non-zero")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    CHECK(EcsOnAdd != uint64(0),    "EcsOnAdd is non-zero")
    CHECK(EcsOnRemove != uint64(0), "EcsOnRemove is non-zero")
    CHECK(EcsOnSet != uint64(0),    "EcsOnSet is non-zero")

    ecs_fini(world)
    end_case()
}

def test_builtin_phase_constants() {
    begin_case("built-in pipeline phase constants are non-zero")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    CHECK(EcsPreFrame != uint64(0),   "EcsPreFrame is non-zero")
    CHECK(EcsOnLoad != uint64(0),     "EcsOnLoad is non-zero")
    CHECK(EcsPostLoad != uint64(0),   "EcsPostLoad is non-zero")
    CHECK(EcsPreUpdate != uint64(0),  "EcsPreUpdate is non-zero")
    CHECK(EcsOnUpdate != uint64(0),   "EcsOnUpdate is non-zero")
    CHECK(EcsPostUpdate != uint64(0), "EcsPostUpdate is non-zero")
    CHECK(EcsPreStore != uint64(0),   "EcsPreStore is non-zero")
    CHECK(EcsOnStore != uint64(0),    "EcsOnStore is non-zero")
    CHECK(EcsPostFrame != uint64(0),  "EcsPostFrame is non-zero")

    ecs_fini(world)
    end_case()
}

def test_builtin_relationship_constants() {
    begin_case("built-in relationship trait constants are non-zero")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    CHECK(EcsTransitive != uint64(0),  "EcsTransitive is non-zero")
    CHECK(EcsReflexive != uint64(0),   "EcsReflexive is non-zero")
    CHECK(EcsFinal != uint64(0),       "EcsFinal is non-zero")
    CHECK(EcsSymmetric != uint64(0),   "EcsSymmetric is non-zero")
    CHECK(EcsExclusive != uint64(0),   "EcsExclusive is non-zero")
    CHECK(EcsAcyclic != uint64(0),     "EcsAcyclic is non-zero")
    CHECK(EcsTraversable != uint64(0), "EcsTraversable is non-zero")

    ecs_fini(world)
    end_case()
}

def test_ecs_pair_flag() {
    begin_case("ECS_PAIR flag constant is non-zero")
    let pair_flag = ECS_PAIR
    CHECK(pair_flag != uint64(0), "ECS_PAIR flag is non-zero")
    end_case()
}

[export]
def run_constant_tests() {
    begin_suite("flecs.das — Typedef Aliases and Constants")
    test_typedef_sizes()
    test_flags8_range()
    test_flags16_range()
    test_flags32_range()
    test_flags64_range()
    test_inout_constants()
    test_inout_distinct()
    test_oper_constants()
    test_oper_distinct()
    test_cache_kind_constants()
    test_cache_kind_distinct()
    test_builtin_entity_constants()
    test_builtin_event_constants()
    test_builtin_phase_constants()
    test_builtin_relationship_constants()
    test_ecs_pair_flag()
    end_suite()
}
