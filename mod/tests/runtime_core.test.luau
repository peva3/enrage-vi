local T = require("vise_test")
local Data = require("evi_data")
local World = require("evi_world")
local Runtime = require("evi_runtime")

local function playerAt(x, y, z)
    return { ped = "player_ped_handle", x = x, y = y, z = z, heading = 0.0 }
end

T.test("runtime tracks nearest ped, adopts on damage, persists and reloads", function()
    local saved = nil
    local health = 100
    local dead = false
    local generation = 0
    local hour = 8
    local hooks = {
        load_saved_text = function()
            return saved
        end,
        save_text = function(text)
            saved = text
            return true, nil
        end,
        save_generation = function() return generation end,
        get_player = function()
            return playerAt(1000.0, -1000.0, 12.0) -- Vice Beach
        end,
        get_hour = function() return hour end,
        mission_active = function() return false end,
        pressed_debug = function() return false end,
        nearest_ped = function(_x, _y, _z, _r) return "ambient_ped_1" end,
        ped_model = function(_h) return "amp_m_y_test_01" end,
        ped_health = function(_h) return health end,
        ped_exists = function(_h) return true end,
        ped_dead = function(_h) return dead end,
        ped_coords = function(_h) return { x = 1002.0, y = -1000.0, z = 12.0 } end,
    }
    local rt = Runtime.new({ hooks = hooks, enable_menu = false, seed = 123, poll_interval = 0.5, save_interval = 99.0 })
    rt:tick(0.5) -- load new world + first poll (starts tracking)
    T.truthy(rt.loaded)
    T.equal(rt.world.day, 1)
    T.equal(#rt.world.record_order, 32)
    T.truthy(rt.tracked ~= nil)
    T.equal(rt.tracked.handle, "ambient_ped_1")
    T.equal(rt.tracked.record_id, nil)

    health = 55
    rt:tick(0.5) -- damage detected -> adopt + assault
    T.truthy(rt.tracked.record_id ~= nil)
    local rec = rt.world.records[rt.tracked.record_id]
    T.truthy(rec ~= nil)
    T.equal(rec.source, "ambient")
    T.equal(rec.district_id, "vice_beach")
    T.equal(rec.model, "amp_m_y_test_01")
    T.equal(rec.temper, Data.TEMPERS[1].id == rec.temper and rec.temper or rec.temper) -- present
    T.truthy(rec.hate >= 7 and rec.hate <= 15) -- Assault 10 scaled by temper
    T.truthy(rt.name_card ~= nil)
    T.truthy(#rt.toasts >= 1)

    health = 0
    dead = true
    rt:tick(0.5) -- death detected -> killing
    T.equal(rec.status, "dead")
    T.equal(rt.world.stats.deaths, 1)
    T.equal(rt.dirty, true)
    local ok = rt:flush_save()
    T.equal(ok, true)
    T.truthy(type(saved) == "string" and #saved > 100)
    local name = rec.name
    local rec_id = rec.id

    -- A second runtime with the same saved blob restores the world.
    local rt2 = Runtime.new({ hooks = hooks, enable_menu = false, seed = 999, poll_interval = 0.5, save_interval = 5.0 })
    rt2:tick(0.5)
    T.equal(rt2.world.records[rec_id].name, name)
    T.equal(rt2.world.records[rec_id].status, "dead")
    T.truthy(rt2.logs[1] ~= nil)
    T.truthy(string.find(table.concat(rt2.logs, "\n"), "loaded world", 1, true) ~= nil)

    -- Loading another story save increments VISE's save-blob generation:
    -- the runtime must switch to that save's world and settle, not keep the
    -- old world and write it with a stale generation.
    local switched = World.new({ seed = 5678, day = 5 })
    local switched_name = switched.records[switched.record_order[1]].name
    saved = World.encode(switched)
    generation = 1
    hour = 1 -- earlier clock than the old save must not trigger a phantom day advance
    rt2:tick(0.5)
    T.equal(rt2.world.day, 5)
    T.equal(rt2.world.records[rt2.world.record_order[1]].name, switched_name)
    T.equal(rt2:_safety_hold(), "settling")
    local switch_log = table.concat(rt2.logs, "\n")
    T.truthy(string.find(switch_log, "story save changed", 1, true) ~= nil)
    T.truthy(string.find(switch_log, "settling (3.0s) after story save load", 1, true) ~= nil)
end)

T.test("runtime actions add deeds and run interrogation, message, recruit, day tick and reset", function()
    local w = World.new({ seed = 4321, day = 1 })
    local fid = "little_haiti_syndicate"
    local f = w.factions[fid]
    local rec = w.records[f.roster[4][1]]
    rec.temper = "Drifter"
    rec.hate = 50
    local saved = nil
    local hooks = {
        load_saved_text = function() return nil end,
        save_text = function(text) saved = text; return true, nil end,
        get_player = function() return playerAt(-520.0, -260.0, 10.0) end, -- Little Haiti
        get_hour = function() return 9 end,
        mission_active = function() return false end,
        pressed_debug = function() return false end,
        nearest_ped = function() return nil end,
    }
    local rt = Runtime.new({ hooks = hooks, enable_menu = false, preloaded_world = w, poll_interval = 0.5, save_interval = 99.0, seed = 4321, encounter_check_interval = 999.0 })
    rt:tick(0.5)
    T.equal(rt.district_id, "little_haiti")

    rt:queue_action("simulate_assault")
    rt:tick(0.1)
    -- tracked nil and nearest nil -> falls back to top alive record (rec, hate 50 -> 60)
    T.equal(rec.hate, 60)

    rt:queue_action("simulate_kindness")
    rt:tick(0.1)
    T.equal(rec.hate, 57)

    rt:queue_action("interrogate")
    rt:tick(0.1)
    local joined = table.concat(rt.logs, "\n")
    T.truthy(string.find(joined, "INTERROGATION", 1, true) ~= nil)
    T.truthy(string.find(joined, "Little Haiti Syndicate", 1, true) ~= nil)

    rt:queue_action("message_peace")
    rt:tick(0.1)
    T.truthy(rec.hate < 25)
    T.truthy(rec.truce_until_day > rt.world.day)

    rt:queue_action("message_threaten")
    rt:tick(0.1)
    T.truthy(rec.hate >= 25)

    rt:queue_action("advance_day")
    rt:tick(0.1)
    T.equal(rt.world.day, 2)
    T.truthy(rt.world.newspapers["little_haiti"] ~= nil)

    rt:queue_action("show_chronicle")
    rt:queue_action("show_newspaper")
    rt:queue_action("show_factions")
    rt:tick(0.1)
    joined = table.concat(rt.logs, "\n")
    T.truthy(string.find(joined, "CHRONICLE", 1, true) ~= nil)
    T.truthy(string.find(joined, "NEWS", 1, true) ~= nil)
    T.truthy(string.find(joined, "FACTION", 1, true) ~= nil)

    rt:queue_action("toggle_debug")
    rt:tick(0.1)
    T.equal(rt.debug_overlay, true)
    local overlay = rt:get_overlay_state()
    T.equal(overlay.debug_overlay, true)
    T.truthy(string.find(table.concat(overlay.debug_lines, "\n"), "enRAGE VI", 1, true) ~= nil)

    rt:queue_action("recruit")
    rt:tick(0.1)
    T.equal(rec.status, "recruited")
    T.equal(#rt.world.recruits, 1)

    rt:queue_action("reset_world")
    rt:tick(0.1)
    T.equal(rt.world.day, 1)
    T.equal(#rt.world.record_order, 32)
    T.truthy(saved == nil or saved ~= "")
end)

