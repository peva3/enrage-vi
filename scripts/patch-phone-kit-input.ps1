# Patches phone-kit 0.3.0's installed phone_kit_runtime.luau so phone apps receive
# input from PlayStation (DualSense) pads on VISE 0.9.1 + Kerosene.
#
# Why: phone-kit 0.3.0 polls vise.input.pad_just_pressed / pad_is_down, and on this
# VODKA setup VISE reports pad_connected()=false for a PS5 DualSense (the runner
# reads the pad itself through GameInput/SDL3 without giving VISE an opened SDL
# gamepad handle). The game's own control actions do see the pad, but phone-kit's
# BLOCK list disables the very actions it would need to read, and GTA VI's new
# frontend UI uses additional action names (INPUT_FRONTEND_NAV_*, INPUT_FRONTEND_SELECT,
# INPUT_CELLPHONE_CANCEL). This patch enables the read actions, reads them in both
# the player (0) and frontend (2) control groups, then blocks them again so the
# stock phone UI does not react behind the app. The existing VISE pad path is kept
# when VISE reports a connected pad. It also adds a held-B (1.2 s) emergency close
# so the app can never trap the phone screen.
param(
    [Parameter(Mandatory = $true)]
    [string]$Path
)

$ErrorActionPreference = 'Stop'
if (-not (Test-Path -LiteralPath $Path)) {
    throw "phone_kit_runtime.luau not found at $Path"
}

$utf8NoBom = New-Object System.Text.UTF8Encoding($false)
$text = (Get-Content -LiteralPath $Path -Raw).Replace("`r`n", "`n")
$text = $text.TrimStart([char]0xFEFF)
if ($text.Contains('-- enRAGE VI input patch v3')) {
    [System.IO.File]::WriteAllText($Path, $text, $utf8NoBom)
    Write-Host "phone_kit_runtime.luau already has the enRAGE VI v3 input patch (BOM normalized)"
    exit 0
}
if ($text.Contains('-- enRAGE VI input patch')) {
    throw "phone_kit_runtime.luau has an older enRAGE VI input patch; re-run install-phone-kit.ps1 to refresh it from phone-kit 0.3.0."
}

$marker = 'local held = {} -- d-pad button -> time of its next repeat'
if (-not $text.Contains($marker)) {
    throw "phone-kit runtime does not match the pinned 0.3.0 file (missing held marker)"
}

$insert = @'
-- enRAGE VI input patch v3: PlayStation pads on VISE 0.9.1 + Kerosene.
-- VISE 0.9.1's vise.input.pad_* can report pad_connected()=false for a PS5
-- DualSense. Read the game's own control actions instead: enable the read
-- actions for this tick, read them in both the player (0) and frontend (2)
-- control groups, then block them again so the stock phone does not react.
-- Includes the frontend UI action names GTA VI uses (FRONTEND_NAV_*) and
-- INPUT_CELLPHONE_CANCEL.
local READ_GROUPS = { 0, 2 }
local ACTION_LIST = {
	{ id = "up", b = "up", repeatable = true, pad = "DPAD_UP", hashes = { 0x911CB09E, 0x0DC15ADD, 0x6319DB71, 0x8CFFE0A1 } },
	{ id = "down", b = "down", repeatable = true, pad = "DPAD_DOWN", hashes = { 0x4403F97F, 0xB1DA5574, 0x05CA7C52, 0x78114AB3 } },
	{ id = "left", b = "left", repeatable = true, pad = "DPAD_LEFT", hashes = { 0xAD7FCC5B, 0x1AF81D9E, 0xA65EBAB4, 0x877F1027 } },
	{ id = "right", b = "right", repeatable = true, pad = "DPAD_RIGHT", hashes = { 0x65F9EC5B, 0x82A9B758, 0xDEB34313, 0x08BD758C } },
	{ id = "accept", b = "a", pad = "A", hashes = { 0x43DBF61F, 0x37933367, 0xC7B5340A, 0x171910DC, 0x85397EB5, 0xC8722109 } },
	{ id = "back", b = "b", pad = "B", hashes = { 0x308588E6, 0x22A3B800, 0x156F7119, 0xDD833287 } },
	{ id = "alt", b = "x", pad = "X", hashes = { 0xFBD7B3E6, 0xA4DB0458, 0x6DB8C62F } },
	{ id = "extra", b = "y", pad = "Y", hashes = { 0xD596CFB0, 0x771D6E13, 0x7C0162C0 } },
}
local action_down = {}
local back_hold = 0.0
local settle_until = 0.0
local input_mode_logged: string? = nil
local function action_is_down(a: any): boolean
	for _, h in ipairs(a.hashes) do
		for _, g in ipairs(READ_GROUPS) do
			local ok, r = pcall(N.call, "PAD::IS_CONTROL_PRESSED", "i32,u32->b", g, h)
			if ok and r == true then return true end
		end
	end
	return false
