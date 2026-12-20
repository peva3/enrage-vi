local T = require("vise_test")
local Data = require("evi_data")
local World = require("evi_world")
local Runtime = require("evi_runtime")

local function playerAt(x, y, z)
    return { ped = "player_ped_handle", x = x, y = y, z = z, heading = 0.0 }
end

T.test("companions spawn/dismiss, name tags draw and hide, and expanded actions work", function()
    local w = World.new({ seed = 55555, day = 1 })
    local fid = "vice_beach_crew"
    local f = w.factions[fid]
    local rec = w.records[f.roster[4][1]]
    rec.temper = "Drifter"
    rec.hate = 60
    -- Recruit the future companion into the world list first.
    local rec2 = w.records[f.roster[3][1]]
    rec2.temper = "Drifter"
    rec2.hate = 55
    local recruited, rerr = World.recruit_record(w, rec2.id, 1)
    T.truthy(recruited ~= nil)
    T.equal(rerr, nil)
    local alive = { ["nemesis_ped_0016"] = true, ["companion_ped_16"] = true }
    local labels = {}
    local hints = {}
    local companion_spawns = 0
    local hooks = {
        load_saved_text = function() return nil end,
        save_text = function(_text) return true, nil end,
        get_player = function() return playerAt(1000.0, -1000.0, 12.0) end,
        get_hour = function() return 21 end,
        mission_active = function() return false end,
        nearest_ped = function() return nil end,
        spawn_nemesis = function(_r, _player, cb)
            cb("nemesis_ped_0016", nil)
            return true
        end,
        ped_alive = function(h) return alive[h] == true end,
        ped_coords = function(_h) return { x = 1003.0, y = -1000.0, z = 12.0 } end,
        ped_health = function(_h) return 100 end,
        prompt_on = function(_h, _t) return nil end,
        prompt_pressed = function(_id) return false end,
        prompt_remove = function(_id) end,
        world_label = function(handle, text)
            labels[#labels + 1] = { handle = handle, text = text }
        end,
        show_hint = function(title, body)
            hints[#hints + 1] = { title = title, body = body }
        end,
        spawn_companion = function(r, _player, cb)
            companion_spawns += 1
            cb("companion_ped_16", nil)
            return true
        end,
    }
    local rt = Runtime.new({
        hooks = hooks,
        enable_menu = false,
        preloaded_world = w,
        poll_interval = 0.5,
        save_interval = 99.0,
        encounter_check_interval = 99.0,
    })
    rt:tick(0.5)
    T.equal(rt.current_hour, 21)

    -- Active encounter: in-world name tag is drawn for the nemesis.
    rt:queue_action("trigger_ambush")
    rt:tick(0.5)
    T.equal(#labels >= 1, true)
    local found_tag = false
    for _, l in ipairs(labels) do
        if l.handle == "nemesis_ped_0016" and string.find(l.text, rec.name, 1, true) ~= nil then
            found_tag = true
        end
    end
    T.truthy(found_tag)
    local count_before = #labels

    -- Name tags off: no more labels.
    rt:queue_action("toggle_name_tags")
    rt:tick(0.1)
    T.equal(rt.name_tags_enabled, false)
    rt:tick(0.1)
    T.equal(#labels, count_before)
    rt:queue_action("toggle_name_tags")
    rt:tick(0.1)
    T.equal(rt.name_tags_enabled, true)

    -- Call the recruit as a companion.
    rt:queue_action("call_recruit")
    rt:tick(0.1)
    T.equal(companion_spawns, 1)
    T.truthy(rt.companions[rec2.id] ~= nil)
    T.equal(rt.companions[rec2.id].handle, "companion_ped_16")
    T.truthy(string.find(table.concat(rt.logs, "\n"), "companion spawned", 1, true) ~= nil)

    -- Companion goes down: removed on the next poll.
    alive["companion_ped_16"] = false
    rt:tick(0.5)
    T.equal(rt.companions[rec2.id], nil)
    T.truthy(string.find(table.concat(rt.logs, "\n"), "companion down", 1, true) ~= nil)

    -- Call again then dismiss.
    rt:queue_action("call_recruit")
    rt:tick(0.1)
    T.truthy(rt.companions[rec2.id] ~= nil)
    rt:queue_action("dismiss_companions")
    rt:tick(0.1)
    T.equal(next(rt.companions), nil)
    T.equal(companion_spawns, 2)

    -- Expanded actions: mask, x-ray, locate routine, hit local gang hideout.
    rt:queue_action("toggle_mask")
    rt:tick(0.1)
    T.equal(rt.world.masked, true)
    rt:queue_action("show_xray")
    rt:tick(0.1)
    rt:queue_action("locate")
    rt:tick(0.1)
    local hideout = World.hideout_for_district(rt.world, "vice_beach")
    T.truthy(hideout ~= nil)
    local hp_before = hideout.product
    rt:queue_action("hit_operation")
    rt:tick(0.1)
    T.equal(hideout.last_hit_day, rt.world.day)
    T.truthy(hideout.product <= hp_before)
    local joined = table.concat(rt.logs, "\n")
    T.truthy(string.find(joined, "XRAY ", 1, true) ~= nil)
    T.truthy(string.find(joined, "ROUTINE ", 1, true) ~= nil)
    T.truthy(string.find(joined, "HIT ", 1, true) ~= nil)
    T.truthy(#hints >= 1)
    T.truthy(string.find(joined, "mask: true", 1, true) ~= nil)

    -- Overlay state exposes the new debug lines and reader panels.
    local overlay = rt:get_overlay_state()
    local dbg = table.concat(overlay.debug_lines, "\n")
    T.truthy(string.find(dbg, "Mask: ON", 1, true) ~= nil)
    T.truthy(overlay.panel ~= nil)
    rt:queue_action("show_hierarchy")
    rt:tick(0.1)
    T.truthy(rt.panel ~= nil and string.find(rt.panel.title, "HIERARCHY", 1, true) ~= nil)
    T.truthy(#rt.panel.lines >= 40)
    rt:queue_action("show_newspaper")
    rt:tick(0.1)
    T.truthy(rt.panel ~= nil and string.find(rt.panel.title, "VICE BEACH POST", 1, true) ~= nil)
    overlay = rt:get_overlay_state()
    T.truthy(overlay.panel ~= nil and #overlay.panel.lines >= 2)
end)

T.test("pending companion spawns block double calls and are invalidated by cleanup", function()
    local w = World.new({ seed = 16384, day = 1 })
    local fid = "vice_beach_crew"
    local f = w.factions[fid]
    local rec = w.records[f.roster[3][1]]
    rec.temper = "Drifter"
    World.recruit_record(w, rec.id, 1)
    local pending = {}
    local state = { busy = false, spawns = 0 }
    local hooks = {
        load_saved_text = function() return nil end,
        save_text = function(_text) return true, nil end,
        get_player = function() return playerAt(1000.0, -1000.0, 12.0) end,
        get_hour = function() return 9 end,
        mission_active = function() return false end,
        game_busy = function()
            if state.busy then return true, "cutscene" end
            return false, nil
        end,
        pressed_debug = function() return false end,
        nearest_ped = function() return nil end,
        spawn_companion = function(_r, _player, cb)
            state.spawns += 1
            pending[#pending + 1] = cb
            return true
        end,
        show_hint = function() end,
        world_label = function() end,
        prompt_on = function() return nil end,
        prompt_pressed = function() return false end,
        prompt_remove = function() end,
    }
    local rt = Runtime.new({
        hooks = hooks,
        enable_menu = false,
        preloaded_world = w,
        poll_interval = 0.5,
        save_interval = 99.0,
        encounter_check_interval = 999.0,
    })
    rt:tick(0.1)
    rt:queue_action("call_recruit")
    rt:tick(0.1)
    T.equal(state.spawns, 1)
    T.equal(#pending, 1)
    T.truthy(rt.companion_pending[rec.id] == true)
    T.equal(rt.companions[rec.id], nil)

    -- A second call while the first spawn is still pending must not spawn twice.
    rt:queue_action("call_recruit")
    rt:tick(0.1)
    T.equal(state.spawns, 1)

    -- Busy pause cleans up and invalidates the in-flight callback.
    state.busy = true
    rt:tick(0.5)
    T.equal(next(rt.companion_pending), nil)
    pending[1]("stale_companion_16", nil)
    T.equal(rt.companions[rec.id], nil)

    -- After clearing and settling, a fresh call works normally.
    state.busy = false
    for _ = 1, 8 do
        rt:tick(0.5)
    end
    rt:queue_action("call_recruit")
    rt:tick(0.1)
    T.equal(state.spawns, 2)
    T.equal(#pending, 2)
    pending[2]("fresh_companion_16", nil)
    T.truthy(rt.companions[rec.id] ~= nil)
    T.equal(rt.companions[rec.id].handle, "fresh_companion_16")
    T.equal(next(rt.companion_pending), nil)
end)
