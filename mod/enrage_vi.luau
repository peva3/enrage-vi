--!strict
-- enRAGE VI - Nemesis-style living world proof of concept for GTA VI 1.0.2.1
-- Runs on VISE under VODKA. All simulation lives in lib/evi_*.luau (pure core
-- plus runtime adapter). This entry point wires the runtime to VISE and draws
-- the overlay: name cards, toasts, and the F8 debug panel.

local Runtime = require("evi_runtime")

local runtime = Runtime.new()
runtime:init()

local function ui_available(): boolean
    local v = (vise :: any)
    return type(v) == "table" and type(v.ui) == "table" and type(v.ui.available) == "function"
end

local function viewport(): (number, number)
    local ok, w, h = pcall((vise :: any).ui.viewport_size)
    if ok and type(w) == "number" and type(h) == "number" and w > 0 and h > 0 then
        return w, h
    end
    return 1920, 1080
end

local function box(x: number, y: number, w: number, h: number, r: number, g: number, b: number, a: number, radius: number?)
    pcall((vise :: any).ui.draw_rect, x, y, w, h, r, g, b, a, radius or 6.0)
end

local function label(x: number, y: number, text: string, r: number, g: number, b: number, a: number)
    pcall((vise :: any).ui.draw_text, x, y, text, r, g, b, a)
end

local function draw_overlay()
    if not ui_available() then
        return
    end
    local ok_state, state = pcall(runtime.get_overlay_state, runtime)
    if not ok_state or type(state) ~= "table" then
        return
    end
    local vw, vh = viewport()

    -- Name card: top center.
    local card = state.name_card
    if card ~= nil then
        local lines = card.lines or {}
        local w = 540
        local h = 66 + #lines * 19
        local x = math.floor((vw - w) / 2)
        local y = 64
        box(x, y, w, h, 0.055, 0.06, 0.085, 0.94, 8.0)
        box(x, y, 6, h, 0.86, 0.16, 0.18, 1.0, 3.0)
        label(x + 18, y + 9, string.upper(card.title or "UNKNOWN"), 1.0, 0.86, 0.55, 1.0)
        label(x + 18, y + 31, card.subtitle or "", 0.95, 0.95, 0.97, 1.0)
        for i, line in ipairs(lines) do
            label(x + 18, y + 52 + (i - 1) * 19, line, 0.78, 0.82, 0.90, 0.95)
        end
    end

    -- Toasts: top right stack.
    local toasts = state.toasts or {}
    local shown = math.min(#toasts, 4)
    local start = #toasts - shown + 1
    local tw = 430
    local tx = vw - tw - 28
    for i = 0, shown - 1 do
        local t = toasts[start + i]
        if t ~= nil then
            local ty = 28 + i * 42
            local danger = t.kind == "danger"
            local warn = t.kind == "warn"
            local accent_r = if danger then 0.95 elseif warn then 0.95 else 0.35
            local accent_g = if danger then 0.25 elseif warn then 0.70 else 0.82
            local accent_b = if danger then 0.25 elseif warn then 0.25 else 0.98
            box(tx, ty, tw, 34, 0.055, 0.06, 0.085, 0.88, 6.0)
            box(tx, ty, 4, 34, accent_r, accent_g, accent_b, 1.0, 2.0)
            local text = tostring(t.text or "")
            if #text > 74 then
                text = string.sub(text, 1, 71) .. "..."
            end
            label(tx + 14, ty + 8, text, 0.94, 0.95, 0.98, 0.98)
        end
    end

    -- Debug panel: F8.
    if state.debug_overlay then
        local lines = state.debug_lines or {}
        local w = 700
        local h = 30 + #lines * 18
        local x = 24
        local y = 24
        box(x, y, w, h, 0.035, 0.04, 0.06, 0.92, 8.0)
        box(x, y, w, 4, 0.86, 0.16, 0.18, 1.0, 2.0)
        for i, line in ipairs(lines) do
            local colour_r = 0.88
            local colour_g = 0.92
            local colour_b = 0.98
            if i == 1 then
                colour_r, colour_g, colour_b = 1.0, 0.86, 0.55
            elseif string.find(line, "ACTIVE ENCOUNTER", 1, true) or string.find(line, "MISSION ACTIVE", 1, true) then
                colour_r, colour_g, colour_b = 1.0, 0.45, 0.40
            end
            label(x + 14, y + 14 + (i - 1) * 18, line, colour_r, colour_g, colour_b, 0.96)
        end
    end

    -- Reader panel: newspaper, chronicle, faction hierarchy, x-ray, routine.
    local panel = state.panel
    if panel ~= nil then
        local lines = panel.lines or {}
        local max_lines = math.min(#lines, 26)
        local w = 820
        local h = 46 + max_lines * 18
        local x = 24
        local y = vh - h - 52
        if y < 24 then
            y = 24
        end
        box(x, y, w, h, 0.04, 0.045, 0.065, 0.94, 8.0)
        box(x, y, w, 4, 0.95, 0.72, 0.30, 1.0, 2.0)
        label(x + 14, y + 12, string.upper(tostring(panel.title or "ENRAGE VI")), 1.0, 0.86, 0.55, 1.0)
        for i = 1, max_lines do
            local line = tostring(lines[i] or "")
            if #line > 116 then
                line = string.sub(line, 1, 113) .. "..."
            end
            local r, g, b = 0.90, 0.93, 0.98
            if string.sub(line, 1, 1) == ">" then
                r, g, b = 1.0, 0.72, 0.38
            elseif string.sub(line, 1, 4) == "  [" then
                r, g, b = 0.76, 0.84, 0.95
            end
            label(x + 14, y + 32 + (i - 1) * 18, line, r, g, b, 0.96)
        end
    end

    -- Footer hint.
    label(24, vh - 30, "enRAGE VI  |  F8 debug panel  |  F4 VISE Menu > Extensions & Custom Menus", 0.78, 0.82, 0.90, 0.55)
end

vise.on_tick(function(dt: number)
    local ok, err = pcall(runtime.tick, runtime, dt)
    if not ok then
        pcall(runtime.log, runtime, "tick error: " .. tostring(err))
    end
end)

vise.ui.on_hud(draw_overlay)

vise.on_unload(function(reason: string)
    runtime:cleanup(reason)
end)
