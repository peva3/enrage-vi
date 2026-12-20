--!strict
-- Deterministic Park-Miller RNG for enRAGE VI. Pure Luau, no game calls.
-- State is a plain { state: number } table so it can be serialized.

local Rng = {}

export type RngState = { state: number }

local MODULUS = 2147483647
local MULTIPLIER = 48271

function Rng.new(seed: number?): RngState
    local s = math.floor(seed or 1) % (MODULUS - 1)
    if s <= 0 then
        s += 1
    end
    return { state = s }
end

function Rng.next(rng: RngState): number
    local s = (rng.state * MULTIPLIER) % MODULUS
    if s <= 0 then
        s = 1
    end
    rng.state = s
    return s
end

-- Float in [0, 1).
function Rng.float(rng: RngState): number
    return (Rng.next(rng) - 1) / (MODULUS - 1)
end

-- Integer in [lo, hi] inclusive.
function Rng.int(rng: RngState, lo: number, hi: number): number
    local a = math.floor(lo)
    local b = math.floor(hi)
    if b <= a then
        return a
    end
    return a + (Rng.next(rng) - 1) % (b - a + 1)
end

function Rng.chance(rng: RngState, probability: number): boolean
    if probability <= 0 then
        return false
    end
    if probability >= 1 then
        return true
    end
    return Rng.float(rng) < probability
end

function Rng.pick<T>(rng: RngState, list: { T }): T?
    local n = #list
    if n == 0 then
        return nil
    end
    return list[Rng.int(rng, 1, n)]
end

function Rng.shuffle<T>(rng: RngState, list: { T }): { T }
    local out = table.clone(list)
    for i = #out, 2, -1 do
        local j = Rng.int(rng, 1, i)
        out[i], out[j] = out[j], out[i]
    end
    return out
end

return Rng
