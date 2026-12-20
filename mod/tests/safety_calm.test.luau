local T = require("vise_test")
local World = require("evi_world")
local Persist = require("evi_persist")
local Runtime = require("evi_runtime")
local Phone = require("evi_phone")

local function playerAt(x, y, z)
    return { ped = "player_ped_handle", x = x, y = y, z = z, heading = 0.0 }
end

local function baseHooks(state, extra)
    local hooks = {
        load_saved_text = function() return nil end,
        save_text = function(_text) return true, nil end,
        get_player = function() return playerAt(1000.0, -1000.0, 12.0) end,
        get_hour = function() return 9 end,
        mission_active = function() return false end,
        game_busy = function()
            if state.busy then
                return true, state.reason or "cutscene"
            end
            return false, nil
        end,
        pressed_debug = function() return false end,
        nearest_ped = function() return state.ambient end,
        ped_model = function() return "amp_m_y_test_01" end,
        ped_health = function() return state.health end,
        ped_exists = function() return true end,
        ped_dead = function() return state.dead == true end,
        ped_eligible = function(_h) return state.eligible ~= false end,
        ped_mission_entity = function(h) return state.mission_entity == h end,
        ped_in_combat = function(_h, _p) return state.fighting == true end,
        player_in_vehicle = function(_p) return state.in_vehicle == true end,
        damaged_by_player = function(_h, _p) return state.attributed end,
        ped_coords = function(_h) return { x = 1002.0, y = -1000.0, z = 12.0 } end,
        ped_alive = function(_h) return state.alive ~= false end,
        spawn_nemesis = function(r, _player, cb)
            state.nemesis_spawns += 1
            cb("nemesis_ped_0016", nil)
            return true
        end,
        spawn_companion = function(_r, _player, cb)
            state.companion_spawns += 1
            cb("companion_ped_16", nil)
            return true
        end,
        play_speech = function(_ped, _ctx, _fid) return true end,
        world_label = function(_h, _t) end,
        show_hint = function(_t, _b) state.hints += 1 end,
        prompt_on = function(_h, text)
            state.prompt = { id = 1, text = text }
            return 1
        end,
        prompt_pressed = function(_id) return false end,
        prompt_remove = function(_id)
            state.prompt_removed += 1
            state.prompt = nil
        end,
    }
    for k, v in pairs(extra or {}) do
        hooks[k] = v
    end
    return hooks
end

T.test("load grace and post-busy settle hold content and block phone/action spawning", function()
    local w = World.new({ seed = 1122, day = 1 })
    local rec = w.records[w.factions["vice_beach_crew"].roster[4][1]]
    rec.temper = "Drifter"
    rec.hate = 60
    local state = { busy = false, ambient = "ambient_ped_0001", health = 100, attributed = true, eligible = true, fighting = false, in_vehicle = false, nemesis_spawns = 0, companion_spawns = 0, prompt_removed = 0 }
    local rt = Runtime.new({
        hooks = baseHooks(state),
        enable_menu = false,
        preloaded_world = w,
        poll_interval = 0.5,
        save_interval = 99.0,
        encounter_check_interval = 999.0,
        initial_settle_seconds = 3.0,
        settle_seconds = 2.5,
        jump_settle_seconds = 4.0,
    })
    rt:tick(0.5)
    T.equal(rt.tracked, nil)
    rt:queue_action("trigger_ambush")
    rt:tick(0.1)
    T.equal(state.nemesis_spawns, 0)
    local joined = table.concat(rt.logs, "\n")
    T.truthy(string.find(joined, "safety gate: settling (3.0s) after loading", 1, true) ~= nil)
    T.truthy(string.find(joined, "safety gate blocked action: trigger_ambush (settling)", 1, true) ~= nil)
    local p = Phone.action(rt, { action = "trigger_ambush" })
    T.equal(p.ok, false)
    T.truthy(string.find(p.message, "settling", 1, true) ~= nil)
    for _ = 1, 6 do
        rt:tick(0.5)
    end
    T.equal(rt:_safety_hold(), nil)
    rt:queue_action("trigger_ambush")
    rt:tick(0.1)
    T.equal(state.nemesis_spawns, 1)
    T.truthy(rt.world.active_encounter ~= nil)

    -- Entering and clearing the busy gate starts a new settle window.
    state.busy = true
    rt:tick(0.5)
    T.equal(rt.game_busy, true)
    T.equal(rt.world.active_encounter, nil)
    state.busy = false
    rt:tick(0.5)
    T.equal(rt.game_busy, false)
    T.equal(rt:_safety_hold(), "settling")
    rt:queue_action("trigger_ambush")
    rt:tick(0.1)
    T.equal(state.nemesis_spawns, 1)
    joined = table.concat(rt.logs, "\n")
    T.truthy(string.find(joined, "safety gate: settling (2.5s) after cutscene", 1, true) ~= nil)
    T.truthy(string.find(joined, "safety gate blocked action: trigger_ambush (settling)", 1, true) ~= nil)
    for _ = 1, 6 do
        rt:tick(0.5)
    end
    T.equal(rt:_safety_hold(), nil)
    rt:queue_action("trigger_ambush")
    rt:tick(0.1)
    T.equal(state.nemesis_spawns, 2)
    T.truthy(rt.world.active_encounter ~= nil)
end)

