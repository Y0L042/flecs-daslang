// Tests for ecs_id_* API bindings, ecs_make_pair, pair flags, and
// id utility functions (ecs_id_is_tag, ecs_id_in_use, ecs_get_typeid,
// ecs_id_match, ecs_id_is_wildcard, ecs_id_get_flags, ecs_id_flag_str).
options gen2
require flecs_core
require das_test

struct Marker {
    x : int
}

// ---------------------------------------------------------------------------
// ecs_make_pair / ECS_PAIR flag
// ---------------------------------------------------------------------------

def test_make_pair_embeds_pair_flag() {
    begin_case("ecs_make_pair result has ECS_PAIR flag set")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let rel  = ecs_new_low_id(world)
    let tgt  = ecs_new(world)
    let pair = ecs_make_pair(rel, tgt)

    let flag = ECS_PAIR
    CHECK((pair & flag) == flag, "ECS_PAIR flag present in ecs_make_pair result")

    ecs_fini(world)
    end_case()
}

def test_make_pair_different_targets() {
    begin_case("ecs_make_pair produces distinct ids for different targets")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let rel  = ecs_new_low_id(world)
    let tgt1 = ecs_new(world)
    let tgt2 = ecs_new(world)

    let p1 = ecs_make_pair(rel, tgt1)
    let p2 = ecs_make_pair(rel, tgt2)
    CHECK(p1 != p2, "different targets produce distinct pair ids")

    ecs_fini(world)
    end_case()
}

def test_make_pair_different_relations() {
    begin_case("ecs_make_pair produces distinct ids for different relations")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let rel1 = ecs_new_low_id(world)
    let rel2 = ecs_new_low_id(world)
    let tgt  = ecs_new(world)

    let p1 = ecs_make_pair(rel1, tgt)
    let p2 = ecs_make_pair(rel2, tgt)
    CHECK(p1 != p2, "different relations produce distinct pair ids")

    ecs_fini(world)
    end_case()
}

// ---------------------------------------------------------------------------
// ecs_id_is_pair
// ---------------------------------------------------------------------------

def test_id_is_pair_true_for_pair() {
    begin_case("ecs_id_is_pair returns true for an ecs_make_pair result")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let rel  = ecs_new_low_id(world)
    let tgt  = ecs_new(world)
    let pair = ecs_make_pair(rel, tgt)

    CHECK(ecs_id_is_pair(pair), "ecs_id_is_pair true for pair id")

    ecs_fini(world)
    end_case()
}

def test_id_is_pair_false_for_entity() {
    begin_case("ecs_id_is_pair returns false for a plain entity id")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let e = ecs_new(world)
    CHECK(!ecs_id_is_pair(e), "ecs_id_is_pair false for plain entity id")

    ecs_fini(world)
    end_case()
}

// ---------------------------------------------------------------------------
// ecs_id_is_wildcard
// ---------------------------------------------------------------------------

def test_id_is_wildcard_pair_with_wildcard() {
    begin_case("ecs_id_is_wildcard returns true for pair containing EcsWildcard")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let rel       = ecs_new_low_id(world)
    let wild_pair = ecs_make_pair(rel, EcsWildcard)

    CHECK(ecs_id_is_wildcard(wild_pair), "pair with EcsWildcard target is a wildcard id")

    ecs_fini(world)
    end_case()
}

def test_id_is_wildcard_plain_entity() {
    begin_case("ecs_id_is_wildcard returns false for a concrete entity id")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let e = ecs_new(world)
    CHECK(!ecs_id_is_wildcard(e), "plain entity is not a wildcard id")

    ecs_fini(world)
    end_case()
}

// ---------------------------------------------------------------------------
// ecs_id_is_valid
// ---------------------------------------------------------------------------

def test_id_is_valid_live_entity() {
    begin_case("ecs_id_is_valid returns true for a live entity id")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let e = ecs_new(world)
    CHECK(ecs_id_is_valid(world, e), "live entity id is valid")

    ecs_fini(world)
    end_case()
}

def test_id_is_valid_pair() {
    begin_case("ecs_id_is_valid returns true for a pair id with live entities")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let rel  = ecs_new_low_id(world)
    let tgt  = ecs_new(world)
    let pair = ecs_make_pair(rel, tgt)

    CHECK(ecs_id_is_valid(world, pair), "pair with live entities is valid")

    ecs_fini(world)
    end_case()
}

// ---------------------------------------------------------------------------
// ecs_id_is_tag
// ---------------------------------------------------------------------------

def test_id_is_tag_for_zero_size() {
    begin_case("ecs_id_is_tag returns true for a zero-size (tag) component")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let e_desc = ecs_entity_desc_t(name = "TagComp", use_low_id = true)
    var tag_e : ecs_entity_t
    unsafe {
        tag_e = ecs_entity_init(world, addr(e_desc))
    }

    var c_desc : ecs_component_desc_t
    c_desc.entity = tag_e
    // size = 0 marks it as a tag
    c_desc.vtype.size      = 0
    c_desc.vtype.alignment = 0
    var tag_id : ecs_entity_t
    unsafe {
        tag_id = ecs_component_init(world, addr(c_desc))
    }

    CHECK(ecs_id_is_tag(world, tag_id), "zero-size component is a tag")

    ecs_fini(world)
    end_case()
}

def test_id_is_tag_false_for_data_component() {
    begin_case("ecs_id_is_tag returns false for a component with data")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let comp = ecs_component_register(world, type<Marker>)
    CHECK(!ecs_id_is_tag(world, comp), "data component is not a tag")

    ecs_fini(world)
    end_case()
}

// ---------------------------------------------------------------------------
// ecs_id_in_use
// ---------------------------------------------------------------------------

