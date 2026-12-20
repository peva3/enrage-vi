local T = require("vise_test")
local World = require("evi_world")

T.test("codec round trips hideouts, masked flag, wounds and recruit state", function()
    local w = World.new({ seed = 6161, day = 1 })
    local fid = "little_haiti_syndicate"
    local rec = w.records[w.record_order[1]]
    rec.temper = "Drifter"
    rec.hate = 0
    local hideout = World.hideout_for_faction(w, fid)
    World.reveal_hideout(w, hideout.id, 1)
    World.hit_operation(w, hideout.id, 1)
    World.apply_deed(w, { kind = "assault", target_id = rec.id, day = 1, unmasked = true })
    World.set_masked(w, true)
    local r2 = World.faction_leader(w, fid)
    r2.temper = "Drifter"
    r2.hate = 60
    World.recruit_record(w, r2.id, 2)
    local encoded = World.encode(w)
    local decoded, err = World.decode(encoded)
    T.equal(err, nil)
    T.equal(decoded.masked, true)
    T.equal(#decoded.hideout_order, 8)
    local dhideout = decoded.hideouts[hideout.id]
    T.truthy(dhideout ~= nil)
    T.equal(dhideout.faction_id, hideout.faction_id)
    T.equal(dhideout.discovered, true)
    T.equal(dhideout.last_hit_day, 1)
    T.equal(dhideout.product, hideout.product)
    T.equal(dhideout.cash, hideout.cash)
    T.equal(dhideout.guards, hideout.guards)
    local drec = decoded.records[rec.id]
    T.truthy(drec ~= nil)
    T.equal(#drec.wounds, #rec.wounds)
    T.equal(drec.wounds[1].part, rec.wounds[1].part)
    T.equal(drec.wounds[1].severity, rec.wounds[1].severity)
    T.equal(decoded.records[r2.id].status, "recruited")
    T.equal(#decoded.recruits, 1)
    T.equal(World.encode(decoded), encoded)
end)
