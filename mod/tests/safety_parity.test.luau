local T = require("vise_test")
local World = require("evi_world")
local Runtime = require("evi_runtime")

local NEMESIS_PED = "nemesis_ped_0002"

local function makeRt(opts)
    local o = opts or {}
    local w = o.world or World.new({ seed = o.seed or 6300, day = 1 })
    local state = { wanted = 0, interior = false, spawns = 0, mission = false }
    local hooks = {
        load_saved_text = function() return nil end,
        save_text = function(_t) return true, nil end,
        get_player = function() return { ped = "player_ped_handle", x = 1000.0, y = -1000.0, z = 12.0, heading = 0.0 } end,
        get_hour = function() return 10 end,
        mission_active = function() return state.mission end,
        pressed_debug = function() return false end,
        pressed_antagonize = function() return false end,
        wanted_level = function() return state.wanted end,
        in_interior = function() return state.interior end,
        nearest_ped = function() return nil end,
        nearby_peds = function() return {} end,
        ped_alive = function(h) return h == NEMESIS_PED end,
        ped_dead = function(_h) return false end,
        ped_coords = function(_h) return { x = 1003.0, y = -1000.0, z = 12.0 } end,
        ped_health = function(_h) return 100 end,
        spawn_nemesis = function(_r, _player, cb)
            state.spawns += 1
            cb(NEMESIS_PED, nil)
            return true
        end,
        prompt_on = function(_h, _t) return 1 end,
        prompt_pressed = function(_id) return false end,
        prompt_remove = function(_id) end,
        show_hint = function(_t, _b) end,
        world_label = function(_h, _t) end,
    }
    local rt = Runtime.new({
        hooks = hooks,
        enable_menu = false,
        preloaded_world = w,
        poll_interval = 0.5,
        save_interval = 99.0,
        encounter_check_interval = 0.5,
        encounter_timeout = 300.0,
        initial_settle_seconds = 0.0,
        settle_seconds = 0.5,
        scan_interval = 99.0,
        settings = o.settings or { auto_ambush = true, calm_while_wanted = true, interior_hold = false, encounter_standoff_seconds = 0.0, fists_only_chance = 0.0 },
    })
    return rt, state, w
end

local function plantNemesis(w)
    local rec = w.records[w.factions["vice_beach_crew"].roster[4][1]]
    rec.temper = "Drifter"
    rec.hate = 80
    return rec
end

T.test("calm while wanted pauses new encounters and actions, then releases through settle", function()
    local w = World.new({ seed = 6301, day = 1 })
    plantNemesis(w)
    local rt, state = makeRt({ world = w, seed = 6301 })
    state.wanted = 2
    rt:tick(0.5)
    T.equal(rt.wanted_hold, true)
    T.equal(rt.display_hold, "wanted")
    T.truthy(string.find(table.concat(rt.logs, "\n"), "safety gate: calm hold (wanted 2)", 1, true) ~= nil)
    rt:tick(0.5)
    rt:tick(0.5)
    T.equal(state.spawns, 0)
    T.equal(rt.world.active_encounter, nil)
    T.equal(rt:_hold_message("wanted"), "Action paused: you're wanted. Shake the heat first.")

    rt:queue_action("trigger_ambush")
    rt:tick(0.1)
    T.equal(state.spawns, 0)
    T.equal(rt.safety_blocks, 1)
    local saw_wanted_toast = false
    for _, toast in ipairs(rt.toasts) do
        if string.find(toast.text, "wanted", 1, true) ~= nil then
            saw_wanted_toast = true
        end
    end
    T.truthy(saw_wanted_toast)

    state.wanted = 0
    rt:tick(0.5)
    T.equal(rt.wanted_hold, false)
    T.equal(rt:_safety_hold(), "settling")
    local logs = table.concat(rt.logs, "\n")
    T.truthy(string.find(logs, "safety gate: calm clear (wanted)", 1, true) ~= nil)
    T.truthy(string.find(logs, "safety gate: settling (0.5s) after wanted", 1, true) ~= nil)
    T.equal(state.spawns, 0)
    rt:tick(0.5) -- settle finishes and the next poll starts an encounter
    rt:tick(0.5)
    T.truthy(string.find(table.concat(rt.logs, "\n"), "safety gate: settled (wanted)", 1, true) ~= nil)
    T.truthy(rt.world.active_encounter ~= nil)
    T.equal(state.spawns, 1)
end)

T.test("interior hold follows the hook when enabled and blocks actions until cleared", function()
    local w = World.new({ seed = 6302, day = 1 })
    plantNemesis(w)
    local rt, state = makeRt({ world = w, seed = 6302, settings = { auto_ambush = true, calm_while_wanted = true, interior_hold = true, encounter_standoff_seconds = 0.0, fists_only_chance = 0.0 } })
    state.interior = true
    rt:tick(0.5)
    T.equal(rt.interior_hold_active, true)
    T.equal(rt.display_hold, "interior")
    T.truthy(string.find(table.concat(rt.logs, "\n"), "safety gate: calm hold (interior)", 1, true) ~= nil)
    rt:tick(0.5)
    T.equal(state.spawns, 0)
    rt:queue_action("trigger_ambush")
    rt:tick(0.1)
    T.equal(state.spawns, 0)
    T.equal(rt.safety_blocks, 1)
    T.equal(rt:_hold_message("interior"), "Action paused: find some open air first.")
    state.interior = false
    rt:tick(0.5)
    T.equal(rt.interior_hold_active, false)
    T.truthy(string.find(table.concat(rt.logs, "\n"), "safety gate: calm clear (interior)", 1, true) ~= nil)
end)

T.test("auto ambush toggle stops automatic encounters while manual trigger still works", function()
    local w = World.new({ seed = 6303, day = 1 })
    plantNemesis(w)
    local rt, state = makeRt({ world = w, seed = 6303, settings = { auto_ambush = false, calm_while_wanted = true, interior_hold = false, encounter_standoff_seconds = 0.0, fists_only_chance = 0.0 } })
    for _ = 1, 6 do
        rt:tick(0.5)
    end
    T.equal(state.spawns, 0)
    T.equal(rt.world.active_encounter, nil)
    rt:queue_action("trigger_ambush")
    rt:tick(0.5)
    T.truthy(rt.world.active_encounter ~= nil)
    T.equal(state.spawns, 1)
end)
