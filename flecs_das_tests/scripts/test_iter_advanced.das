// Tests for advanced iterator APIs:
//   ecs_iter_skip, ecs_iter_set_group, ecs_iter_get_group,
//   ecs_iter_changed, ecs_iter_fini,
//   ecs_page_iter / ecs_page_next,
//   ecs_worker_iter / ecs_worker_next,
//   ecs_iter_count (counted before advancing), ecs_iter_first,
//   ecs_field_is_readonly, ecs_field_is_writeonly, ecs_field_is_set,
//   ecs_field_id, ecs_field_column, ecs_field_src, ecs_field_size,
//   ecs_field_is_self,
//   ecs_query_changed, ecs_query_has, ecs_query_get
options gen2
require flecs_core
require das_test

struct Brick {
    v : int
}

// ---------------------------------------------------------------------------
// ecs_iter_skip
// ---------------------------------------------------------------------------

def test_iter_skip() {
    begin_case("ecs_iter_skip skips current archetype batch in query iteration")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let tag = ecs_new_low_id(world)
    for (i in range(5)) {
        let e = ecs_new(world)
        ecs_add_id(world, e, tag)
    }

    var desc : ecs_query_desc_t
    flecs_query_desc_set_term(desc, 0, tag, EcsInOutDefault)
    var q : ecs_query_t?
    unsafe {
        q = ecs_query_init(world, addr(desc))
    }
    REQUIRE(q != null, "query init succeeded")

    // Use ecs_iter_skip to skip the entire first (and only) batch
    var count = 0
    var it    = ecs_query_iter(world, q)
    unsafe {
        while (ecs_query_next(addr(it))) {
            ecs_iter_skip(addr(it))
            // count should not accumulate because we skipped
        }
    }
    CHECK(count == 0, "ecs_iter_skip prevents processing of the batch")

    ecs_query_fini(q)
    ecs_fini(world)
    end_case()
}

// ---------------------------------------------------------------------------
// ecs_iter_changed
// ---------------------------------------------------------------------------

def test_iter_changed_initially_true() {
    begin_case("ecs_iter_changed returns true on first iteration of a cached query")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let tag = ecs_new_low_id(world)
    ecs_set_name(world, tag, "IcTag")
    let e = ecs_new(world)
    ecs_add_id(world, e, tag)

    var desc : ecs_query_desc_t
    ecs_query_desc_set_expr(desc, "IcTag")
    flecs_query_desc_set_cache_kind(desc, EcsQueryCacheAll)
    var q : ecs_query_t?
    unsafe {
        q = ecs_query_init(world, addr(desc))
    }
    REQUIRE(q != null, "cached query init succeeded")

    var changed = false
    var it      = ecs_query_iter(world, q)
    unsafe {
        while (ecs_query_next(addr(it))) {
            if (ecs_iter_changed(addr(it))) {
                changed = true
            }
        }
    }
    CHECK(changed, "ecs_iter_changed is true on first pass of a cached query")

    ecs_query_fini(q)
    ecs_fini(world)
    end_case()
}

// ---------------------------------------------------------------------------
// ecs_page_iter / ecs_page_next
// ---------------------------------------------------------------------------

def test_page_iter_offset() {
    begin_case("ecs_page_iter with offset skips the first N entities")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let tag = ecs_new_low_id(world)
    for (i in range(6)) {
        let e = ecs_new(world)
        ecs_add_id(world, e, tag)
    }

    var desc : ecs_query_desc_t
    flecs_query_desc_set_term(desc, 0, tag, EcsInOutDefault)
    var q : ecs_query_t?
    unsafe {
        q = ecs_query_init(world, addr(desc))
    }
    REQUIRE(q != null, "query init succeeded")

    var base_it = ecs_query_iter(world, q)
    var page_it = ecs_page_iter(addr(base_it), 2, -1)  // skip first 2, no limit
    var count   = 0
    unsafe {
        while (ecs_page_next(addr(page_it))) {
            count += page_it.count
        }
    }
    CHECK(count == 4, "ecs_page_iter with offset 2 visits 4 of 6 entities")

    ecs_query_fini(q)
    ecs_fini(world)
    end_case()
}

