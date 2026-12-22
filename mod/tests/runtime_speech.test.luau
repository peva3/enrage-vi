local T = require("vise_test")
local World = require("evi_world")
local Runtime = require("evi_runtime")
local Speech = require("evi_speech")

local function playerAt(x, y, z)
    return { ped = "player_ped_handle", x = x, y = y, z = z, heading = 0.0 }
end

T.test("runtime reuses ambient voice contexts for ambush, interrogation, spare, recruit, kindness and toggle", function()
    local w = World.new({ seed = 13579, day = 1 })
    local fid = "vice_beach_crew"
    local f = w.factions[fid]
    local rec = w.records[f.roster[4][1]]
    rec.temper = "Drifter"
    rec.hate = 55
    local other = w.records[f.roster[2][1]]
    other.temper = "Drifter"
    other.hate = 0
    local health = 100
    local speech_calls = {}
    local prompt_state = { active = nil, next_id = 1, press = false }
    local hooks = {
        load_saved_text = function() return nil end,
        save_text = function(_text) return true, nil end,
        get_player = function() return playerAt(1000.0, -1000.0, 12.0) end,
        get_hour = function() return 11 end,
        mission_active = function() return false end,
        nearest_ped = function() return nil end,
        spawn_nemesis = function(_r, _player, cb)
            cb("nemesis_ped_0016", nil)
            return true
        end,
        ped_alive = function(h) return h == "nemesis_ped_0016" end,
        ped_coords = function(_h) return { x = 1002.0, y = -1000.0, z = 12.0 } end,
        ped_health = function(_h) return health end,
        prompt_on = function(handle, text)
            local id = prompt_state.next_id
            prompt_state.next_id += 1
            prompt_state.active = { id = id, handle = handle, text = text }
            return id
        end,
        prompt_pressed = function(id)
            return prompt_state.press == true and prompt_state.active ~= nil and prompt_state.active.id == id
        end,
        prompt_remove = function(id)
            if prompt_state.active ~= nil and prompt_state.active.id == id then
                prompt_state.active = nil
            end
        end,
        play_speech = function(ped, context_hash, force_id)
            speech_calls[#speech_calls + 1] = { ped = ped, context = context_hash, force_id = force_id }
            return true
        end,
        show_hint = function(_t, _b) end,
        world_label = function(_h, _t) end,
    }
    local rt = Runtime.new({
        hooks = hooks,
        enable_menu = false,
        preloaded_world = w,
        poll_interval = 0.5,
        save_interval = 99.0,
        encounter_check_interval = 99.0,
        encounter_standoff_seconds = 0,
    })
    rt:tick(0.5)
    rt:queue_action("trigger_ambush")
    rt:tick(0.5)
    T.equal(#speech_calls, 1)
    T.equal(speech_calls[1].ped, "nemesis_ped_0016")
    T.equal(speech_calls[1].context, Speech.CONTEXTS.taunt)
    T.equal(speech_calls[1].force_id, Speech.FORCE_BASE + 1)
    T.equal(rt.last_speech.kind, "encounter_start")
    T.equal(rt.last_speech.context, "taunt")

    -- Interrogation prompt press plays a taunt context and still asks the question.
    prompt_state.press = true
    rt:tick(0.1)
    prompt_state.press = false
    T.equal(#speech_calls, 2)
    T.equal(speech_calls[2].context, Speech.CONTEXTS.taunt)
    T.truthy(string.find(table.concat(rt.logs, "\n"), "speech: interrogate -> taunt", 1, true) ~= nil)

    -- Weakened nemesis: spare & recruit plays thanks before cleanup.
    health = 30
    rt:tick(0.1)
    prompt_state.press = true
    rt:tick(0.1)
    prompt_state.press = false
    T.equal(rec.status, "recruited")
    T.equal(#speech_calls, 3)
    T.equal(speech_calls[3].ped, "nemesis_ped_0016")
    T.equal(speech_calls[3].context, Speech.CONTEXTS.thanks)

    -- Tracked victim: assault plays insult, kindness plays thanks.
    rt.tracked = { handle = "victim_ped_00016", record_id = other.id, assault_logged = false, kill_logged = false }
    rt:queue_action("simulate_assault")
    rt:tick(0.1)
    T.equal(#speech_calls, 4)
    T.equal(speech_calls[4].ped, "victim_ped_00016")
    T.equal(speech_calls[4].context, Speech.CONTEXTS.insult)
    rt:queue_action("simulate_kindness")
    rt:tick(0.1)
    T.equal(#speech_calls, 5)
    T.equal(speech_calls[5].ped, "victim_ped_00016")
    T.equal(speech_calls[5].context, Speech.CONTEXTS.thanks)

    -- Toggle speech off: no more calls; on again: calls resume.
    rt:queue_action("toggle_speech")
    rt:tick(0.1)
    T.equal(rt.speech_enabled, false)
    local played = rt:_speak("victim_ped_00016", "taunt")
    T.equal(played, false)
    T.equal(#speech_calls, 5)
    T.truthy(string.find(table.concat(rt.logs, "\n"), "speech enabled: false", 1, true) ~= nil)
    rt:queue_action("toggle_speech")
    rt:tick(0.1)
    T.equal(rt.speech_enabled, true)
    T.equal(rt:_speak("victim_ped_00016", "taunt"), true)
    T.equal(#speech_calls, 6)
    T.equal(speech_calls[6].context, Speech.CONTEXTS.taunt)
end)
