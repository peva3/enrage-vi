local T = require("vise_test")
local Data = require("evi_data")
local World = require("evi_world")
local Runtime = require("evi_runtime")
local Phone = require("evi_phone")

T.test("GRUDGE PULSE exposes signals, known faces and people stats", function()
    local w = World.new({ seed = 8311, day = 2 })
    local person = World.make_person(w, 91, { district_id = "vice_beach" })
    person.name = "Phone Face"
    local p = World.register_person(w, person, 2)
    World.greet_person(w, p.id, 2)
    World.greet_person(w, p.id, 2)
    local hooks = {
        load_saved_text = function() return nil end,
        save_text = function(_t) return true, nil end,
        get_player = function() return { ped = "player_ped_handle", x = 1000.0, y = -1000.0, z = 12.0, heading = 0.0 } end,
        get_hour = function() return 11 end,
        mission_active = function() return false end,
        nearest_ped = function() return nil end,
        nearby_peds = function() return {} end,
        prompt_on = function() return nil end,
        prompt_pressed = function() return false end,
        prompt_remove = function() end,
        show_hint = function() end,
        world_label = function() end,
    }
    local rt = Runtime.new({
        hooks = hooks,
        enable_menu = false,
        preloaded_world = w,
        poll_interval = 0.5,
        save_interval = 99.0,
        encounter_check_interval = 9999.0,
        initial_settle_seconds = 0.0,
    })
    rt:_signal("meet", "New face: Phone Face", "Greedy dock worker in Vice Beach", false)
    rt:_signal("greet", "Greeted Phone Face", "Neutral, standing 56", false)
    local pulse = Phone.pulse(rt)
    T.equal(pulse.stats.people, 1)
    T.equal(pulse.stats.strangers_nearby, 0)
    T.truthy(#pulse.people == 1)
    T.equal(pulse.people[1].name, "Phone Face")
    T.equal(pulse.people[1].disposition, "Neutral")
    T.truthy(#pulse.signals == 2)
    T.equal(pulse.signals[1].kind, "greet") -- newest first
    T.equal(pulse.signals[2].title, "New face: Phone Face")
    local ok, people = Phone.handle_call(rt, "grudge.people", {})
    T.equal(ok, true)
    T.truthy(people.people ~= nil and #people.people == 1)
    T.equal(people.people[1].name, "Phone Face")
    T.equal(people.people[1].district, "Vice Beach")

    local signal_backlog = rt.signals
    T.truthy(#signal_backlog == 2)
    -- The signals feed is capped so the phone snapshot stays small.
    for i = 1, Data.SIGNAL_MAX + 5 do
        rt:_signal("meet", "Face " .. i, "note", false)
    end
    T.equal(#rt.signals, Data.SIGNAL_MAX)
    T.equal(Phone.pulse(rt).signals[1].title, "Face " .. (Data.SIGNAL_MAX + 5))
end)