def test_id_in_use_after_add() {
    begin_case("ecs_id_in_use returns true after an entity uses the id")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let tag = ecs_new_low_id(world)
    let e   = ecs_new(world)
    ecs_add_id(world, e, tag)

    CHECK(ecs_id_in_use(world, tag), "id is in use after being added to an entity")

    ecs_fini(world)
    end_case()
}

def test_id_in_use_false_when_unused() {
    begin_case("ecs_id_in_use returns false for an id not added to any entity")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let tag = ecs_new_low_id(world)
    CHECK(!ecs_id_in_use(world, tag), "fresh id is not in use")

    ecs_fini(world)
    end_case()
}

// ---------------------------------------------------------------------------
// ecs_get_typeid
// ---------------------------------------------------------------------------

def test_get_typeid_data_component() {
    begin_case("ecs_get_typeid returns non-zero for a data component id")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let comp = ecs_component_register(world, type<Marker>)
    let tid  = ecs_get_typeid(world, comp)
    CHECK(tid != uint64(0), "ecs_get_typeid returns non-zero for data component")
    CHECK(tid == comp, "ecs_get_typeid returns the component id itself for a plain component")

    ecs_fini(world)
    end_case()
}

// ---------------------------------------------------------------------------
// ecs_id_match
// ---------------------------------------------------------------------------

def test_id_match_exact() {
    begin_case("ecs_id_match returns true when ids are identical")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let comp = ecs_component_register(world, type<Marker>)
    CHECK(ecs_id_match(comp, comp), "exact id matches itself")

    ecs_fini(world)
    end_case()
}

def test_id_match_wildcard_pattern() {
    begin_case("ecs_id_match returns true when pattern has wildcard")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let rel      = ecs_new_low_id(world)
    let tgt      = ecs_new(world)
    let pair     = ecs_make_pair(rel, tgt)
    let wild_pat = ecs_make_pair(rel, EcsWildcard)

    CHECK(ecs_id_match(pair, wild_pat), "pair matches wildcard pattern")

    ecs_fini(world)
    end_case()
}

def test_id_match_no_match() {
    begin_case("ecs_id_match returns false for two different concrete ids")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let comp1 = ecs_component_register(world, type<Marker>)
    let comp2 = ecs_new_low_id(world)
    CHECK(!ecs_id_match(comp1, comp2), "distinct ids do not match each other")

    ecs_fini(world)
    end_case()
}

// ---------------------------------------------------------------------------
// ecs_id_str / ecs_id_flag_str / ecs_id_get_flags
// ---------------------------------------------------------------------------

def test_id_str() {
    begin_case("ecs_id_str returns non-empty string for a named entity id")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let e = ecs_entity_new(world, "IdStrNamed")
    let s = ecs_id_str(world, e)
    CHECK(s != "", "ecs_id_str returns non-empty string for named entity")

    ecs_fini(world)
    end_case()
}

def test_id_str_for_pair() {
    begin_case("ecs_id_str returns non-empty string for a pair id")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let rel  = ecs_entity_new(world, "IdStrRel")
    let tgt  = ecs_entity_new(world, "IdStrTgt")
    let pair = ecs_make_pair(rel, tgt)
    let s    = ecs_id_str(world, pair)
    CHECK(s != "", "ecs_id_str returns non-empty string for pair")

    ecs_fini(world)
    end_case()
}

def test_id_get_flags_no_flags() {
    begin_case("ecs_id_get_flags returns 0 for a plain entity id with no flags")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let e     = ecs_new(world)
    let flags = ecs_id_get_flags(world, e)
    CHECK(flags == uint32(0), "plain entity has no id flags")

    ecs_fini(world)
    end_case()
}

// ---------------------------------------------------------------------------
// ECS_AUTO_OVERRIDE flag
// ---------------------------------------------------------------------------

def test_auto_override_flag_non_zero() {
    begin_case("ECS_AUTO_OVERRIDE constant is non-zero")
    let flag = ECS_AUTO_OVERRIDE
    CHECK(flag != uint64(0), "ECS_AUTO_OVERRIDE is non-zero")
    end_case()
}

// ---------------------------------------------------------------------------
// flecs_pair_first / flecs_pair_second on wildcard pairs
// ---------------------------------------------------------------------------

def test_pair_first_with_wildcard_target() {
    begin_case("flecs_pair_first extracts relation from wildcard pair")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let rel       = ecs_new_low_id(world)
    let wild_pair = ecs_make_pair(rel, EcsWildcard)

    let first = flecs_pair_first(world, wild_pair)
    CHECK(first == rel, "flecs_pair_first extracts relation from wildcard pair")

    ecs_fini(world)
    end_case()
}

[export]
def run_id_api_tests() {
    begin_suite("ID Utility API Bindings")
    test_make_pair_embeds_pair_flag()
    test_make_pair_different_targets()
    test_make_pair_different_relations()
    test_id_is_pair_true_for_pair()
    test_id_is_pair_false_for_entity()
    test_id_is_wildcard_pair_with_wildcard()
    test_id_is_wildcard_plain_entity()
    test_id_is_valid_live_entity()
    test_id_is_valid_pair()
    test_id_is_tag_for_zero_size()
    test_id_is_tag_false_for_data_component()
    test_id_in_use_after_add()
    test_id_in_use_false_when_unused()
    test_get_typeid_data_component()
    test_id_match_exact()
    test_id_match_wildcard_pattern()
    test_id_match_no_match()
    test_id_str()
    test_id_str_for_pair()
    test_id_get_flags_no_flags()
    test_auto_override_flag_non_zero()
    test_pair_first_with_wildcard_target()
    end_suite()
}
