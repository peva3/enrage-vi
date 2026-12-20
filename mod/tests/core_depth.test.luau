local T = require("vise_test")
local Data = require("evi_data")
local World = require("evi_world")
local Presenter = require("evi_presenter")

local function freshWorld(seed)
    return World.new({ seed = seed or 8080, day = 1 })
end

T.test("needs, stress and goals are generated, change with deeds and are revealed by interrogation", function()
    local w = freshWorld(1001)
    local rec = w.records[w.record_order[1]]
    rec.temper = "Drifter"
    rec.hate = 0
    rec.stress = 10
    T.truthy(type(rec.need) == "string" and #rec.need > 0)
    T.truthy(type(rec.goal) == "string" and #rec.goal > 0)
    local ev = World.apply_deed(w, { kind = "assault", target_id = rec.id, day = 1 })
    T.truthy(ev ~= nil)
    T.equal(rec.stress, 15) -- 10 + floor(10 * 0.5)
    World.apply_deed(w, { kind = "assault", target_id = rec.id, day = 1 })
    T.equal(rec.stress, 20)
    World.apply_deed(w, { kind = "kindness", target_id = rec.id, day = 1 })
    T.equal(rec.stress, 15)
    local res = World.interrogate(w, rec.id, "need", 1)
    T.truthy(res ~= nil)
    T.truthy(string.find(res.text, rec.need, 1, true) ~= nil)
    T.truthy(string.find(res.text, rec.goal, 1, true) ~= nil)
    T.truthy(string.find(res.text, "Stress:", 1, true) ~= nil)
    local lines = Presenter.record_lines(rec, w, 12)
    local joined = table.concat(lines, "\n")
    T.truthy(string.find(joined, "Needs: " .. rec.need, 1, true) ~= nil)
    T.truthy(string.find(joined, "Goal: " .. rec.goal, 1, true) ~= nil)
end)

T.test("street memorials, crew war declarations, turf and agendas run through the world", function()
    local w = freshWorld(2002)
    -- Agendas exist for all factions and appear in presenter output.
    local seen = {}
    for _, fid in ipairs(w.faction_order) do
        local a = w.factions[fid].agenda
        T.truthy(table.find(Data.AGENDAS, a) ~= nil, "agenda valid")
        seen[a] = true
    end
    T.truthy(next(seen) ~= nil)
    local hier = table.concat(Presenter.hierarchy_lines(w), "\n")
    T.truthy(string.find(hier, "agenda ", 1, true) ~= nil)
    T.truthy(string.find(hier, "turf 1/8", 1, true) ~= nil)
    T.truthy(string.find(hier, "product ", 1, true) ~= nil)

    -- Declaring war updates relations, chronicle and news.
    local a, b = "vice_beach_crew", "sunset_cartel"
    T.equal(World.faction_at_war(w, a, b), true)
    local c = "ambrosia_riders"
    T.equal(World.faction_at_war(w, a, c), false)
    local war = World.declare_war(w, a, c, 2)
    T.truthy(war ~= nil and war.type == "war_declared")
    T.equal(World.faction_at_war(w, a, c), true)
    T.equal(w.factions[a].relations[c], -75)
    local has_decl = false
    for _, q in ipairs(w.news_queue) do
        if string.find(q.headline, "declares war", 1, true) ~= nil then
            has_decl = true
        end
    end
    T.truthy(has_decl)

    -- Killing a crew member schedules a street memorial for the next day.
    local victim = World.faction_leader(w, "little_haiti_syndicate")
    local memorials_before = #w.memorials
    World.kill_record(w, victim.id, "player", 3)
    T.equal(#w.memorials, memorials_before + 1)
    local memorial = w.memorials[#w.memorials]
    T.equal(memorial.record_id, victim.id)
    T.equal(memorial.day, 4)
    T.equal(memorial.done, false)
    local events = World.advance_day(w, 4)
    T.equal(memorial.done, true)
    local has_memorial_event = false
    for _, ev in ipairs(events) do
        if ev.type == "memorial" and ev.record_name == victim.name then
            has_memorial_event = true
        end
    end
    T.truthy(has_memorial_event)
    local has_vigil = false
    for _, c_event in ipairs(w.chronicle) do
        if c_event.kind == "memorial" and string.find(c_event.text, victim.name, 1, true) ~= nil then
            T.truthy(string.find(c_event.text, "candlelight memorial", 1, true) ~= nil)
            has_vigil = true
        end
    end
    T.truthy(has_vigil)
    local paper = w.newspapers[memorial.district_id]
    local paper_text = table.concat({ paper.articles[1].headline, paper.articles[1].text }, " ")
    T.truthy(string.find(paper_text, victim.name, 1, true) ~= nil)
    T.truthy(string.find(paper_text, "Street memorial honors", 1, true) ~= nil)

    -- Seizing a hideout changes turf counts.
    local hideout = World.hideout_for_faction(w, a)
    local before_a = World.faction_territory(w, a)
    local before_c = World.faction_territory(w, c)
    local cap = World.capture_hideout(w, hideout.id, c, 5)
    T.truthy(cap ~= nil)
    T.equal(World.faction_territory(w, a), before_a - 1)
    T.equal(World.faction_territory(w, c), before_c + 1)
end)

T.test("encounter squads scale with hate tier and draw living allies from the faction", function()
    local w = freshWorld(3003)
    local fid = "vice_beach_crew"
    local f = w.factions[fid]
    local rec = w.records[f.roster[4][1]] -- Soldier
    rec.temper = "Drifter"
    -- Resentful: no allies.
    rec.hate = 30
    local e1 = World.begin_encounter(w, rec.id, 1)
    T.truthy(e1 ~= nil)
    T.equal(#e1.ally_ids, 0)
    World.cancel_encounter(w)
    -- Vengeful: one ally from the same faction, not the target.
    rec.hate = 55
    local e2 = World.begin_encounter(w, rec.id, 1)
    T.truthy(e2 ~= nil)
    T.equal(#e2.ally_ids, 1)
    local a1 = w.records[e2.ally_ids[1]]
    T.truthy(a1 ~= nil and a1.status == "alive" and a1.faction_id == fid and a1.id ~= rec.id)
    World.cancel_encounter(w)
    -- Murderous: two allies.
    rec.hate = 85
    local e3 = World.begin_encounter(w, rec.id, 1)
    T.truthy(e3 ~= nil)
    T.equal(#e3.ally_ids, 2)
    for _, aid in ipairs(e3.ally_ids) do
        local ally = w.records[aid]
        T.truthy(ally ~= nil and ally.status == "alive" and ally.faction_id == fid and ally.id ~= rec.id)
    end
    -- Player killing the target does not kill the allies; cleanup is runtime-side.
    World.resolve_encounter(w, "killed", 1)
    T.equal(rec.status, "dead")
    T.equal(w.active_encounter, nil)
end)
