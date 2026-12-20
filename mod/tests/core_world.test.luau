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

T.test("daily simulation cools grudges, grows economies, runs wars and publishes papers", function()
    local w = freshWorld(20261219)
    local target = w.records[w.record_order[#w.record_order]]
    target.temper = "Drifter"
    target.hate = 40
    target.last_deed_day = 0
    local supplies_before = w.factions["vice_beach_crew"].supplies
    local events = World.add_days(w, 12)
    T.equal(w.day, 13)
    T.truthy(#events >= 12)
    -- Resentful is still resentful after cooling, but hate dropped.
    T.truthy(target.hate < 40)
    -- Faction economies grow.
    local f = w.factions["vice_beach_crew"]
    T.truthy(f.supplies >= supplies_before)
    T.truthy(f.treasury > 100)
    -- Every district has a current newspaper with at least one article.
    for _, d in ipairs(Data.DISTRICTS) do
        local paper = w.newspapers[d.id]
        T.truthy(paper ~= nil, "paper exists for " .. d.id)
        T.equal(paper.name, d.paper)
        T.equal(paper.day, 13)
        T.truthy(#paper.articles >= 1)
    end
    -- All factions still have a full chain of command after any war deaths.
    for _, fid in ipairs(w.faction_order) do
        local ff = w.factions[fid]
        T.truthy(World.faction_leader(w, fid) ~= nil, "leader exists for " .. fid)
        T.equal(#ff.roster[1], 1)
        T.equal(#ff.roster[2], 1)
        T.equal(#ff.roster[3], 1)
        T.equal(#ff.roster[4], 1)
    end
end)

T.test("presenter builds readable cards, newspapers, chronicles and debug lines", function()
    local w = freshWorld(31337)
    local r = w.records[w.record_order[1]]
    r.hate = 45
    r.scars = { "bullet scar across the ribs" }
    World.apply_deed(w, { kind = "assault", target_id = r.id, day = 2 })
    World.publish_newspapers(w, 2)
    local card = Presenter.name_card(r, w)
    T.equal(card.title, r.name)
    T.truthy(string.find(card.subtitle, r.temper, 1, true) ~= nil)
    T.truthy(#card.lines >= 4)
    local paper = Presenter.newspaper_text(w, r.district_id)
    T.truthy(string.find(paper, string.upper(Data.district(r.district_id).paper), 1, true) ~= nil)
    local chronicle = Presenter.chronicle_lines(w, 10)
    T.truthy(#chronicle >= 1)
    local dbg = Presenter.debug_lines(w, { district_id = r.district_id, mission_active = false })
    T.truthy(string.find(dbg[1], "enRAGE VI", 1, true) ~= nil)
    T.truthy(string.find(table.concat(dbg, "\n"), r.name, 1, true) ~= nil)
    local fl = Presenter.faction_lines(w)
    T.equal(#fl, 8)
    local np_title, np_lines = Presenter.newspaper_lines(w, r.district_id)
    T.truthy(string.find(np_title, "VICE BEACH POST", 1, true) ~= nil)
    T.truthy(#np_lines >= 2)
    local hier = Presenter.hierarchy_lines(w)
    T.truthy(#hier >= 40)
    local hier_text = table.concat(hier, "\n")
    T.truthy(string.find(hier_text, "Vice Beach Crew", 1, true) ~= nil)
    T.truthy(string.find(hier_text, "[Leader]", 1, true) ~= nil)
end)

