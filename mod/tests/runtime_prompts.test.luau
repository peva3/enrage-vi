local T = require("vise_test")
local Data = require("evi_data")
local World = require("evi_world")
local Runtime = require("evi_runtime")

local function playerAt(x, y, z)
    return { ped = "player_ped_handle", x = x, y = y, z = z, heading = 0.0 }
end

T.test("native prompts cycle interrogation questions and spare-recruit a weakened nemesis", function()
    local w = World.new({ seed = 31337, day = 1 })
    local fid = "vice_beach_crew"
    local rec = w.records[w.factions[fid].roster[4][1]]
    rec.temper = "Drifter"
    rec.hate = 55
    local health = 100
    local hints = {}
    local prompt_state = { active = nil, next_id = 1, press = false }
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
        encounter_standoff_seconds = 0,
    })
    rt:tick(0.5)
    rt:queue_action("trigger_ambush")
    rt:tick(0.5)
    T.truthy(rt.world.active_encounter ~= nil)
    T.truthy(prompt_state.active ~= nil)
    T.equal(prompt_state.active.handle, "nemesis_ped_0016")
    T.equal(prompt_state.active.text, "INTERROGATE " .. string.upper(rec.name))
    T.truthy(rt.prompt ~= nil and rt.prompt.kind == "interrogate")

    -- First press asks where the leader is.
    prompt_state.press = true
    rt:tick(0.1)
    prompt_state.press = false
    local joined = table.concat(rt.logs, "\n")
    T.truthy(string.find(joined, "INTERROGATION " .. rec.name .. " [leader]", 1, true) ~= nil)
    T.truthy(#hints >= 1)
    -- Second press cycles to the stash question.
    prompt_state.press = true
    rt:tick(0.1)
    prompt_state.press = false
    joined = table.concat(rt.logs, "\n")
    T.truthy(string.find(joined, "[stash]", 1, true) ~= nil)
    -- Still one active encounter and the prompt is unchanged.
    T.truthy(rt.world.active_encounter ~= nil)
    T.equal(prompt_state.active.text, "INTERROGATE " .. string.upper(rec.name))

    -- Weaken the nemesis: the prompt turns into SPARE & RECRUIT.
    health = 30
    rt:tick(0.1)
    T.truthy(rt.prompt ~= nil and rt.prompt.kind == "spare")
    T.equal(prompt_state.active.text, "SPARE & RECRUIT " .. string.upper(rec.name))
    prompt_state.press = true
    rt:tick(0.1)
    prompt_state.press = false
    T.equal(rec.status, "recruited")
    T.equal(rt.world.active_encounter, nil)
    T.equal(rt.prompt, nil)
    T.equal(prompt_state.active, nil)
    T.equal(#rt.world.recruits, 1)
    T.truthy(string.find(table.concat(rt.logs, "\n"), "spare prompt", 1, true) ~= nil)
    local has_recruit_hint = false
    for _, h in ipairs(hints) do
        if h.title == "RECRUITED" then
            has_recruit_hint = true
        end
    end
    T.truthy(has_recruit_hint)
end)
