local T = require("vise_test")
local Data = require("evi_data")
local World = require("evi_world")
local Presenter = require("evi_presenter")

local function freshWorld(seed)
    return World.new({ seed = seed or 424242, day = 1 })
end

local function registerNamed(w, name, seed, opts)
    local o = opts or {}
    local person = World.make_person(w, seed or 11, { district_id = o.district_id or "vice_beach", taken_names = { [name] = true } })
    person.name = name
    if o.temper ~= nil then
        person.temper = o.temper
    end
    return World.register_person(w, person, o.day or w.day)
end

T.test("make_person builds unique street identities without touching world state", function()
    local w = freshWorld(7001)
    local rng_before = w.rng_state
    local a = World.make_person(w, 101, { district_id = "vice_beach" })
    local b = World.make_person(w, 101, { district_id = "vice_beach", taken_names = { [a.name] = true } })
    T.equal(a.id, nil)
    T.truthy(type(a.name) == "string" and string.find(a.name, " ") ~= nil)
    T.truthy(a.name ~= b.name)
    T.truthy(table.find(Data.TEMPER_ORDER, a.temper) ~= nil)
    T.equal(#a.traits, 2)
    T.equal(a.district_id, "vice_beach")
    T.equal(a.standing, Data.PERSON_STANDING_NEUTRAL)
    T.equal(a.met, 0)
    T.equal(World.people_count(w), 0)
    T.equal(w.rng_state, rng_before)
    T.equal(World.person_known(a), false)
end)

T.test("greetings and antagonizing move standing, disposition and known status", function()
    local w = freshWorld(7002)
    local p = registerNamed(w, "Rosa Solano", 5)
    T.truthy(type(p.id) == "string" and string.sub(p.id, 1, 1) == "p")
    T.equal(World.people_count(w), 1)
    T.equal(World.person_disposition(p), "Neutral")

    local g1 = World.greet_person(w, p.id, 1)
    T.equal(g1.type, "greet")
    T.equal(g1.standing, 48)
    T.equal(g1.met, 1)
    T.truthy(string.find(Presenter.toast_for_event(g1, w), "Greeted Rosa Solano", 1, true) ~= nil)
    World.greet_person(w, p.id, 1)
    local g3 = World.greet_person(w, p.id, 1)
    T.equal(g3.standing, 64)
    T.equal(g3.known, true)
    T.equal(g3.disposition, "Warm")
    T.equal(World.person_known(p), true)
    -- Known faces get a richer floating nameplate.
    local label = Presenter.person_label(p, w)
    T.truthy(string.find(label, "Rosa Solano", 1, true) ~= nil)
    T.truthy(string.find(label, "Warm", 1, true) ~= nil)

    local a1 = World.antagonize_person(w, p.id, 1)
    T.equal(a1.type, "antagonize")
    T.equal(a1.standing, 46)
    T.equal(a1.hostile, false)
    local a2 = World.antagonize_person(w, p.id, 1)
    T.equal(a2.standing, 28)
    local a3 = World.antagonize_person(w, p.id, 1)
    T.equal(a3.standing, 10)
    T.equal(a3.hostile, true)
    T.equal(a3.disposition, "Hostile")
    local chron = {}
    for _, c in ipairs(w.chronicle) do
        chron[#chron + 1] = c.text
    end
    local joined = table.concat(chron, "\n")
    T.truthy(string.find(Presenter.toast_for_event(a3, w), "Antagonized Rosa Solano", 1, true) ~= nil)
    T.truthy(string.find(joined, "will not forget", 1, true) ~= nil)
end)

T.test("people registry stays separate from the ambient nemesis cap and prunes cleanly", function()
    local w = freshWorld(7003)
    for i = 1, Data.MAX_PEOPLE do
        local p = registerNamed(w, "Local " .. i, 100 + i)
        World.greet_person(w, p.id, 1)
    end
    T.equal(World.people_count(w), Data.MAX_PEOPLE)
    T.equal(World.alive_count(w), 32) -- registry does not create nemesis records
    local extra = registerNamed(w, "One Too Many", 999)
    T.truthy(extra ~= nil)
    T.equal(World.people_count(w), Data.MAX_PEOPLE)
    -- The newest face is kept; one of the least-met old faces was forgotten.
    T.truthy(w.people[extra.id] ~= nil)
end)

T.test("hostile known faces promote into nemesis records with the same identity", function()
    local w = freshWorld(7004)
    local p = registerNamed(w, "Dante Cruz", 21, { temper = "Hothead" })
    local name = p.name
    local temper = p.temper
    local trade = p.trade
    World.antagonize_person(w, p.id, 1)
    World.antagonize_person(w, p.id, 1)
    T.equal(World.person_disposition(p), "Hostile")
    local rec = World.promote_person(w, p.id, { day = 1, quiet = true })
    T.truthy(rec ~= nil)
    T.equal(rec.id, p.linked_record_id)
    T.equal(rec.source, "ambient")
    T.equal(rec.name, name)
    T.equal(rec.temper, temper)
    T.equal(rec.trade, trade)
    T.equal(rec.district_id, "vice_beach")
    T.equal(#p.traits, 2)
    T.equal(rec.traits[1], p.traits[1])
    -- Promoting the same person again reuses the living record.
    local again = World.promote_person(w, p.id, { day = 2, quiet = true })
    T.equal(again.id, rec.id)
    local records_before = #w.record_order
    T.equal(records_before, 33)
    -- Decoded people have no lore tables; promotion regenerates them.
    p.family = nil
    p.backstory = nil
    p.linked_record_id = nil
    local rec2 = World.promote_person(w, p.id, { day = 2, quiet = true })
    T.truthy(rec2 ~= nil)
    T.equal(rec2.name, name)
    T.truthy(type(rec2.family) == "string" and #rec2.family > 0)
    T.truthy(type(rec2.backstory) == "table" and #rec2.backstory >= 1)
end)

T.test("street responses follow temper and standing, and witnesses spread hate", function()
    local w = freshWorld(7005)
    local coward = registerNamed(w, "Cowardly Carl", 31, { temper = "Coward" })
    local hot = registerNamed(w, "Hotheaded Hana", 32, { temper = "Hothead" })
    local greedy = registerNamed(w, "Greedy Gus", 33, { temper = "Greedy" })
    local drifter = registerNamed(w, "Drifter Dee", 34, { temper = "Drifter" })
    T.equal(World.street_response(w, drifter).kind, "none")
    World.antagonize_person(w, coward.id, 1)
    World.antagonize_person(w, hot.id, 1)
    World.antagonize_person(w, greedy.id, 1)
    World.antagonize_person(w, drifter.id, 1)
    T.equal(World.street_response(w, coward).kind, "walk_away")
    T.equal(World.street_response(w, hot).kind, "square_up")
    T.equal(World.street_response(w, greedy).kind, "demand_payoff")
    T.equal(World.street_response(w, drifter).kind, "talk_back")
    World.antagonize_person(w, hot.id, 1)
    T.equal(World.street_response(w, hot).kind, "call_backup")
    T.truthy(string.find(World.street_response(w, hot).text, "crew", 1, true) ~= nil)

    -- A witness who is linked to a nemesis record passes hate to that record.
    local linked_person = registerNamed(w, "Watchful Wanda", 35, { temper = "Drifter" })
    World.antagonize_person(w, linked_person.id, 1)
    World.antagonize_person(w, linked_person.id, 1)
    local rec = World.promote_person(w, linked_person.id, { day = 1, quiet = true })
    rec.temper = "Drifter"
    rec.hate = 0
    local plain = registerNamed(w, "Plain Pete", 36)
    local before_plain = plain.standing
    local spread = World.witness_deed(w, "assault", "Some Target", { linked_person.id, plain.id }, 1)
    T.equal(spread.type, "witness_spread")
    T.equal(spread.count, 2)
    T.equal(#spread.witnesses, 2)
    T.equal(plain.standing, before_plain - Data.WITNESS_STANDING)
    T.equal(linked_person.standing, Data.PERSON_STANDING_MIN) -- already hostile, clamps at 0
    T.truthy(rec.hate > 0)
    T.truthy(#spread.record_events == 1)
    T.truthy(string.find(Presenter.toast_for_event(spread, w), "2 witnesses", 1, true) ~= nil)
end)

T.test("forget_people drops untouched strangers after the memory window and keeps known faces", function()
    local w = freshWorld(7006)
    local stranger = registerNamed(w, "Passing Stranger", 41, { day = 1 })
    local known = registerNamed(w, "Known Neighbour", 42, { day = 1 })
    World.greet_person(w, known.id, 1)
    local linked = registerNamed(w, "Linked Face", 43, { day = 1 })
    linked.linked_record_id = w.record_order[1]
    T.equal(World.forget_people(w, 1 + Data.PEOPLE_FORGET_DAYS - 1), 0)
    T.equal(World.people_count(w), 3)
    local removed = World.forget_people(w, 1 + Data.PEOPLE_FORGET_DAYS)
    T.equal(removed, 1)
    T.equal(w.people[stranger.id], nil)
    T.truthy(w.people[known.id] ~= nil)
    T.truthy(w.people[linked.id] ~= nil)
end)

T.test("routine presence and hideout proximity follow district anchors", function()
    local w = freshWorld(7007)
    local local_face = registerNamed(w, "Homebody Hana", 51, { district_id = "vice_beach" })
    World.greet_person(w, local_face.id, 1)
    local away = registerNamed(w, "Downtown Dan", 52, { district_id = "downtown" })
    World.greet_person(w, away.id, 1)
    local present = World.people_present(w, "vice_beach", 10)
    T.equal(#present, 1)
    T.equal(present[1].name, "Homebody Hana")
    T.equal(present[1].district_id, "vice_beach")
    T.truthy(type(present[1].spot) == "string" and #present[1].spot > 0)
    T.equal(#World.people_present(w, "vice_beach", 20), 1)
    T.equal(#World.people_present(w, "downtown", 10), 1)

    local prox = World.hideout_proximity(w, "vice_beach", 1000.0, -1000.0)
    T.truthy(prox ~= nil)
    T.equal(prox.in_range, true)
    T.equal(prox.hideout.faction_id, "vice_beach_crew")
    T.equal(World.hideout_proximity(w, "vice_beach", 1100.0, -1000.0).in_range, false)
    T.equal(World.hideout_proximity(w, "nowhere", 0.0, 0.0), nil)
end)