end
local function enable_read_actions()
	for _, a in ipairs(ACTION_LIST) do
		for _, h in ipairs(a.hashes) do
			for _, g in ipairs(READ_GROUPS) do
				pcall(N.call, "PAD::ENABLE_CONTROL_ACTION", "i32,u32->", g, h)
			end
		end
	end
end
local function block_controls()
	for _, g in ipairs(READ_GROUPS) do
		for _, c in BLOCK do
			pcall(N.call, "PAD::DISABLE_CONTROL_ACTION", "i32,u32,b->", g, c, false)
		end
		for _, a in ipairs(ACTION_LIST) do
			for _, h in ipairs(a.hashes) do
				pcall(N.call, "PAD::DISABLE_CONTROL_ACTION", "i32,u32,b->", g, h, false)
			end
		end
	end
end
local function vise_pad_available(): boolean
	if type(vise) ~= "table" or type(vise.input) ~= "table" or type(vise.input.pad_connected) ~= "function" then
		return false
	end
	local ok, r = pcall(vise.input.pad_connected)
	return ok and r == true
end
'@

$oldTopBlock = @'
	if closing or vise.time.clock() < block_until then
		for _, c in BLOCK do call("PAD::DISABLE_CONTROL_ACTION", "i32,u32,b->", 0, c, false) end
	end
'@
$oldTopBlock = $oldTopBlock.Replace("`r`n", "`n")
if (-not $text.Contains($oldTopBlock)) {
    throw "phone-kit runtime does not match the pinned 0.3.0 file (missing closing block)"
}

$oldBlock = @'
	for _, c in BLOCK do call("PAD::DISABLE_CONTROL_ACTION", "i32,u32,b->", 0, c, false) end
	local t = vise.time.clock()
	for i, p in PAD do
		local ok, down = pcall(vise.input.pad_just_pressed, p[1])
		if ok and down then
			to_host({ t = "pad", b = p[2] })
			if i <= 4 then held[p[1]] = t + REPEAT_DELAY end
		elseif i <= 4 and held[p[1]] then
			local ok2, still = pcall(vise.input.pad_is_down, p[1])
			if not (ok2 and still) then
				held[p[1]] = nil
			elseif t >= held[p[1]] then
				held[p[1]] = t + REPEAT_EVERY
				to_host({ t = "pad", b = p[2], r = true })
			end
		end
	end
'@
$oldBlock = $oldBlock.Replace("`r`n", "`n")
if (-not $text.Contains($oldBlock)) {
    throw "phone-kit runtime does not match the pinned 0.3.0 file (missing input block)"
}

$oldOpenBlock = @'
	open_app, newest_seq, closing, opened_at = id, 0, false, vise.time.clock()
	to_host({ t = "open", app = id })
'@
$oldOpenBlock = $oldOpenBlock.Replace("`r`n", "`n")
if (-not $text.Contains($oldOpenBlock)) {
    throw "phone-kit runtime does not match the pinned 0.3.0 file (missing open block)"
}

$oldCloseBlock = @'
local function close(reason: string)
	if not open_app then return end
	log("closed " .. open_app .. " (" .. reason .. ")")
'@
$oldCloseBlock = $oldCloseBlock.Replace("`r`n", "`n")
if (-not $text.Contains($oldCloseBlock)) {
    throw "phone-kit runtime does not match the pinned 0.3.0 file (missing close block)"
}