T.test("scripted scene hold follows a non-owned mission entity and releases when it leaves", function()
    local w = World.new({ seed = 3344, day = 1 })
    local rec = w.records[w.factions["vice_beach_crew"].roster[4][1]]
    rec.temper = "Drifter"
    rec.hate = 60
    local state = {
        busy = true,
        ambient = "story_ped_0001",
        mission_entity = "story_ped_0001",
        story_far = false,
        health = 100,
        attributed = true,
        eligible = false,
        fighting = false,
        in_vehicle = false,
        nemesis_spawns = 0,
        companion_spawns = 0,
        prompt_removed = 0,
    }
    local hooks = baseHooks(state, {
        ped_coords = function(h)
            if h == "story_ped_0001" then
                if state.story_far then
                    return { x = 1400.0, y = -1000.0, z = 12.0 }
                end
                return { x = 1004.0, y = -1000.0, z = 12.0 }
            end
            return { x = 1002.0, y = -1000.0, z = 12.0 }
        end,
    })
    local rt = Runtime.new({
        hooks = hooks,
        enable_menu = false,
        preloaded_world = w,
        poll_interval = 0.5,
        save_interval = 99.0,
        encounter_check_interval = 999.0,
        settle_seconds = 1.0,
    })
    rt:tick(0.5)
    T.equal(rt.game_busy, true)
    state.busy = false
    rt:tick(0.5)
    local joined = table.concat(rt.logs, "\n")
    T.truthy(string.find(joined, "safety gate: story scene nearby", 1, true) ~= nil)
    T.equal(rt:_safety_hold(), "story_scene")
    T.equal(rt.tracked, nil)
    -- The HUD render thread must read a cached hold, never native hooks.
    local saved_coords = rt.hooks.ped_coords
    rt.hooks.ped_coords = function() error("HUD must not call native hooks") end
    local overlay = rt:get_overlay_state()
    rt.hooks.ped_coords = saved_coords
    T.truthy(string.find(table.concat(overlay.debug_lines, "\n"), "SAFETY HOLD: story_scene", 1, true) ~= nil)
    for _ = 1, 3 do
        rt:tick(0.5)
    end
    T.equal(rt:_safety_hold(), "story_scene")
    rt:queue_action("trigger_ambush")
    rt:tick(0.1)
    T.equal(state.nemesis_spawns, 0)
    joined = table.concat(rt.logs, "\n")
    T.truthy(string.find(joined, "safety gate blocked action: trigger_ambush (story_scene)", 1, true) ~= nil)
    local r = Phone.action(rt, { action = "trigger_ambush" })
    T.equal(r.ok, false)
    T.truthy(string.find(r.message, "scripted scene", 1, true) ~= nil)
    state.health = 50
    state.attributed = true
    rt:tick(0.5)
    T.equal(rt.tracked, nil)
    T.equal(rt.world.stats.deaths, 0)

    state.story_far = true
    rt:tick(0.5)
    T.truthy(string.find(table.concat(rt.logs, "\n"), "safety gate: story scene over (left the area)", 1, true) ~= nil)
    rt:tick(0.5)
    T.equal(rt:_safety_hold(), nil)
    rt:queue_action("trigger_ambush")
    rt:tick(0.1)
    T.equal(state.nemesis_spawns, 1)
    T.truthy(rt.world.active_encounter ~= nil)
end)