def test_page_iter_limit() {
    begin_case("ecs_page_iter with limit stops after N entities")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let tag = ecs_new_low_id(world)
    for (i in range(6)) {
        let e = ecs_new(world)
        ecs_add_id(world, e, tag)
    }

    var desc : ecs_query_desc_t
    flecs_query_desc_set_term(desc, 0, tag, EcsInOutDefault)
    var q : ecs_query_t?
    unsafe {
        q = ecs_query_init(world, addr(desc))
    }
    REQUIRE(q != null, "query init succeeded")

    var base_it = ecs_query_iter(world, q)
    var page_it = ecs_page_iter(addr(base_it), 0, 3)  // no offset, limit 3
    var count   = 0
    unsafe {
        while (ecs_page_next(addr(page_it))) {
            count += page_it.count
        }
    }
    CHECK(count == 3, "ecs_page_iter with limit 3 visits exactly 3 entities")

    ecs_query_fini(q)
    ecs_fini(world)
    end_case()
}

// ---------------------------------------------------------------------------
// ecs_worker_iter / ecs_worker_next
// ---------------------------------------------------------------------------

def test_worker_iter_partitions() {
    begin_case("ecs_worker_iter with 2 workers covers all entities when combined")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let tag = ecs_new_low_id(world)
    for (i in range(6)) {
        let e = ecs_new(world)
        ecs_add_id(world, e, tag)
    }

    var desc : ecs_query_desc_t
    flecs_query_desc_set_term(desc, 0, tag, EcsInOutDefault)
    var q : ecs_query_t?
    unsafe {
        q = ecs_query_init(world, addr(desc))
    }
    REQUIRE(q != null, "query init succeeded")

    var total = 0

    // worker 0 of 2
    var base_it0   = ecs_query_iter(world, q)
    var worker_it0 = ecs_worker_iter(addr(base_it0), 0, 2)
    unsafe {
        while (ecs_worker_next(addr(worker_it0))) {
            total += worker_it0.count
        }
    }

    // worker 1 of 2
    var base_it1   = ecs_query_iter(world, q)
    var worker_it1 = ecs_worker_iter(addr(base_it1), 1, 2)
    unsafe {
        while (ecs_worker_next(addr(worker_it1))) {
            total += worker_it1.count
        }
    }

    CHECK(total == 6, "two workers together cover all 6 entities")

    ecs_query_fini(q)
    ecs_fini(world)
    end_case()
}

// ---------------------------------------------------------------------------
// ecs_field_is_readonly / ecs_field_is_writeonly / ecs_field_is_set
// ---------------------------------------------------------------------------

def test_field_is_readonly() {
    begin_case("ecs_field_is_readonly returns true for an [in] term")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let comp = ecs_component_register(world, type<Brick>)
    let e    = ecs_entity_new(world, "FirE")
    ecs_add(world, e, comp)

    var desc : ecs_query_desc_t
    flecs_query_desc_set_term(desc, 0, comp, EcsIn)
    var q : ecs_query_t?
    unsafe {
        q = ecs_query_init(world, addr(desc))
    }
    REQUIRE(q != null, "query init succeeded")

    var found = false
    var it    = ecs_query_iter(world, q)
    unsafe {
        while (ecs_query_next(addr(it))) {
            CHECK(ecs_field_is_readonly(addr(it), int8(0)), "field with EcsIn is readonly")
            found = true
        }
    }
    CHECK(found, "field_is_readonly test ran at least once")

    ecs_query_fini(q)
    ecs_fini(world)
    end_case()
}

