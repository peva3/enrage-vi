--!strict
-- Pure tuning settings for enRAGE VI. No VISE/game calls: the runtime loads
-- and saves overrides (vise.storage or injected hooks) and passes raw tables
-- through Settings.sanitize before using them.

local Settings = {}

Settings.STORAGE_KEY = "enrage_vi_settings"

Settings.DEFAULTS = {
    auto_ambush = true,
    encounter_standoff_seconds = 6.0,
    encounter_timeout = 120.0,
    fists_only_chance = 0.25,
    talk_down_enabled = true,
    scan_enabled = true,
    nameplates_enabled = true,
    greet_enabled = true,
    calm_while_wanted = true,
    interior_hold = false,
    companion_limit = 3,
    greet_cooldown = 4.0,
    scan_interval = 1.0,
}

-- Numeric bounds (min, max). Booleans are validated by their default type.
Settings.BOUNDS = {
    encounter_standoff_seconds = { 0.0, 20.0 },
    encounter_timeout = { 20.0, 600.0 },
    fists_only_chance = { 0.0, 1.0 },
    companion_limit = { 0.0, 6.0 },
    greet_cooldown = { 0.0, 60.0 },
    scan_interval = { 0.25, 10.0 },
}

Settings.KEYS = {
    "auto_ambush",
    "encounter_standoff_seconds",
    "encounter_timeout",
    "fists_only_chance",
    "talk_down_enabled",
    "scan_enabled",
    "nameplates_enabled",
    "greet_enabled",
    "calm_while_wanted",
    "interior_hold",
    "companion_limit",
    "greet_cooldown",
    "scan_interval",
}

-- Returns (config, applied_count, errors). Unknown keys are ignored; invalid
-- types fall back to defaults; out-of-range numbers are clamped.
function Settings.sanitize(raw: any?): (any, number, { string })
    local cfg: any = {}
    for _, key in ipairs(Settings.KEYS) do
        cfg[key] = Settings.DEFAULTS[key]
    end
    local applied = 0
    local errors: { string } = {}
    if type(raw) ~= "table" then
        return cfg, 0, errors
    end
    for _, key in ipairs(Settings.KEYS) do
        local value = raw[key]
        if value ~= nil then
            local default = Settings.DEFAULTS[key]
            if type(default) == "boolean" then
                if type(value) == "boolean" then
                    cfg[key] = value
                    applied += 1
                else
                    errors[#errors + 1] = key .. ": expected boolean"
                end
            elseif type(default) == "number" then
                if type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge then
                    local bounds = Settings.BOUNDS[key]
                    if bounds ~= nil then
                        local lo = bounds[1]
                        local hi = bounds[2]
                        if value < lo then
                            value = lo
                            errors[#errors + 1] = key .. ": clamped to " .. tostring(lo)
                        elseif value > hi then
                            value = hi
                            errors[#errors + 1] = key .. ": clamped to " .. tostring(hi)
                        end
                    end
                    cfg[key] = value
                    applied += 1
                else
                    errors[#errors + 1] = key .. ": expected finite number"
                end
            end
        end
    end
    return cfg, applied, errors
end

-- Convenience: merged copy of base overlaid with overrides, then sanitized.
function Settings.merge(base: any?, overrides: any?): (any, number, { string })
    local merged: any = {}
    if type(base) == "table" then
        for k, v in pairs(base) do
            merged[k] = v
        end
    end
    if type(overrides) == "table" then
        for k, v in pairs(overrides) do
            merged[k] = v
        end
    end
    return Settings.sanitize(merged)
end

function Settings.describe(cfg: any?): { string }
    local c = cfg or Settings.DEFAULTS
    return {
        string.format("Auto ambush: %s | Standoff: %.1fs | Fists-only: %d%%", if c.auto_ambush then "on" else "off", c.encounter_standoff_seconds or 0, math.floor((c.fists_only_chance or 0) * 100 + 0.5)),
        string.format("Wanted calm: %s | Scan: %s | Nameplates: %s | Greet: %s", if c.calm_while_wanted then "on" else "off", if c.scan_enabled then "on" else "off", if c.nameplates_enabled then "on" else "off", if c.greet_enabled then "on" else "off"),
    }
end

return Settings