$newTopBlock = @'
	if closing or vise.time.clock() < block_until then
		block_controls()
	end
'@
$newTopBlock = $newTopBlock.Replace("`r`n", "`n")

$newBlock = @'
	-- enRAGE VI input patch: VISE pad path when VISE sees a pad (XInput/SDL3);
	-- otherwise read the game's own control actions (PS5 via GameInput).
	local t = vise.time.clock()
	local use_vise_pad = vise_pad_available()
	local mode = if use_vise_pad then "vise-pad" else "game-controls"
	if mode ~= input_mode_logged then
		input_mode_logged = mode
		log("input mode: " .. mode)
	end
	local settling = t < settle_until
	local downs = {}
	local back_down = false
	if use_vise_pad then
		local okb, downb = pcall(vise.input.pad_is_down, "B")
		back_down = okb and downb == true
		block_controls()
		for i, p in PAD do
			local ok, down = pcall(vise.input.pad_just_pressed, p[1])
			if ok and down and not settling then
				log("input " .. p[2])
				to_host({ t = "pad", b = p[2] })
				if i <= 4 then held[p[1]] = t + REPEAT_DELAY end
			elseif i <= 4 and held[p[1]] and not settling then
				local ok2, still = pcall(vise.input.pad_is_down, p[1])
				if not (ok2 and still) then
					held[p[1]] = nil
				elseif t >= held[p[1]] then
					held[p[1]] = t + REPEAT_EVERY
					to_host({ t = "pad", b = p[2], r = true })
				end
			end
		end
	else
		enable_read_actions()
		for _, a in ipairs(ACTION_LIST) do
			downs[a.id] = action_is_down(a)
		end
		back_down = downs.back == true
		block_controls()
		for _, a in ipairs(ACTION_LIST) do
			local down = downs[a.id] == true
			local was = action_down[a.id] == true
			if not settling then
				if down and not was then
					log("input " .. a.b)
					to_host({ t = "pad", b = a.b })
					if a.repeatable then held[a.b] = t + REPEAT_DELAY end
				elseif down and was and a.repeatable and held[a.b] ~= nil and t >= held[a.b] then
					held[a.b] = t + REPEAT_EVERY
					to_host({ t = "pad", b = a.b, r = true })
				elseif not down then
					held[a.b] = nil
				end
			end
			action_down[a.id] = down
		end
	end
	if back_down and not settling then
		back_hold += dt or (1 / 30)
		if back_hold >= 1.2 then
			back_hold = 0.0
			close("back held")
			return
		end
	else
		back_hold = 0.0
	end
'@
$newBlock = $newBlock.Replace("`r`n", "`n")

$newOpenBlock = @'
	for k in pairs(action_down) do action_down[k] = nil end
	for k in pairs(held) do held[k] = nil end
	back_hold = 0.0
	settle_until = vise.time.clock() + 0.2
	open_app, newest_seq, closing, opened_at = id, 0, false, vise.time.clock()
	to_host({ t = "open", app = id })
'@
$newOpenBlock = $newOpenBlock.Replace("`r`n", "`n")

$newCloseBlock = @'
local function close(reason: string)
	if not open_app then return end
	for k in pairs(action_down) do action_down[k] = nil end
	for k in pairs(held) do held[k] = nil end
	back_hold = 0.0
	log("closed " .. open_app .. " (" .. reason .. ")")
'@
$newCloseBlock = $newCloseBlock.Replace("`r`n", "`n")

$text = $text.Replace($marker, $marker + "`n" + $insert.Replace("`r`n", "`n"))
$text = $text.Replace($oldTopBlock, $newTopBlock)
$text = $text.Replace($oldBlock, $newBlock)
$text = $text.Replace($oldOpenBlock, $newOpenBlock)
$text = $text.Replace($oldCloseBlock, $newCloseBlock)
if (-not $text.Contains('-- enRAGE VI input patch v3')) {
    throw "phone-kit input patch was not applied"
}
[System.IO.File]::WriteAllText($Path, $text, $utf8NoBom)
Write-Host "Applied enRAGE VI v3 PS5/game-control input patch to $Path"