T.test("fast-travel jump clears transient encounter and prompt, keeps companions and settles", function()
    local w = World.new({ seed = 5566, day = 1 })
    local fid = "vice_beach_crew"
    local rec = w.records[w.factions[fid].roster[4][1]]
    rec.temper = "Drifter"
    rec.hate = 60
    local comp_rec = w.records[w.factions[fid].roster[3][1]]
    comp_rec.temper = "Drifter"
    World.recruit_record(w, comp_rec.id, 1)
    local state = { busy = false, ambient = "ambient_ped_0001", px = 1000.0, health = 100, attributed = true, eligible = true, fighting = false, in_vehicle = false, nemesis_spawns = 0, companion_spawns = 0, prompt_removed = 0 }
    local hooks = baseHooks(state, {
        get_player = function()
            return playerAt(state.px, -1000.0, 12.0)
        end,
    })
    local rt = Runtime.new({
        hooks = hooks,
        enable_menu = false,
        preloaded_world = w,
        poll_interval = 0.5,
        save_interval = 99.0,
        encounter_check_interval = 999.0,
        jump_settle_seconds = 3.0,
        settle_seconds = 0.5,
    })
    rt:tick(0.5)
    rt:queue_action("trigger_ambush")
    rt:tick(0.1)
    rt:queue_action("call_recruit")
    rt:tick(0.1)
    T.equal(state.nemesis_spawns, 1)
    T.equal(state.companion_spawns, 1)
    T.truthy(rt.world.active_encounter ~= nil)
    T.truthy(next(rt.companions) ~= nil)

    state.px = 1700.0
    rt:tick(0.3)
    T.equal(rt.world.active_encounter, nil)
    T.equal(rt.tracked, nil)
    T.equal(rt.prompt, nil)
    T.truthy(next(rt.companions) ~= nil)
    T.truthy(string.find(table.concat(rt.logs, "\n"), "safety gate: world jump", 1, true) ~= nil)
    T.equal(rt:_safety_hold(), "settling")
    rt:queue_action("trigger_ambush")
    rt:tick(0.1)
    T.equal(state.nemesis_spawns, 1)
    for _ = 1, 7 do
        rt:tick(0.5)
    end
    T.equal(rt:_safety_hold(), nil)
    rt:queue_action("trigger_ambush")
    rt:tick(0.1)
    T.equal(state.nemesis_spawns, 2)
    T.truthy(next(rt.companions) ~= nil)
end)

