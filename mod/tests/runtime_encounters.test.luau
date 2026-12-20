local T = require("vise_test")
local Data = require("evi_data")
local World = require("evi_world")
local Runtime = require("evi_runtime")

local function playerAt(x, y, z)
    return { ped = "player_ped_handle", x = x, y = y, z = z, heading = 0.0 }
end

T.test("runtime ambush spawns, resolves killed, and respects mission abort", function()
    local function makeRuntime(seed)
        local w = World.new({ seed = seed, day = 1 })
        local fid = "vice_beach_crew"
        local rec = w.records[w.factions[fid].roster[4][1]]
        rec.temper = "Drifter"
        rec.hate = 55
        local state = { alive = true, coords = { x = 1000.0, y = -1000.0, z = 12.0 }, mission = false, spawned = 0, cleaned = 0 }
        local hooks = {
            load_saved_text = function() return nil end,
            save_text = function(_text) return true, nil end,
            get_player = function() return playerAt(1000.0, -1000.0, 12.0) end,
            get_hour = function() return 9 end,
            mission_active = function() return state.mission end,
            pressed_debug = function() return false end,
            nearest_ped = function() return nil end,
            spawn_nemesis = function(r, _player, cb)
                state.spawned += 1
                cb("nemesis_handle_" .. r.id, nil)
                return true
            end,
            ped_alive = function(h) return state.alive and h == "nemesis_handle_" .. rec.id end,
            ped_coords = function(_h) return state.coords end,
            ped_dead = function(_h) return not state.alive end,
        }
        local rt = Runtime.new({
            hooks = hooks,
            enable_menu = false,
            preloaded_world = w,
            poll_interval = 0.5,
            save_interval = 99.0,
            encounter_check_interval = 99.0,
        })
        return rt, rec, state
    end

    local rt, rec, state = makeRuntime(2468)
    rt:tick(0.5)
    rt:queue_action("trigger_ambush")
    rt:tick(0.5)
    T.equal(state.spawned, 1)
    T.truthy(rt.world.active_encounter ~= nil)
    T.equal(rt.world.active_encounter.record_id, rec.id)
    T.equal(rt.encounter_handle, "nemesis_handle_" .. rec.id)
    T.truthy(rt.name_card ~= nil)
    T.equal(rt.name_card.card.title, rec.name)

    -- Kill the nemesis: the next poll resolves the encounter and faction succession runs.
    state.alive = false
    rt:tick(0.5)
    T.equal(rt.world.active_encounter, nil)
    T.equal(rec.status, "dead")
    T.equal(rt.encounter_handle, nil)
    T.truthy(rt.world.stats.encounters_resolved >= 1)

    -- Mission starts mid-encounter: aborted.
    local rt2, rec2, state2 = makeRuntime(1357)
    rt2:tick(0.5)
    rt2:queue_action("trigger_ambush")
    rt2:tick(0.5)
    T.truthy(rt2.world.active_encounter ~= nil)
    state2.mission = true
    rt2:tick(0.5)
    T.equal(rt2.world.active_encounter, nil)
    T.equal(rec2.status, "alive")

    -- Escape: ped stays far away for 4 seconds and the record survives with more hate.
    local rt3, rec3, state3 = makeRuntime(9753)
    local before = rec3.hate
    rt3:tick(0.5)
    rt3:queue_action("trigger_ambush")
    rt3:tick(0.5)
    state3.coords = { x = 1300.0, y = -1000.0, z = 12.0 }
    for _ = 1, 10 do
        rt3:tick(0.5)
    end
    T.equal(rt3.world.active_encounter, nil)
    T.equal(rec3.status, "alive")
    T.truthy(rec3.hate > before)
end)

T.test("runtime defers encounters during missions and automatically selects eligible district records", function()
    local w = World.new({ seed = 8642, day = 1 })
    local fid = "vice_beach_crew"
    local rec = w.records[w.factions[fid].roster[4][1]]
    rec.temper = "Drifter"
    rec.hate = 60
    local state = { mission = true, spawned = 0 }
    local hooks = {
        load_saved_text = function() return nil end,
        save_text = function(_text) return true, nil end,
        get_player = function() return playerAt(1000.0, -1000.0, 12.0) end,
        get_hour = function() return 9 end,
        mission_active = function() return state.mission end,
        pressed_debug = function() return false end,
        nearest_ped = function() return nil end,
        spawn_nemesis = function(r, _player, cb)
            state.spawned += 1
            cb("handle_" .. r.id, nil)
            return true
        end,
        ped_alive = function() return true end,
        ped_coords = function() return { x = 1000.0, y = -1000.0, z = 12.0 } end,
    }
    local rt = Runtime.new({
        hooks = hooks,
        enable_menu = false,
        preloaded_world = w,
        poll_interval = 0.5,
        save_interval = 99.0,
        encounter_check_interval = 1.0,
    })
    rt:tick(0.5)
    T.equal(rt.mission_active, true)
    T.equal(state.spawned, 0)
    T.equal(rt.world.active_encounter, nil)
    -- Leave the mission: the settle window holds spawning for 2.5 s first.
    state.mission = false
    rt:tick(0.5)
    rt:tick(0.5)
    rt:tick(0.5)
    T.equal(rt.mission_active, false)
    T.equal(state.spawned, 0)
    T.equal(rt:_safety_hold(), "settling")
    for _ = 1, 5 do
        rt:tick(0.5)
    end
    T.equal(rt:_safety_hold(), nil)
    T.equal(state.spawned, 1)
    T.truthy(rt.world.active_encounter ~= nil)
    T.equal(rt.world.active_encounter.record_id, rec.id)
end)