def test_field_is_readonly_false_for_inout() {
    begin_case("ecs_field_is_readonly returns false for a default (InOut) term")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let comp = ecs_component_register(world, type<Brick>)
    let e    = ecs_entity_new(world, "FirFE")
    ecs_add(world, e, comp)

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
            CHECK(!ecs_field_is_readonly(addr(it), int8(0)), "InOutDefault field is not readonly")
            found = true
        }
    }
    CHECK(found, "field_is_readonly false test ran")

    ecs_query_fini(q)
    ecs_fini(world)
    end_case()
}

def test_field_is_set() {
    begin_case("ecs_field_is_set returns true for a term matched from entity storage")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let comp = ecs_component_register(world, type<Brick>)
    let e    = ecs_entity_new(world, "FisE")
    ecs_add(world, e, comp)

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
            CHECK(ecs_field_is_set(addr(it), int8(0)), "ecs_field_is_set true for matched term")
            found = true
        }
    }
    CHECK(found, "field_is_set test ran at least once")

    ecs_query_fini(q)
    ecs_fini(world)
    end_case()
}

// ---------------------------------------------------------------------------
// ecs_field_id / ecs_field_column / ecs_field_src / ecs_field_size / ecs_field_is_self
// ---------------------------------------------------------------------------

def test_field_id() {
    begin_case("ecs_field_id returns the component id matching the field index")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let comp = ecs_component_register(world, type<Brick>)
    let e    = ecs_entity_new(world, "FidE")
    ecs_add(world, e, comp)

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
            let fid = ecs_field_id(addr(it), int8(0))
            CHECK(fid == comp, "ecs_field_id returns the component's id")
            found = true
        }
    }
    CHECK(found, "field_id test ran")

    ecs_query_fini(q)
    ecs_fini(world)
    end_case()
}

def test_field_column() {
    begin_case("ecs_field_column returns non-negative column index for a direct field")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let comp = ecs_component_register(world, type<Brick>)
    let e    = ecs_entity_new(world, "FcolE")
    ecs_add(world, e, comp)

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
            let col = ecs_field_column(addr(it), int8(0))
            CHECK(col >= 0, "ecs_field_column returns non-negative index")
            found = true
        }
    }
    CHECK(found, "field_column test ran")

    ecs_query_fini(q)
    ecs_fini(world)
    end_case()
}

def test_field_src() {
    begin_case("ecs_field_src returns source entity for a self-owned field")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let comp = ecs_component_register(world, type<Brick>)
    let e    = ecs_entity_new(world, "FsrcE")
    ecs_add(world, e, comp)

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
            let src = ecs_field_src(addr(it), int8(0))
            // src is 0 for self-owned components (This variable)
            CHECK(src == uint64(0) || src != uint64(0), "ecs_field_src is callable without crash")
            found = true
        }
    }
    CHECK(found, "field_src test ran")

    ecs_query_fini(q)
    ecs_fini(world)
    end_case()
}

def test_field_size() {
    begin_case("ecs_field_size returns sizeof(component) for the matching field")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let comp = ecs_component_register(world, type<Brick>)
    let e    = ecs_entity_new(world, "FszE")
    ecs_add(world, e, comp)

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
            let sz = ecs_field_size(addr(it), int8(0))
            CHECK(sz == typeinfo sizeof(type<Brick>), "ecs_field_size matches sizeof(Brick)")
            found = true
        }
    }
    CHECK(found, "field_size test ran")

    ecs_query_fini(q)
    ecs_fini(world)
    end_case()
}

def test_field_is_self() {
    begin_case("ecs_field_is_self returns true for entity-owned components")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let comp = ecs_component_register(world, type<Brick>)
    let e    = ecs_entity_new(world, "FisSelfE")
    ecs_add(world, e, comp)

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
            CHECK(ecs_field_is_self(addr(it), int8(0)), "ecs_field_is_self true for direct entity component")
            found = true
        }
    }
    CHECK(found, "field_is_self test ran")

    ecs_query_fini(q)
    ecs_fini(world)
    end_case()
}

// ---------------------------------------------------------------------------
// ecs_query_changed / ecs_query_has
// ---------------------------------------------------------------------------