T.test("unreadable saved world runs read-only and is kept until explicit reset", function()
    local saved_text = nil
    local save_count = 0
    local state = { busy = false, ambient = nil, health = 100, attributed = true, eligible = true, fighting = false, in_vehicle = false, nemesis_spawns = 0, companion_spawns = 0, prompt_removed = 0 }
    local hooks = baseHooks(state, {
        load_saved_text = function() return "EVIW2-not-a-valid-world-payload" end,
        save_text = function(text)
            saved_text = text
            save_count += 1
            return true, nil
        end,
    })
    local rt = Runtime.new({
        hooks = hooks,
        enable_menu = false,
        poll_interval = 0.5,
        save_interval = 99.0,
        encounter_check_interval = 999.0,
    })
    rt:tick(0.5)
    T.truthy(rt.loaded)
    T.equal(rt.save_readonly, true)
    T.truthy(string.find(table.concat(rt.logs, "\n"), "running read-only", 1, true) ~= nil)
    T.equal(save_count, 0)
    for _ = 1, 4 do
        rt:tick(0.5)
    end
    T.equal(save_count, 0)
    local ok, err = rt:flush_save()
    T.equal(ok, false)
    T.equal(err, "save_readonly")
    local overlay = rt:get_overlay_state()
    T.truthy(string.find(table.concat(overlay.debug_lines, "\n"), "SAVE READ-ONLY", 1, true) ~= nil)

    rt:queue_action("advance_day")
    rt:tick(0.1)
    T.equal(save_count, 0)
    rt:queue_action("reset_world")
    rt:tick(0.1)
    T.equal(rt.save_readonly, false)
    local ok2, err2 = rt:flush_save()
    T.equal(ok2, true)
    T.equal(err2, nil)
    T.truthy(type(saved_text) == "string" and #saved_text > 50)
    T.equal(save_count, 1)
    T.truthy(string.find(table.concat(rt.logs, "\n"), "save writes re-enabled", 1, true) ~= nil)
end)

T.test("a scripted scene appearing mid-encounter aborts it and dismisses companions", function()
    local w = World.new({ seed = 7788, day = 1 })
    local fid = "vice_beach_crew"
    local rec = w.records[w.factions[fid].roster[4][1]]
    rec.temper = "Drifter"
    rec.hate = 60
    local comp_rec = w.records[w.factions[fid].roster[3][1]]
    comp_rec.temper = "Drifter"
    World.recruit_record(w, comp_rec.id, 1)
    local state = { busy = false, ambient = nil, mission_entity = nil, health = 100, attributed = true, eligible = true, fighting = false, in_vehicle = false, nemesis_spawns = 0, companion_spawns = 0, prompt_removed = 0 }
    local rt = Runtime.new({
        hooks = baseHooks(state),
        enable_menu = false,
        preloaded_world = w,
        poll_interval = 0.5,
        save_interval = 99.0,
        encounter_check_interval = 999.0,
        settle_seconds = 0.0,
        jump_settle_seconds = 0.0,
    })
    rt:tick(0.5)
    rt:queue_action("trigger_ambush")
    rt:tick(0.5)
    rt:queue_action("call_recruit")
    rt:tick(0.5)
    T.truthy(rt.world.active_encounter ~= nil)
    T.truthy(rt.encounter_handle ~= nil)
    T.truthy(rt.prompt ~= nil)
    T.truthy(next(rt.companions) ~= nil)

    state.ambient = "story_ped_0042"
    state.mission_entity = "story_ped_0042"
    state.eligible = false
    rt:tick(0.5)
    T.equal(rt:_safety_hold(), "story_scene")
    T.equal(rt.world.active_encounter, nil)
    T.equal(rt.encounter_handle, nil)
    T.equal(rt.prompt, nil)
    T.equal(next(rt.companions), nil)
    local joined = table.concat(rt.logs, "\n")
    T.truthy(string.find(joined, "story scene nearby", 1, true) ~= nil)
    T.truthy(string.find(joined, "dismissed companions", 1, true) ~= nil)
end)

T.test("refused gameui reads fail safe to read-only mode", function()
    local state = { busy = false, ambient = nil, health = 100, attributed = true, eligible = true, fighting = false, in_vehicle = false, nemesis_spawns = 0, companion_spawns = 0, prompt_removed = 0 }
    local sets = {}
    local refused = {
        save_get = function(_name) return false, "unavailable" end,
        save_set = function(name, gen, payload)
            sets[#sets + 1] = { name = name, gen = gen, payload = payload }
            return true, nil
        end,
    }
    local hooks1 = baseHooks(state)
    hooks1.load_saved_text = nil
    hooks1.save_text = nil
    local rt1 = Runtime.new({
        hooks = hooks1,
        enable_menu = false,
        gameui = refused,
        poll_interval = 0.5,
        save_interval = 99.0,
        encounter_check_interval = 999.0,
    })
    rt1:tick(0.1)
    T.truthy(rt1.loaded)
    T.equal(rt1.save_readonly, true)
    T.truthy(string.find(table.concat(rt1.logs, "\n"), "gameui unavailable", 1, true) ~= nil)
    local ok, err = rt1:flush_save()
    T.equal(ok, false)
    T.equal(err, "save_readonly")
    T.equal(#sets, 0)
end)

T.test("gameui save path writes manifest and chunks with the current generation", function()
    local fresh_sets = {}
    local fresh = {
        save_get = function(_name) return 0, nil end,
        save_set = function(name, gen, payload)
            fresh_sets[#fresh_sets + 1] = { name = name, gen = gen, payload = payload }
            return true, nil
        end,
    }
    local state = { busy = false, ambient = nil, health = 100, attributed = true, eligible = true, fighting = false, in_vehicle = false, nemesis_spawns = 0, companion_spawns = 0, prompt_removed = 0 }
    local hooks2 = baseHooks(state)
    hooks2.load_saved_text = nil
    hooks2.save_text = nil
    local minimal = {
        schema_version = 2, rng_state = 1, day = 1, next_id = 1, masked = false,
        record_order = {}, records = {}, faction_order = {}, factions = {},
        newspapers = {}, chronicle = {}, news_queue = {}, cooldowns = {}, recruits = {},
        hideouts = {}, hideout_order = {}, memorials = {}, stats = {},
    }
    local rt2 = Runtime.new({
        hooks = hooks2,
        enable_menu = false,
        gameui = fresh,
        preloaded_world = minimal,
        poll_interval = 0.5,
        save_interval = 99.0,
        encounter_check_interval = 999.0,
    })
    rt2:tick(0.1)
    T.equal(rt2.loaded, true)
    T.equal(rt2.save_readonly, false)
    local ok2, err2 = rt2:flush_save()
    T.equal(ok2, true)
    T.equal(err2, nil)
    T.truthy(#fresh_sets >= 2)
    T.equal(fresh_sets[1].name, Persist.BASE_NAME)
    T.equal(fresh_sets[1].gen, 0)
    T.truthy(string.find(fresh_sets[1].payload, Persist.MAGIC, 1, true) ~= nil)
end)
