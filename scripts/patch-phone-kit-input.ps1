# Patches phone-kit 0.3.0's installed phone_kit_runtime.luau so phone apps receive
# input from PlayStation (DualSense) pads on VISE 0.9.1 + Kerosene.
#
# Why: phone-kit 0.3.0 polls vise.input.pad_just_pressed / pad_is_down, and VISE's
# pad_* API only sees XInput/SDL3 pads. With a PS5 pad that the game reads through
# Kerosene's HID reader, VISE reports pad_connected()=false, so phone-kit's input
# loop never fires and the phone app looks frozen and traps the phone screen.
# This patch reads the game's own control actions (the same action families VISE's
# UI kit uses, which do see the pad the game reads) before phone-kit blocks them,
# with the existing VISE pad state as a fallback. It also adds a held-B emergency
# close so the app can never trap the phone screen.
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
if ($text.Contains('-- enRAGE VI input patch')) {
    [System.IO.File]::WriteAllText($Path, $text, $utf8NoBom)
    Write-Host "phone_kit_runtime.luau already has the enRAGE VI input patch (BOM normalized)"
    exit 0
}

$marker = 'local held = {} -- d-pad button -> time of its next repeat'
if (-not $text.Contains($marker)) {
    throw "phone-kit runtime does not match the pinned 0.3.0 file (missing held marker)"
}

$insert = @'
-- enRAGE VI input patch: VISE 0.9.1's vise.input.pad_* only sees XInput/SDL3
-- pads; a PS5 pad read by Kerosene reports pad_connected()=false. Read the
-- game's own control actions (same families as VISE's UI kit) before blocking
-- them, with VISE's pad state as a fallback.
local ACTION_LIST = {
	{ id = "up", b = "up", repeatable = true, pad = "DPAD_UP", hashes = { 0x911CB09E, 0x0DC15ADD, 0x6319DB71 } },
	{ id = "down", b = "down", repeatable = true, pad = "DPAD_DOWN", hashes = { 0x4403F97F, 0xB1DA5574, 0x05CA7C52 } },
	{ id = "left", b = "left", repeatable = true, pad = "DPAD_LEFT", hashes = { 0xAD7FCC5B, 0x1AF81D9E, 0xA65EBAB4 } },
	{ id = "right", b = "right", repeatable = true, pad = "DPAD_RIGHT", hashes = { 0x65F9EC5B, 0x82A9B758, 0xDEB34313 } },
	{ id = "accept", b = "a", pad = "A", hashes = { 0x43DBF61F, 0x37933367, 0xC7B5340A } },
	{ id = "back", b = "b", pad = "B", hashes = { 0x308588E6, 0x22A3B800, 0x156F7119 } },
	{ id = "alt", b = "x", pad = "X", hashes = { 0xFBD7B3E6, 0xA4DB0458, 0x6DB8C62F } },
	{ id = "extra", b = "y", pad = "Y", hashes = { 0xD596CFB0, 0x771D6E13, 0x7C0162C0 } },
}
local action_down = {}
local back_hold = 0.0
local function action_is_down(a: any): boolean
	for _, h in ipairs(a.hashes) do
		local ok, r = pcall(N.call, "PAD::IS_CONTROL_PRESSED", "i32,u32->b", 0, h)
		if ok and r == true then return true end
	end
	return false
end
local function vise_pad_available(): boolean
	if type(vise) ~= "table" or type(vise.input) ~= "table" or type(vise.input.pad_connected) ~= "function" then
		return false
	end
	local ok, r = pcall(vise.input.pad_connected)
	return ok and r == true
end
'@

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

$oldCloseBlock = @'
local function close(reason: string)
	if not open_app then return end
	log("closed " .. open_app .. " (" .. reason .. ")")
'@
$oldCloseBlock = $oldCloseBlock.Replace("`r`n", "`n")
if (-not $text.Contains($oldCloseBlock)) {
    throw "phone-kit runtime does not match the pinned 0.3.0 file (missing close block)"
}

$newBlock = @'
	-- enRAGE VI input patch: VISE pad path when VISE sees a pad (XInput/SDL3 or
	-- the keyboard virtual pad); game-control path otherwise (PS5 via Kerosene).
	local t = vise.time.clock()
	local use_vise_pad = vise_pad_available()
	local downs = {}
	local back_down = false
	if use_vise_pad then
		local okb, downb = pcall(vise.input.pad_is_down, "B")
		back_down = okb and downb == true
		for _, c in BLOCK do call("PAD::DISABLE_CONTROL_ACTION", "i32,u32,b->", 0, c, false) end
		for i, p in PAD do
			local ok, down = pcall(vise.input.pad_just_pressed, p[1])
			if ok and down then
				log("input " .. p[2])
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
	else
		for _, a in ipairs(ACTION_LIST) do
			downs[a.id] = action_is_down(a)
		end
		back_down = downs.back == true
		for _, c in BLOCK do call("PAD::DISABLE_CONTROL_ACTION", "i32,u32,b->", 0, c, false) end
		for _, a in ipairs(ACTION_LIST) do
			local down = downs[a.id] == true
			local was = action_down[a.id] == true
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
			action_down[a.id] = down
		end
	end
	if back_down then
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
$text = $text.Replace($oldBlock, $newBlock)
$text = $text.Replace($oldCloseBlock, $newCloseBlock)
if (-not $text.Contains('-- enRAGE VI input patch')) {
    throw "phone-kit input patch was not applied"
}
[System.IO.File]::WriteAllText($Path, $text, $utf8NoBom)
Write-Host "Applied enRAGE VI PS5/game-control input patch to $Path"
