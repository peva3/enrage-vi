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

T.test("world seeds eight factions with full hierarchies and identities", function()
    local w = freshWorld()
    T.equal(#w.faction_order, 8)
    T.equal(#w.record_order, 32)
    for _, fid in ipairs(w.faction_order) do
        local f = w.factions[fid]
        T.truthy(w.records[f.roster[1][1]] ~= nil, "leader exists for " .. fid)
        T.truthy(w.records[f.roster[2][1]] ~= nil, "underboss exists for " .. fid)
        T.truthy(w.records[f.roster[3][1]] ~= nil, "captain exists for " .. fid)
        T.equal(#f.roster[4], 1)
        local leader = World.faction_leader(w, fid)
        T.truthy(leader ~= nil)
        T.equal(leader.rank, 1)
    end
    local r = w.records[w.record_order[1]]
    T.truthy(type(r.name) == "string" and string.find(r.name, " ") ~= nil)
    T.truthy(table.find(Data.TEMPER_ORDER, r.temper) ~= nil)
    T.equal(#r.traits, 2)
    T.truthy(type(r.quirk) == "string" and #r.quirk > 0)
    T.truthy(type(r.trade) == "string" and #r.trade > 0)
    T.truthy(type(r.family) == "string" and #r.family > 0)
    T.truthy(type(r.backstory) == "table" and #r.backstory >= 1)
    T.equal(r.hate, 0)
    T.equal(r.status, "alive")
    T.equal(r.source, "faction")
end)

T.test("temper changes how much hate a deed adds", function()
    local a = freshWorld(111)
    local b = freshWorld(111)
    local ra = a.records[a.record_order[1]]
    local rb = b.records[b.record_order[1]]
    ra.temper = "Hothead"
    rb.temper = "Coward"
    ra.hate = 0
    rb.hate = 0
    local ea = World.apply_deed(a, { kind = "assault", target_id = ra.id, day = 1 })
    local eb = World.apply_deed(b, { kind = "assault", target_id = rb.id, day = 1 })
    T.equal(ea.delta, 13) -- 10 * 1.25 = 12.5 -> 13
    T.equal(eb.delta, 9) -- 10 * 0.85 = 8.5 -> 9
    T.equal(ra.hate, 13)
    T.equal(rb.hate, 9)
    T.equal(ea.old_tier, "calm")
    T.equal(ea.new_tier, "calm")
end)

T.test("grudge tiers escalate Resentful -> Vengeful -> Murderous and cool back down", function()
    local w = freshWorld(222)
    local r = w.records[w.record_order[1]]
    r.temper = "Drifter"
    r.hate = 20
    local e1 = World.apply_deed(w, { kind = "assault", target_id = r.id, day = 2 })
    T.equal(r.hate, 30)
    T.equal(e1.new_tier, "resentful")
    World.apply_deed(w, { kind = "assault", target_id = r.id, day = 2 })
    local e3 = World.apply_deed(w, { kind = "assault", target_id = r.id, day = 2 })
    T.equal(r.hate, 50)
    T.equal(e3.new_tier, "vengeful")
    r.hate = 70
    local e4 = World.apply_deed(w, { kind = "assault", target_id = r.id, day = 2 })
    T.equal(r.hate, 80)
    T.equal(e4.new_tier, "murderous")
    T.equal(Data.tier_for_hate(80), "murderous")
    local e5 = World.apply_deed(w, { kind = "kindness", target_id = r.id, day = 2 })
    T.equal(r.hate, 77)
    T.equal(e5.delta, -3)
    -- kindness floors at zero
    r.hate = 1
    World.apply_deed(w, { kind = "kindness", target_id = r.id, day = 2 })
    T.equal(r.hate, 0)
    -- chronicle and newspaper queue recorded tier crossings
    local found = false
    for _, c in ipairs(w.chronicle) do
        if c.kind == "grudge" and string.find(c.text, "Vengeful", 1, true) ~= nil then
            found = true
        end
    end
    T.truthy(found)
    local news = false
    for _, q in ipairs(w.news_queue) do
        if q.headline == r.name .. " turns Vengeful" then
            news = true
        end
    end
    T.truthy(news)
end)

T.test("non-witnessed deeds are ignored", function()
    local w = freshWorld(333)
    local r = w.records[w.record_order[1]]
    r.hate = 0
    local ev = World.apply_deed(w, { kind = "assault", target_id = r.id, day = 1, witness = false })
    T.equal(ev, nil)
    T.equal(r.hate, 0)
end)

