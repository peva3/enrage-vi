local T = require("vise_test")
local World = require("evi_world")
local Runtime = require("evi_runtime")
local Phone = require("evi_phone")

local function playerAt(x, y, z)
    return { ped = "player_ped_handle", x = x, y = y, z = z, heading = 0.0 }
end

T.test("phone queues calls, replies on poll, and runs queued actions on the script tick", function()
    local w = World.new({ seed = 8181, day = 1 })
    local fid = "vice_beach_crew"
    local rec = w.records[w.factions[fid].roster[4][1]]
    rec.temper = "Drifter"
    rec.hate = 35
    local spawned = 0
    local hints = {}
    local tick_replies = {}
    local hooks = {
        phone_emit = function(reply) tick_replies[#tick_replies + 1] = reply end,
        load_saved_text = function() return nil end,
        save_text = function(_text) return true, nil end,
        get_player = function() return playerAt(1000.0, -1000.0, 12.0) end,
        get_hour = function() return 10 end,
        mission_active = function() return false end,
        nearest_ped = function() return nil end,
        spawn_nemesis = function(_r, _player, cb)
            spawned += 1
            cb("nemesis_ped_0016", nil)
            return true
        end,
        spawn_ally = function(_main, _ally, _player, cb)
            cb("ally_ped_0000001", nil)
            return true
        end,
        ped_alive = function(_h) return true end,
        ped_coords = function(_h) return { x = 1002.0, y = -1000.0, z = 12.0 } end,
        ped_health = function(_h) return 100 end,
        prompt_on = function(_h, _t) return nil end,
        prompt_pressed = function(_id) return false end,
        prompt_remove = function(_id) end,
        show_hint = function(t, b) hints[#hints + 1] = { title = t, body = b } end,
        world_label = function(_h, _t) end,
    }
    local rt = Runtime.new({
        hooks = hooks,
        enable_menu = false,
        preloaded_world = w,
        poll_interval = 0.5,
        save_interval = 99.0,
        encounter_check_interval = 9999.0,
    })
    rt:tick(0.5)

    -- Receive ignores calls while detached and calls for other apps.
    Phone.receive(rt, { id = 1, app = "grudge", fn = "grudge.pulse", args = {} })
    T.equal(#rt.phone_inbox, 0)
    rt.phone_attached = true
    Phone.receive(rt, { id = 2, app = "other", fn = "grudge.pulse", args = {} })
    Phone.receive(rt, { id = 3, app = "grudge", fn = "other.fn", args = {} })
    T.equal(#rt.phone_inbox, 0)

    -- Poll drains calls with a reply per request; injectable emit is used offline.
    Phone.receive(rt, { id = 7, app = "grudge", fn = "grudge.pulse", args = {} })
    local replies = {}
    local sent = Phone.poll(rt, function(reply) replies[#replies + 1] = reply end)
    T.equal(sent, 1)
    T.equal(replies[1].id, 7)
    T.equal(replies[1].ok, true)
    T.equal(replies[1].v.day, 1)
    T.equal(replies[1].v.district_id, "vice_beach")

    -- Unknown function becomes an error reply, not a crash.
    Phone.receive(rt, { id = 8, app = "grudge", fn = "grudge.nope", args = {} })
    local replies2 = {}
    Phone.poll(rt, function(reply) replies2[#replies2 + 1] = reply end)
    T.equal(replies2[1].id, 8)
    T.equal(replies2[1].ok, false)
    T.truthy(string.find(tostring(replies2[1].v), "unknown function", 1, true) ~= nil)

    -- trigger_ambush is queued during poll, then processed by the same tick.
    Phone.receive(rt, { id = 9, app = "grudge", fn = "grudge.action", args = { { action = "trigger_ambush" } } })
    rt:tick(0.5)
    T.equal(#tick_replies, 1)
    T.equal(tick_replies[1].id, 9)
    T.equal(tick_replies[1].ok, true)
    T.truthy(rt.world.active_encounter ~= nil)
    T.equal(spawned, 1)
    local pulse = Phone.pulse(rt)
    T.equal(pulse.encounter_active, true)
    T.equal(pulse.active_encounter.record_id, rec.id)
    T.truthy(pulse.active_encounter.squad >= 1)

    -- reset_world also runs from the tick queue and clears the active encounter.
    Phone.receive(rt, { id = 10, app = "grudge", fn = "grudge.action", args = { { action = "reset_world" } } })
    rt:tick(0.5)
    T.equal(#tick_replies, 2)
    T.equal(tick_replies[2].id, 10)
    T.equal(tick_replies[2].ok, true)
    T.equal(rt.world.day, 1)
    T.equal(rt.world.active_encounter, nil)
    T.equal(#rt.world.record_order, 32)

    Phone.detach(rt)
    T.equal(rt.phone_attached, false)
    T.equal(#rt.phone_inbox, 0)
end)
