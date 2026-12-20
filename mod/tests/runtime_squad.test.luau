local T = require("vise_test")
local World = require("evi_world")
local Runtime = require("evi_runtime")
local Speech = require("evi_speech")

local function playerAt(x, y, z)
    return { ped = "player_ped_handle", x = x, y = y, z = z, heading = 0.0 }
end

T.test("runtime spawns encounter squad allies and speaks on each spawned member", function()
    local w = World.new({ seed = 9090, day = 1 })
    local fid = "vice_beach_crew"
    local rec = w.records[w.factions[fid].roster[4][1]]
    rec.temper = "Drifter"
    rec.hate = 85 -- Murderous -> 2 allies
    local ally_calls = {}
    local speech_calls = {}
    local hints = {}
    local main_alive = true
    local hooks = {
        load_saved_text = function() return nil end,
        save_text = function(_text) return true, nil end,
        get_player = function() return playerAt(1000.0, -1000.0, 12.0) end,
        get_hour = function() return 10 end,
        mission_active = function() return false end,
        nearest_ped = function() return nil end,
        spawn_nemesis = function(_r, _player, cb)
            cb("nemesis_ped_0016", nil)
            return true
        end,
        spawn_ally = function(main_rec, ally, _player, cb)
            ally_calls[#ally_calls + 1] = { main = main_rec.id, ally = ally.id }
            cb(string.format("ally_ped_%07d", #ally_calls), nil)
        end,
        ped_alive = function(h)
            if h == "nemesis_ped_0016" then
                return main_alive
            end
            return true
        end,
        ped_coords = function(_h) return { x = 1002.0, y = -1000.0, z = 12.0 } end,
        ped_health = function(_h) return 100 end,
        prompt_on = function(_h, _t) return nil end,
        prompt_pressed = function(_id) return false end,
        prompt_remove = function(_id) end,
        play_speech = function(ped, context_hash, force_id)
            speech_calls[#speech_calls + 1] = { ped = ped, context = context_hash, force_id = force_id }
            return true
        end,
        show_hint = function(title, body)
            hints[#hints + 1] = { title = title, body = body }
        end,
        world_label = function(_h, _t) end,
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
    rt:queue_action("trigger_ambush")
    rt:tick(0.5)
    local active = rt.world.active_encounter
    T.truthy(active ~= nil)
    T.equal(#active.ally_ids, 2)
    T.equal(#ally_calls, 2)
    T.equal(ally_calls[1].main, rec.id)
    T.equal(ally_calls[1].ally, active.ally_ids[1])
    T.equal(ally_calls[2].ally, active.ally_ids[2])
    T.truthy(next(rt.encounter_ally_handles) ~= nil)
    T.equal(rt.encounter_ally_handles[active.ally_ids[1]], "ally_ped_0000001")
    T.equal(rt.encounter_ally_handles[active.ally_ids[2]], "ally_ped_0000002")
    -- Main nemesis and both allies each played the ambush taunt context.
    T.equal(#speech_calls, 3)
    T.equal(speech_calls[1].ped, "nemesis_ped_0016")
    T.equal(speech_calls[2].ped, "ally_ped_0000001")
    T.equal(speech_calls[3].ped, "ally_ped_0000002")
    for _, call in ipairs(speech_calls) do
        T.equal(call.context, Speech.CONTEXTS.taunt)
    end
    local joined = table.concat(rt.logs, "\n")
    T.equal(select(2, string.gsub(joined, "encounter ally spawned", "")) >= 2, true)
    local overlay = rt:get_overlay_state()
    T.truthy(string.find(table.concat(overlay.debug_lines, "\n"), "squad 3", 1, true) ~= nil)
    T.truthy(#hints >= 1)

    -- Main nemesis dies: encounter resolves, squad handles and active encounter clear.
    main_alive = false
    rt:tick(0.5)
    T.equal(rt.world.active_encounter, nil)
    T.equal(rt.encounter_handle, nil)
    T.equal(next(rt.encounter_ally_handles), nil)
    T.equal(rec.status, "dead")
    T.equal(rt.world.stats.encounters_resolved, 1)
end)
