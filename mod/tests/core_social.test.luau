local T = require("vise_test")
local Data = require("evi_data")
local World = require("evi_world")
local Presenter = require("evi_presenter")

local function freshWorld(seed)
    return World.new({ seed = seed or 424242, day = 1 })
end

local function find_by_source(world, source, status)
    for _, id in ipairs(world.record_order) do
        local r = world.records[id]
        if r ~= nil and r.source == source and (status == nil or r.status == status) then
            return r
        end
    end
    return nil
end

T.test("ambient adoption creates a person with ties and respects the cap", function()
    local w = freshWorld(444)
    local rec = World.adopt_ambient(w, { model = "test_ambient_model", district_id = "vice_beach", day = 1 })
    T.truthy(rec ~= nil)
    T.equal(rec.source, "ambient")
    T.equal(rec.district_id, "vice_beach")
    T.equal(rec.faction_id, "vice_beach_crew")
    T.equal(rec.model, "test_ambient_model")
    T.equal(rec.status, "alive")
    T.truthy(#rec.relations >= 1, "ambient record has at least one tie")
    T.equal(w.records[rec.id], rec)
    local ambient = 0
    for _ = 1, Data.MAX_AMBIENT + 5 do
        World.adopt_ambient(w, { district_id = "downtown", day = 1 })
    end
    for _, r in pairs(w.records) do
        if r.source == "ambient" then
            ambient += 1
        end
    end
    T.equal(ambient, Data.MAX_AMBIENT)
    T.truthy(#w.record_order <= Data.MAX_RECORDS)
    T.truthy(World.alive_count(w) >= 32)
end)

T.test("killing a made man triggers succession, promotion, mourning and news", function()
    local w = freshWorld(555)
    local fid = "vice_beach_crew"
    local f = w.factions[fid]
    local leader = w.records[f.roster[1][1]]
    local underboss = w.records[f.roster[2][1]]
    local captain = w.records[f.roster[3][1]]
    -- Make the captain hate the player so the kin inheritance is visible.
    captain.hate = 60
    local soldier = w.records[f.roster[4][1]]
    World.add_relation(w, captain.id, soldier.id, "kin", 1.0)
    local before_soldier_hate = soldier.hate
    local death = World.kill_record(w, captain.id, "player", 3)
    T.truthy(death ~= nil)
    T.equal(captain.status, "dead")
    T.equal(captain.death_day, 3)
    T.equal(leader.id, f.roster[1][1])
    T.equal(underboss.id, f.roster[2][1])
    -- Top soldier was promoted to Captain; a fresh soldier was generated.
    T.equal(soldier.rank, 3)
    T.equal(f.roster[3][1], soldier.id)
    T.equal(#f.roster[4], 1)
    T.equal(#f.roster[1], 1)
    T.equal(#f.roster[2], 1)
    T.equal(w.stats.deaths, 1)
    T.truthy(w.stats.promotions >= 1)
    -- Soldier was kin and inherited part of the captain's grudge.
    T.truthy(soldier.hate > before_soldier_hate)
    -- Death is in the chronicle and queued for the newspaper.
    local has_obit, has_promo, has_news = false, false, false
    for _, c in ipairs(w.chronicle) do
        if c.kind == "death" and c.record_id == captain.id then has_obit = true end
        if c.kind == "promotion" and c.record_id == soldier.id then has_promo = true end
    end
    for _, q in ipairs(w.news_queue) do
        if string.find(q.headline, captain.name, 1, true) ~= nil then has_news = true end
    end
    T.truthy(has_obit)
    T.truthy(has_promo)
    T.truthy(has_news)

    -- Killing the leader promotes the underboss and keeps the hierarchy intact.
    local old_under = underboss
    World.kill_record(w, leader.id, "player", 4)
    T.equal(f.roster[1][1], old_under.id)
    T.equal(old_under.rank, 1)
    T.equal(#f.roster[2], 1)
    T.equal(#f.roster[3], 1)
    T.equal(#f.roster[4], 1)
end)

T.test("interrogation reveals leader, stash, plans and grudge", function()
    local w = freshWorld(666)
    local fid = "sunset_cartel"
    local f = w.factions[fid]
    local leader = w.records[f.roster[1][1]]
    local soldier = w.records[f.roster[4][1]]
    soldier.hate = 40
    World.apply_deed(w, { kind = "assault", target_id = soldier.id, day = 1 })
    local r1 = World.interrogate(w, soldier.id, "leader", 1)
    T.truthy(r1 ~= nil)
    T.truthy(string.find(r1.text, leader.name, 1, true) ~= nil)
    T.truthy(string.find(r1.text, "Sunset Cartel", 1, true) ~= nil)
    local r2 = World.interrogate(w, soldier.id, "stash", 1)
    T.truthy(string.find(r2.text, tostring(f.product), 1, true) ~= nil)
    T.truthy(string.find(r2.text, tostring(f.cash), 1, true) ~= nil)
    local r3 = World.interrogate(w, soldier.id, "plans", 1)
    T.truthy(type(r3.text) == "string" and #r3.text > 0)
    local r4 = World.interrogate(w, soldier.id, "grudge", 1)
    T.truthy(string.find(r4.text, "hate", 1, true) ~= nil or string.find(r4.text, "Hate", 1, true) ~= nil or string.find(r4.text, "Assaulted", 1, true) ~= nil)
    local bad, err = World.interrogate(w, soldier.id, "nonsense", 1)
    T.equal(bad, nil)
    T.equal(err, "unknown_question")
    T.truthy(soldier.interrogated)

    -- A malformed/edited save can carry an unknown faction or deed kind;
    -- interrogation must still answer instead of crashing.
    local original_faction = soldier.faction_id
    soldier.faction_id = "ghost_crew"
    local r5 = World.interrogate(w, soldier.id, "stash", 1)
    T.truthy(r5 ~= nil and #r5.text > 0)
    local r6 = World.interrogate(w, soldier.id, "plans", 1)
    T.truthy(r6 ~= nil and #r6.text > 0)
    local r7 = World.interrogate(w, soldier.id, "leader", 1)
    T.truthy(r7 ~= nil and #r7.text > 0)
    soldier.faction_id = original_faction
    soldier.deeds[#soldier.deeds + 1] = { kind = "mystery", day = 1, delta = 1 }
    local r8 = World.interrogate(w, soldier.id, "grudge", 1)
    T.truthy(r8 ~= nil and string.find(r8.text, "mystery", 1, true) ~= nil)
end)

T.test("messages can make peace, threaten or pay off a nemesis", function()
    local w = freshWorld(777)
    local r = w.records[w.record_order[1]]
    r.temper = "Drifter"
    r.hate = 80
    local peace = World.send_message(w, r.id, "peace", 5)
    T.truthy(peace ~= nil)
    T.truthy(r.hate < 25)
    T.equal(r.truce_until_day, 8)
    -- During a truce the record is not eligible for an encounter.
    T.equal(World.encounter_eligible(w, r, { day = 6, district_id = r.district_id }), false)
    local before = r.hate
    World.send_message(w, r.id, "threaten", 6)
    T.truthy(r.hate > before)
    T.equal(r.truce_until_day, 0)
    r.hate = 60
    local pay = World.send_message(w, r.id, "payoff", 7)
    T.truthy(pay ~= nil)
    T.equal(r.paid_off, true)
    T.truthy(r.hate < 60)
    -- Threatening a paid-off target breaks the deal and clears the badge state.
    local threat = World.send_message(w, r.id, "threaten", 7)
    T.truthy(threat ~= nil)
    T.equal(r.paid_off, false)
    local bad, err = World.send_message(w, r.id, "bribe", 7)
    T.equal(bad, nil)
    T.equal(err, "unknown_action")
    -- A mask hides your face on the street but does not stop burner messages.
    World.set_masked(w, true)
    r.hate = 50
    local masked_msg = World.send_message(w, r.id, "threaten", 8)
    T.truthy(masked_msg ~= nil)
    T.truthy(r.hate > 50)
    World.set_masked(w, false)
end)

T.test("recruiting removes a nemesis from the faction and from encounters", function()
    local w = freshWorld(888)
    local r = w.records[w.record_order[1]]
    r.temper = "Drifter"
    r.hate = 60
    local res, err = World.recruit_record(w, r.id, 4)
    T.truthy(res ~= nil)
    T.equal(err, nil)
    T.equal(r.status, "recruited")
    T.equal(r.recruited_day, 4)
    T.equal(#w.recruits, 1)
    T.equal(w.recruits[1], r.id)
    T.equal(World.encounter_eligible(w, r, { day = 8, district_id = r.district_id }), false)
    for _, list in pairs(w.factions[r.faction_id].roster) do
        for _, id in ipairs(list) do
            T.truthy(id ~= r.id, "recruit removed from faction roster")
        end
    end
    -- The vacated seat is filled by succession, not left empty forever.
    T.truthy(World.faction_leader(w, r.faction_id) ~= nil)
    for rank = 1, 3 do
        T.equal(#w.factions[r.faction_id].roster[rank], Data.RANK_TARGETS[rank])
    end
    T.truthy(#res.succession >= 1)
    local rel, rerr = World.release_recruit(w, r.id, 5)
    T.truthy(rel ~= nil)
    T.equal(rerr, nil)
    T.equal(r.status, "alive")
    T.equal(#w.recruits, 0)
    T.truthy(r.hate <= 10)
    T.equal(r.rank, 4)
    for rank = 1, 3 do
        T.equal(#w.factions[r.faction_id].roster[rank], Data.RANK_TARGETS[rank])
    end
end)

T.test("vacancy fill restores a full chain of command even after multiple gaps", function()
    local w = freshWorld(9999)
    local fid = "vice_beach_crew"
    local f = w.factions[fid]
    -- Simulate an edited/corrupt save with both Leader and Underboss seats open
    -- and only one lower member available.
    table.remove(f.roster[1], 1)
    table.remove(f.roster[2], 1)
    local extra = f.roster[4][1]
    table.remove(f.roster[4], 1)
    f.roster[3] = { extra }
    w.records[extra].rank = 3
    f.roster[4] = {}
    local events = {}
    World.fill_faction_vacancy(w, fid, 2, events)
    for rank = 1, 4 do
        T.equal(#f.roster[rank], Data.RANK_TARGETS[rank], "rank " .. rank .. " filled")
    end
    T.truthy(World.faction_leader(w, fid) ~= nil)
    local seen = {}
    for rank = 1, 4 do
        local id = f.roster[rank][1]
        T.truthy(w.records[id] ~= nil)
        T.equal(w.records[id].rank, rank)
        T.truthy(seen[id] == nil, "no duplicate roster member")
        seen[id] = true
    end
end)

T.test("ambient pruning protects active encounter squad allies and refuses growth past the cap", function()
    local w = freshWorld(4444)
    local fid = "vice_beach_crew"
    local main = w.records[w.factions[fid].roster[4][1]]
    main.temper = "Drifter"
    main.hate = 85
    local adopted = {}
    for _ = 1, Data.MAX_AMBIENT do
        adopted[#adopted + 1] = World.adopt_ambient(w, { district_id = "vice_beach", day = 1 })
    end
    local enc = World.begin_encounter(w, main.id, 1)
    T.truthy(enc ~= nil and #enc.ally_ids == 2)
    local protected = {}
    for _, aid in ipairs(enc.ally_ids) do
        protected[aid] = true
        w.records[aid].hate = 0
    end
    for _, ar in ipairs(adopted) do
        if not protected[ar.id] then
            ar.hate = 90
        end
    end
    local record_count = #w.record_order
    local replacement = World.adopt_ambient(w, { district_id = "vice_beach", day = 1 })
    T.truthy(replacement ~= nil)
    T.equal(#w.record_order, record_count)
    for _, aid in ipairs(enc.ally_ids) do
        T.truthy(w.records[aid] ~= nil, "encounter ally was not pruned")
        T.equal(w.records[aid].status, "alive")
    end
    -- If every ambient slot is recruited/active and none can be pruned, refuse
    -- to grow past the cap instead of exceeding it.
    World.cancel_encounter(w)
    for _, id in ipairs(w.record_order) do
        local r = w.records[id]
        if r ~= nil and r.source == "ambient" then
            r.status = "recruited"
        end
    end
    local before = #w.record_order
    T.equal(World.adopt_ambient(w, { district_id = "vice_beach", day = 1 }), nil)
    T.equal(#w.record_order, before)
end)