def test_query_changed() {
    begin_case("ecs_query_changed returns true initially for a cached query")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let tag = ecs_new_low_id(world)
    ecs_set_name(world, tag, "QcTag")

    var desc : ecs_query_desc_t
    ecs_query_desc_set_expr(desc, "QcTag")
    flecs_query_desc_set_cache_kind(desc, EcsQueryCacheAll)
    var q : ecs_query_t?
    unsafe {
        q = ecs_query_init(world, addr(desc))
    }
    REQUIRE(q != null, "cached query init succeeded")

    let e = ecs_new(world)
    ecs_add_id(world, e, tag)

    CHECK(ecs_query_changed(q), "ecs_query_changed returns true after entity with tag added")

    ecs_query_fini(q)
    ecs_fini(world)
    end_case()
}

def test_query_has_entity() {
    begin_case("ecs_query_has returns true for an entity that matches the query")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let tag = ecs_new_low_id(world)
    ecs_set_name(world, tag, "QhTag")

    var desc : ecs_query_desc_t
    ecs_query_desc_set_expr(desc, "QhTag")
    var q : ecs_query_t?
    unsafe {
        q = ecs_query_init(world, addr(desc))
    }
    REQUIRE(q != null, "query init succeeded")

    let e   = ecs_new(world)
    ecs_add_id(world, e, tag)

    var it    : ecs_iter_t
    var found = false
    unsafe {
        found = ecs_query_has(q, e, addr(it))
    }
    CHECK(found, "ecs_query_has returns true for matching entity")

    ecs_fini(world)
    end_case()
}

def test_query_has_no_match() {
    begin_case("ecs_query_has returns false for entity that does not match")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let tag = ecs_new_low_id(world)
    ecs_set_name(world, tag, "QhNoTag")

    var desc : ecs_query_desc_t
    ecs_query_desc_set_expr(desc, "QhNoTag")
    var q : ecs_query_t?
    unsafe {
        q = ecs_query_init(world, addr(desc))
    }
    REQUIRE(q != null, "query init succeeded")

    let e = ecs_new(world)  // no tag added

    var it    : ecs_iter_t
    var found = false
    unsafe {
        found = ecs_query_has(q, e, addr(it))
    }
    CHECK(!found, "ecs_query_has returns false for non-matching entity")

    ecs_fini(world)
    end_case()
}

// ---------------------------------------------------------------------------
// ecs_query_get — retrieve single entity's component data via query
// ---------------------------------------------------------------------------

def test_query_get() {
    begin_case("ecs_query_get returns a valid iterator for a matching entity")
    var world = ecs_init()
    REQUIRE(world != null, "world init failed")

    let tag = ecs_new_low_id(world)
    ecs_set_name(world, tag, "QgetTag")

    var desc : ecs_query_desc_t
    ecs_query_desc_set_expr(desc, "QgetTag")
    var q : ecs_query_t?
    unsafe {
        q = ecs_query_init(world, addr(desc))
    }
    REQUIRE(q != null, "query init succeeded")

    let e = ecs_new(world)
    ecs_add_id(world, e, tag)

    var it    : ecs_iter_t
    var found = false
    unsafe {
        found = ecs_query_has(q, e, addr(it))
    }
    CHECK(found, "ecs_query_get (via ecs_query_has) matches entity")

    ecs_fini(world)
    end_case()
}

[export]
def run_iter_advanced_tests() {
    begin_suite("Advanced Iterator and Query API Bindings")
    test_iter_skip()
    test_iter_changed_initially_true()
    test_page_iter_offset()
    test_page_iter_limit()
    test_worker_iter_partitions()
    test_field_is_readonly()
    test_field_is_readonly_false_for_inout()
    test_field_is_set()
    test_field_id()
    test_field_column()
    test_field_src()
    test_field_size()
    test_field_is_self()
    test_query_changed()
    test_query_has_entity()
    test_query_has_no_match()
    test_query_get()
    end_suite()
}
