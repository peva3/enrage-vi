local T = require("vise_test")
local World = require("evi_world")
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

T.test("safety gate pauses encounters, companions, prompts and actions during missions or cutscenes", function()
    local w = World.new({ seed = 2468, day = 1 })
    local fid = "vice_beach_crew"
    local rec = w.records[w.factions[fid].roster[4][1]]
    rec.temper = "Drifter"
    rec.hate = 60
    local comp_rec = w.records[w.factions[fid].roster[3][1]]
    comp_rec.temper = "Drifter"
    local recruited = World.recruit_record(w, comp_rec.id, 1)
    T.truthy(recruited ~= nil)
    local state = {
        busy = false,
        reason = "cutscene",
        ambient = "ambient_ped_0001",
        health = 100,
        attributed = true,
        eligible = true,
        fighting = false,
        in_vehicle = false,
        nemesis_spawns = 0,
        companion_spawns = 0,
        encounter_cleanup = 0,
        companion_cleanup = 0,
        hints = 0,
        prompt = nil,
        prompt_removed = 0,
    }
    local rt = Runtime.new({
        hooks = baseHooks(state),
        enable_menu = false,
        preloaded_world = w,
        poll_interval = 0.5,
        save_interval = 99.0,
        encounter_check_interval = 99.0,
        encounter_standoff_seconds = 0,
    })
    rt:tick(0.5)
    T.truthy(rt.tracked ~= nil)
    rt:queue_action("trigger_ambush")
    rt:tick(0.5)
    rt:queue_action("call_recruit")
    rt:tick(0.5)
    T.equal(state.nemesis_spawns, 1)
    T.equal(state.companion_spawns, 1)
    T.truthy(rt.world.active_encounter ~= nil)
    T.truthy(rt.prompt ~= nil)
    T.equal(state.prompt.text, "INTERROGATE " .. string.upper(rec.name))
    -- Attach fake directors so cleanup behavior is observable.
    rt.cast = { cleanup = function(_self, mode) if mode == "delete" then state.encounter_cleanup += 1 end end }
    rt.companion_cast = { cleanup = function(_self, mode) if mode == "delete" then state.companion_cleanup += 1 end end }

    local hints_before = state.hints
    state.busy = true
    rt:tick(0.5)
    T.equal(rt.game_busy, true)
    T.equal(rt.busy_reason, "cutscene")
    T.equal(rt.world.active_encounter, nil)
    T.equal(rt.encounter_handle, nil)
    T.equal(next(rt.companions), nil)
    T.equal(state.encounter_cleanup, 1)
    T.equal(state.companion_cleanup, 1)
    T.equal(rt.prompt, nil)
    T.equal(state.prompt_removed, 1)
    T.equal(rt.tracked, nil)
    T.equal(state.hints, hints_before) -- no native hint box writes while busy
    local joined = table.concat(rt.logs, "\n")
    T.truthy(string.find(joined, "safety gate: paused (cutscene)", 1, true) ~= nil)

    -- Busy gate blocks spawning/targeting actions and ambient adoption.
    local records_before = #rt.world.record_order
    rt:queue_action("trigger_ambush")
    rt:queue_action("call_recruit")
    rt:queue_action("simulate_assault")
    state.health = 50
    rt:tick(0.5)
    T.equal(state.nemesis_spawns, 1)
    T.equal(state.companion_spawns, 1)
    T.equal(rt.tracked, nil)
    T.equal(#rt.world.record_order, records_before)
    T.truthy(rt.safety_blocks >= 3)
    joined = table.concat(rt.logs, "\n")
    T.truthy(string.find(joined, "safety gate blocked action: trigger_ambush", 1, true) ~= nil)
    T.truthy(string.find(joined, "safety gate blocked action: simulate_assault", 1, true) ~= nil)

    -- Clearing the gate starts a short settle window before content resumes.
    state.busy = false
    rt:tick(0.5)
    T.equal(rt.game_busy, false)
    joined = table.concat(rt.logs, "\n")
    T.truthy(string.find(joined, "safety gate: clear", 1, true) ~= nil)
    T.truthy(string.find(joined, "safety gate: settling (2.5s) after cutscene", 1, true) ~= nil)
    rt:queue_action("trigger_ambush")
    rt:tick(0.1)
    T.equal(state.nemesis_spawns, 1)
    T.equal(rt.tracked, nil)
    joined = table.concat(rt.logs, "\n")
    T.truthy(string.find(joined, "safety gate blocked action: trigger_ambush (settling)", 1, true) ~= nil)
    for _ = 1, 6 do
        rt:tick(0.5)
    end
    rt:queue_action("trigger_ambush")
    rt:tick(0.1)
    T.equal(state.nemesis_spawns, 2)
    T.truthy(rt.world.active_encounter ~= nil)
end)

T.test("ambient guard excludes mission entities, own actors, vehicles and already-fighting peds", function()
    local w = World.new({ seed = 9753, day = 1 })
    local rec = w.records[w.factions["vice_beach_crew"].roster[4][1]]
    rec.temper = "Drifter"
    rec.hate = 55
    local state = {
        busy = false,
        ambient = "mission_ped_002",
        health = 100,
        attributed = true,
        eligible = false,
        fighting = false,
        in_vehicle = false,
        nemesis_spawns = 0,
        companion_spawns = 0,
        prompt_removed = 0,
    }
    local rt = Runtime.new({
        hooks = baseHooks(state),
        enable_menu = false,
        preloaded_world = w,
        poll_interval = 0.5,
        save_interval = 99.0,
        encounter_check_interval = 999.0,
    })
    local records_before = #w.record_order
    rt:tick(0.5)
    T.equal(rt.tracked, nil)
    state.health = 40
    rt:tick(0.5)
    T.equal(rt.tracked, nil)
    T.equal(#w.record_order, records_before)

    -- Already-fighting peds (police, scripted brawls) are not adopted on sight.
    state.ambient = "fighting_ped_003"
    state.eligible = true
    state.fighting = true
    state.health = 100
    rt:tick(0.5)
    T.equal(rt.tracked, nil)
    T.equal(#w.record_order, records_before)

    -- Own companion handle is never adopted even if generic eligibility says yes.
    state.ambient = "companion_ped_16"
    state.fighting = false
    rt.companions["fake_recruit"] = { record_id = "fake_recruit", handle = "companion_ped_16" }
    rt:tick(0.5)
    T.equal(rt.tracked, nil)
    T.equal(#w.record_order, records_before)

    -- A tracked ambient ped that becomes a mission entity is dropped before deeds.
    rt.companions = {}
    state.ambient = "ambient_ped_0001"
    state.health = 100
    rt:tick(0.5)
    T.truthy(rt.tracked ~= nil)
    T.equal(rt.tracked.handle, "ambient_ped_0001")
    state.eligible = false
    state.health = 30
    rt:tick(0.5)
    T.equal(rt.tracked, nil)
    T.equal(#w.record_order, records_before)
end)

T.test("damage attribution rejects external damage and falls back when no native signal is available", function()
    local function makeRuntime(state)
        local w = World.new({ seed = 1357, day = 1 })
        local rec = w.records[w.factions["vice_beach_crew"].roster[4][1]]
        rec.temper = "Drifter"
        rec.hate = 55
        local rt = Runtime.new({
            hooks = baseHooks(state),
            enable_menu = false,
            preloaded_world = w,
            poll_interval = 0.5,
            save_interval = 99.0,
            encounter_check_interval = 999.0,
        })
        return rt, w, rec
    end

    -- External damage: health falls but the engine says the player did not do it.
    local state_ext = { busy = false, ambient = "ambient_ped_0001", health = 100, attributed = false, eligible = true, fighting = false, in_vehicle = false, nemesis_spawns = 0, companion_spawns = 0, prompt_removed = 0 }
    local rt_ext, w_ext = makeRuntime(state_ext)
    local count_ext = #w_ext.record_order
    rt_ext:tick(0.5)
    state_ext.health = 50
    rt_ext:tick(0.5)
    T.equal(rt_ext.tracked.record_id, nil)
    T.equal(#w_ext.record_order, count_ext)

    -- External death of an untracked-for-adoption ped is not logged as a killing.
    state_ext.dead = true
    state_ext.health = 0
    rt_ext:tick(0.5)
    T.equal(rt_ext.tracked.kill_logged, false)
    T.equal(#w_ext.record_order, count_ext)
    T.equal(w_ext.stats.deaths, 0)

    -- No attribution signal (nil): fall back to the legacy health-drop signal.
    local state_fallback = { busy = false, ambient = "ambient_ped_0001", health = 100, attributed = nil, eligible = true, fighting = false, in_vehicle = false, nemesis_spawns = 0, companion_spawns = 0, prompt_removed = 0 }
    local rt_fb, w_fb = makeRuntime(state_fallback)
    rt_fb:tick(0.5)
    state_fallback.health = 55
    rt_fb:tick(0.5)
    T.truthy(rt_fb.tracked.record_id ~= nil)
    local rec_fb = w_fb.records[rt_fb.tracked.record_id]
    T.truthy(rec_fb ~= nil and rec_fb.hate >= 7)

    -- Player-caused one-shot kill: adopts and records the death.
    local state_kill = { busy = false, ambient = "ambient_ped_0001", health = 100, attributed = true, eligible = true, fighting = false, in_vehicle = false, nemesis_spawns = 0, companion_spawns = 0, prompt_removed = 0 }
    local rt_kill, w_kill = makeRuntime(state_kill)
    rt_kill:tick(0.5)
    state_kill.health = 0
    state_kill.dead = true
    rt_kill:tick(0.5)
    T.truthy(rt_kill.tracked.record_id ~= nil)
    T.equal(w_kill.stats.deaths, 1)
    T.equal(w_kill.records[rt_kill.tracked.record_id].status, "dead")
end)

T.test("vehicle guard defers encounters and blocks phone/action spawning until back on foot", function()
    local w = World.new({ seed = 8642, day = 1 })
    local rec = w.records[w.factions["vice_beach_crew"].roster[4][1]]
    rec.temper = "Drifter"
    rec.hate = 60
    local comp_rec = w.records[w.factions["vice_beach_crew"].roster[3][1]]
    comp_rec.temper = "Drifter"
    World.recruit_record(w, comp_rec.id, 1)
    local state = { busy = false, ambient = nil, health = 100, attributed = true, eligible = true, fighting = false, in_vehicle = true, nemesis_spawns = 0, companion_spawns = 0, prompt_removed = 0 }
    local rt = Runtime.new({
        hooks = baseHooks(state),
        enable_menu = false,
        preloaded_world = w,
        poll_interval = 0.5,
        save_interval = 99.0,
        encounter_check_interval = 1.0,
    })
    rt:tick(0.5)
    rt:tick(0.5)
    rt:tick(0.5)
    T.equal(state.nemesis_spawns, 0)
    T.equal(rt.world.active_encounter, nil)
    rt:queue_action("trigger_ambush")
    rt:tick(0.1)
    T.equal(state.nemesis_spawns, 0)
    T.truthy(string.find(table.concat(rt.logs, "\n"), "player_in_vehicle", 1, true) ~= nil)
    rt:queue_action("call_recruit")
    rt:tick(0.1)
    T.equal(state.companion_spawns, 0)
    T.truthy(string.find(table.concat(rt.logs, "\n"), "companion spawn blocked: player_in_vehicle", 1, true) ~= nil)

    state.in_vehicle = false
    rt:tick(0.5)
    rt:tick(0.5)
    rt:tick(0.5)
    T.equal(state.nemesis_spawns, 1)
    T.truthy(rt.world.active_encounter ~= nil)
    rt:queue_action("call_recruit")
    rt:tick(0.1)
    T.equal(state.companion_spawns, 1)

    -- Phone actions use the same guards.
    rt:_finish_encounter("aborted")
    rt.game_busy = true
    local r1 = Phone.action(rt, { action = "trigger_ambush" })
    T.equal(r1.ok, false)
    T.truthy(string.find(r1.message, "paused", 1, true) ~= nil)
    local r2 = Phone.action(rt, { action = "call_recruit" })
    T.equal(r2.ok, false)
    local r3 = Phone.action(rt, { action = "simulate_assault" })
    T.equal(r3.ok, false)
    rt.game_busy = false
    state.in_vehicle = true
    local r4 = Phone.action(rt, { action = "trigger_ambush" })
    T.equal(r4.ok, false)
    T.truthy(string.find(r4.message, "vehicle", 1, true) ~= nil)
    local r5 = Phone.action(rt, { action = "call_recruit" })
    T.equal(r5.ok, false)
    T.truthy(string.find(r5.message, "vehicle", 1, true) ~= nil)
end)

T.test("masked death of an already-known nemesis kills the record without a witnessed killing deed", function()
    local w = World.new({ seed = 6061, day = 1 })
    local state = { busy = false, ambient = "ambient_ped_0001", health = 100, attributed = true, eligible = true, fighting = false, in_vehicle = false, nemesis_spawns = 0, companion_spawns = 0, prompt_removed = 0 }
    local rt = Runtime.new({
        hooks = baseHooks(state),
        enable_menu = false,
        preloaded_world = w,
        poll_interval = 0.5,
        save_interval = 99.0,
        encounter_check_interval = 999.0,
    })
    rt:tick(0.5)
    T.truthy(rt.tracked ~= nil and rt.tracked.record_id == nil)
    state.health = 55
    rt:tick(0.5)
    local rec = w.records[rt.tracked.record_id]
    T.truthy(rec ~= nil)
    T.truthy(rec.hate > 0)
    rt:queue_action("toggle_mask")
    rt:tick(0.1)
    T.equal(w.masked, true)
    local hate_before = rec.hate
    local deeds_before = #rec.deeds
    local wounds_before = #rec.wounds
    state.health = 0
    state.dead = true
    rt:tick(0.5)
    T.equal(rec.status, "dead")
    T.equal(w.stats.deaths, 1)
    T.equal(rec.hate, hate_before)
    T.equal(#rec.deeds, deeds_before)
    T.equal(#rec.wounds, wounds_before)
    T.equal(w.stats.deeds_applied, 1)
end)
