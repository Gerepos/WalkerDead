-- WalkerDead: Voidwalker health monitor
--
-- Blizzard does NOT allow addons to cast spells or pet abilities on their own
-- (CastSpellByName / CastPetAction are protected and need player input). Therefore:
--   * Warnings below 20 % and 10 %, alarm (screen text + sound) below 5 %
--   * Panic button, or a key (Key Bindings > AddOns > WalkerDead):
--       press: Sacrifice, release: summon a new Voidwalker
--   * Once Sacrifice is used, the warnings stay silent until the next pet.

local ADDON, ns = ...
local L = ns.L

local SACRIFICE_IDS = { 7812, 19438, 19440, 19441, 19442, 19443, 27273, 47985, 47986 }
local SUMMON_VOIDWALKER_ID = 697

local VOIDWALKER_FAMILIES = { ["Leerwandler"] = true, ["Voidwalker"] = true }

local THRESHOLDS = {
	{ pct = 20, key = "w20", color = "ffff00", text = L.WARN_20 },
	{ pct = 10, key = "w10", color = "ff8000", text = L.WARN_10 },
	{ pct = 5,  key = "w5",  color = "ff0000", text = L.WARN_5 },
}
local RESET_MARGIN = 5 -- percentage points above a threshold before it warns again

local warned = {}
local sacrificed = false
local secretNoticeShown = false

local isSacrifice = {}
for _, id in ipairs(SACRIFICE_IDS) do isSacrifice[id] = true end

-- ---------------------------------------------------------------- Helpers

local function SpellName(id)
	if C_Spell and C_Spell.GetSpellName then
		local n = C_Spell.GetSpellName(id)
		if n then return n end
	end
	if GetSpellInfo then
		local n = GetSpellInfo(id)
		if n then return n end
	end
	return nil
end

local function Print(msg, color)
	DEFAULT_CHAT_FRAME:AddMessage("|cff9482c9WalkerDead|r: |cff" .. (color or "ffffff") .. msg .. "|r")
end

local function IsSecret(v)
	return issecretvalue and issecretvalue(v) or false
end

local function SacrificeName()
	for _, id in ipairs(SACRIFICE_IDS) do
		local n = SpellName(id)
		if n then return n end
	end
	return L.FALLBACK_SACRIFICE
end

-- Voidwalker = pet with Sacrifice on its action bar (language independent),
-- otherwise the creature family.
local function PetHasSacrifice()
	if not GetPetActionInfo then return false end
	local sacName = SacrificeName()
	for i = 1, (NUM_PET_ACTION_SLOTS or 10) do
		local name, _, _, _, _, _, spellID = GetPetActionInfo(i)
		if (spellID and isSacrifice[spellID]) or (name and name == sacName) then
			return true
		end
	end
	return false
end

local function HasVoidwalker()
	if not UnitExists("pet") or UnitIsDead("pet") then return false end
	if PetHasSacrifice() then return true end
	local family = UnitCreatureFamily("pet")
	return family ~= nil and VOIDWALKER_FAMILIES[family] == true
end

local function PetHealthPct()
	local hp, maxHp = UnitHealth("pet"), UnitHealthMax("pet")
	if IsSecret(hp) or IsSecret(maxHp) then return nil, true end
	if not hp or not maxHp or maxHp == 0 then return nil end
	return hp / maxHp * 100
end

local function ResetState()
	wipe(warned)
	sacrificed = false
end

-- ---------------------------------------------------------------- Emergency key

local button = CreateFrame("Button", "WalkerDeadButton", UIParent, "SecureActionButtonTemplate")
button:SetAttribute("type", "macro")
button:RegisterForClicks("AnyDown", "AnyUp") -- also used by the key binding
button:Hide()

-- Visible panic button. Separate from the hidden one, so that Shift can be used to
-- move it without affecting key bindings that contain Shift.
local panic = CreateFrame("Button", "WalkerDeadPanicButton", UIParent, "SecureActionButtonTemplate")
panic:SetAttribute("type", "macro")
panic:RegisterForClicks("LeftButtonDown", "LeftButtonUp")
panic:SetSize(56, 56)
panic:SetClampedToScreen(true)
panic:SetMovable(true)
panic:Hide()

-- A click is two real inputs: press and release. Sacrifice and summon cannot run at
-- the same moment, the summon would prevent the Sacrifice. So the press sacrifices,
-- and the release summons once the pet is gone. /click only sends a release, in that
-- case macro-single is used. useOnKeyDown follows the phase, so both are handled.
local CLICK_PHASES = [[
	if down then
		self:SetAttribute("pressed", true)
		self:SetAttribute("useOnKeyDown", true)
		self:SetAttribute("macrotext", self:GetAttribute("macro-press"))
	else
		local phase = self:GetAttribute("pressed") and "macro-release" or "macro-single"
		self:SetAttribute("pressed", false)
		self:SetAttribute("useOnKeyDown", false)
		self:SetAttribute("macrotext", self:GetAttribute(phase))
	end
]]
-- Shift held = move the button, do not trigger anything.
local PANIC_CLICK = [[
	if IsShiftKeyDown() and not PlayerInCombat() then return false end
]] .. CLICK_PHASES

local clickHeader = CreateFrame("Frame", nil, UIParent, "SecureHandlerBaseTemplate")
local clicksWrapped = false

local macroPending = false

local function BuildMacro()
	if InCombatLockdown() then
		macroPending = true
		return
	end
	local sac = SacrificeName()
	local summon = SpellName(SUMMON_VOIDWALKER_ID) or L.FALLBACK_SUMMON
	local press = "/cast [pet] " .. sac
	local release = "/cast [nopet][@pet,dead] " .. summon
	for _, b in ipairs({ button, panic }) do
		b:SetAttribute("macro-press", press)
		b:SetAttribute("macro-release", release)
		b:SetAttribute("macro-single", press .. "\n" .. release)
	end
	if not clicksWrapped then
		SecureHandlerWrapScript(button, "OnClick", clickHeader, CLICK_PHASES)
		SecureHandlerWrapScript(panic, "OnClick", clickHeader, PANIC_CLICK)
		clicksWrapped = true
	end
	macroPending = false
end

BINDING_HEADER_WALKERDEAD = "WalkerDead"
_G["BINDING_NAME_CLICK WalkerDeadButton:LeftButton"] = L.BINDING

-- ---------------------------------------------------------------- Panic button
-- Protected buttons cannot be moved, shown or hidden in combat.

local panicPending = false

local function SpellIcon(id)
	if C_Spell and C_Spell.GetSpellTexture then return C_Spell.GetSpellTexture(id) end
	return GetSpellTexture and GetSpellTexture(id)
end

local function IsWarlock()
	local _, class = UnitClass("player")
	return class == "WARLOCK"
end

-- Dragging only out of combat: otherwise a click with a slight mouse movement would
-- count as a drag and the release would not trigger.
local function SetDraggable(draggable)
	if draggable and not WalkerDeadDB.panicLocked then
		panic:RegisterForDrag("LeftButton")
	else
		panic:RegisterForDrag()
	end
end

local function ApplyPanicButton()
	if InCombatLockdown() then
		panicPending = true
		return
	end
	panicPending = false
	local pos = WalkerDeadDB.panicPos
	panic:ClearAllPoints()
	if pos then
		panic:SetPoint(pos.point, UIParent, pos.relPoint, pos.x, pos.y)
	else
		panic:SetPoint("CENTER", UIParent, "CENTER", 0, -140)
	end
	SetDraggable(true)
	panic:SetShown(IsWarlock() and not WalkerDeadDB.panicHidden)
end

local function StopPanicDrag()
	if not panic.dragging then return end
	panic.dragging = false
	panic:StopMovingOrSizing()
	local point, _, relPoint, x, y = panic:GetPoint(1)
	WalkerDeadDB.panicPos = { point = point, relPoint = relPoint, x = x, y = y }
end

local panicIcon = panic:CreateTexture(nil, "ARTWORK")
panicIcon:SetAllPoints()
panicIcon:SetTexture(SpellIcon(SACRIFICE_IDS[1]) or "Interface\\Icons\\Spell_Shadow_SacrificialShield")

panic:SetPushedTexture("Interface\\Buttons\\UI-Quickslot-Depress")
panic:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")

local panicLabel = panic:CreateFontString(nil, "OVERLAY")
panicLabel:SetFont(STANDARD_TEXT_FONT, 14, "THICKOUTLINE")
panicLabel:SetPoint("BOTTOM", 0, 3)
panicLabel:SetTextColor(1, 0.2, 0.2)
panicLabel:SetText(L.PANIC)

panic:SetScript("OnDragStart", function(self)
	if InCombatLockdown() or not IsShiftKeyDown() then return end
	self.dragging = true
	self:StartMoving()
end)
panic:SetScript("OnDragStop", StopPanicDrag)
panic:SetScript("OnEnter", function(self)
	GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
	GameTooltip:AddLine(L.TOOLTIP_TITLE)
	GameTooltip:AddLine(L.TOOLTIP_PRESS, 1, 1, 1)
	GameTooltip:AddLine(L.TOOLTIP_RELEASE, 1, 1, 1)
	if not InCombatLockdown() then
		GameTooltip:AddLine(WalkerDeadDB.panicLocked and L.TOOLTIP_LOCKED or L.TOOLTIP_DRAG, 0.7, 0.7, 0.7)
	end
	GameTooltip:Show()
end)
panic:SetScript("OnLeave", function() GameTooltip:Hide() end)

-- ---------------------------------------------------------------- Screen center

local HOLD_SECONDS, FADE_SECONDS = 3, 1

local center = CreateFrame("Frame", "WalkerDeadCenterFrame", UIParent)
center:SetSize(900, 60)
center:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
center:SetFrameStrata("HIGH")
center:EnableMouse(false)
center:Hide()

local centerText = center:CreateFontString(nil, "OVERLAY")
centerText:SetFont(STANDARD_TEXT_FONT, 28, "THICKOUTLINE")
centerText:SetPoint("CENTER")
centerText:SetJustifyH("CENTER")

local shownAt = 0
center:SetScript("OnUpdate", function(self)
	local age = GetTime() - shownAt
	if age >= HOLD_SECONDS + FADE_SECONDS then
		self:Hide()
	elseif age > HOLD_SECONDS then
		self:SetAlpha(1 - (age - HOLD_SECONDS) / FADE_SECONDS)
	end
end)

local function ShowCenter(msg, color)
	centerText:SetText("|cff" .. color .. msg .. "|r")
	shownAt = GetTime()
	center:SetAlpha(1)
	center:Show()
end

-- ---------------------------------------------------------------- Combat display (secret values)
-- In combat the client returns the pet's health as a "secret value": addons cannot
-- calculate with it or compare it. They may, however, let the game turn it into a color
-- through a color curve and apply that color to a text. There is one text per threshold,
-- and its curve makes it visible only in the matching range.

local combatBands = {
	{ from = 0.10, to = 0.20, r = 1, g = 1,   b = 0, text = L.COMBAT_20 },
	{ from = 0.05, to = 0.10, r = 1, g = 0.5, b = 0, text = L.COMBAT_10 },
	{ from = 0,    to = 0.05, r = 1, g = 0,   b = 0, text = L.COMBAT_5 },
}

local combatOverlay = CreateFrame("Frame", "WalkerDeadCombatFrame", UIParent)
combatOverlay:SetSize(900, 60)
combatOverlay:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
combatOverlay:SetFrameStrata("HIGH")
combatOverlay:EnableMouse(false)
combatOverlay:Hide()

local combatSupported = nil -- nil = unchecked, true/false after the first attempt
local combatError

local function BuildCombatCurves()
	if combatSupported ~= nil then return combatSupported end
	local ok, err = pcall(function()
		assert(C_CurveUtil and C_CurveUtil.CreateColorCurve, "C_CurveUtil.CreateColorCurve is missing")
		assert(UnitHealthPercent, "UnitHealthPercent is missing")
		for _, band in ipairs(combatBands) do
			local curve = C_CurveUtil.CreateColorCurve()
			if curve.SetType and Enum and Enum.LuaCurveType and Enum.LuaCurveType.Step then
				curve:SetType(Enum.LuaCurveType.Step)
			end
			local hidden = CreateColor(band.r, band.g, band.b, 0)
			local shown = CreateColor(band.r, band.g, band.b, 1)
			if band.from > 0 then
				curve:AddPoint(0, hidden)
			end
			curve:AddPoint(band.from, shown)
			curve:AddPoint(band.to, hidden)
			curve:AddPoint(1, hidden)
			band.curve = curve

			local fs = combatOverlay:CreateFontString(nil, "OVERLAY")
			fs:SetFont(STANDARD_TEXT_FONT, 28, "THICKOUTLINE")
			fs:SetPoint("CENTER")
			fs:SetText(band.text)
			fs:SetTextColor(band.r, band.g, band.b, 0)
			band.fs = fs
		end
	end)
	combatSupported = ok
	combatError = not ok and tostring(err) or nil
	return ok
end

local function UpdateCombatOverlay(active)
	if not active or not BuildCombatCurves() then
		combatOverlay:Hide()
		return false
	end
	local ok, err = pcall(function()
		for _, band in ipairs(combatBands) do
			local color = UnitHealthPercent("pet", false, band.curve)
			band.fs:SetTextColor(color:GetRGBA())
		end
	end)
	if not ok then
		combatSupported = false
		combatError = tostring(err)
		combatOverlay:Hide()
		return false
	end
	combatOverlay:Show()
	return true
end

-- ---------------------------------------------------------------- Alarm

local function Alarm(entry, pct)
	local msg = string.format(entry.text, math.floor(pct))
	Print(msg, entry.color)
	ShowCenter(msg, entry.color)
	if entry.pct <= 5 then
		PlaySound(SOUNDKIT and SOUNDKIT.RAID_WARNING or 8959, "Master")
	elseif entry.pct <= 10 then
		PlaySound(SOUNDKIT and SOUNDKIT.ALARM_CLOCK_WARNING_3 or 12889, "Master")
	end
end

local function CheckHealth()
	if sacrificed or not HasVoidwalker() then
		UpdateCombatOverlay(false)
		return
	end
	local pct, secret = PetHealthPct()
	if not secret then UpdateCombatOverlay(false) end
	if secret then
		if UpdateCombatOverlay(true) then return end
		if not secretNoticeShown then
			secretNoticeShown = true
			local msg = string.format(L.HEALTH_HIDDEN, tostring(combatError))
			Print(msg, "ff8000")
			ShowCenter(msg, "ff8000")
		end
		return
	end
	if not pct then return end

	for _, entry in ipairs(THRESHOLDS) do
		if pct > entry.pct + RESET_MARGIN then
			warned[entry.key] = nil
		end
	end
	-- report only the lowest newly reached threshold
	for i = #THRESHOLDS, 1, -1 do
		local entry = THRESHOLDS[i]
		if pct < entry.pct and not warned[entry.key] then
			for j = 1, i do warned[THRESHOLDS[j].key] = true end
			Alarm(entry, pct)
			return
		end
	end
end

-- ---------------------------------------------------------------- Events

local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_LOGIN")
f:RegisterEvent("PLAYER_REGEN_ENABLED")
f:RegisterEvent("PLAYER_REGEN_DISABLED")
f:RegisterEvent("UNIT_PET")
f:RegisterEvent("SPELLS_CHANGED")
f:RegisterUnitEvent("UNIT_HEALTH", "pet")
f:RegisterUnitEvent("UNIT_MAXHEALTH", "pet")
f:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "pet", "player")

f:SetScript("OnEvent", function(_, event, unit, _, spellID)
	if event == "PLAYER_LOGIN" then
		WalkerDeadDB = WalkerDeadDB or {}
		BuildMacro()
		ApplyPanicButton()
		Print(L.LOADED)
	elseif event == "PLAYER_REGEN_ENABLED" then
		secretNoticeShown = false
		if macroPending then BuildMacro() end
		if panicPending then ApplyPanicButton() else SetDraggable(true) end
		CheckHealth()
	elseif event == "PLAYER_REGEN_DISABLED" then
		-- fires just before the combat lockdown, both are still allowed here
		StopPanicDrag()
		SetDraggable(false)
	elseif event == "SPELLS_CHANGED" then
		BuildMacro()
	elseif event == "UNIT_PET" then
		if unit == "player" then
			ResetState()
			CheckHealth()
		end
	elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
		if isSacrifice[spellID] then
			sacrificed = true
			UpdateCombatOverlay(false)
		elseif spellID == SUMMON_VOIDWALKER_ID then
			ResetState()
		end
	else -- UNIT_HEALTH / UNIT_MAXHEALTH
		CheckHealth()
	end
end)

-- ---------------------------------------------------------------- Slash

SLASH_WALKERDEAD1 = "/wd"
SLASH_WALKERDEAD2 = "/walkerdead"
SlashCmdList["WALKERDEAD"] = function(arg)
	arg = (arg or ""):lower()
	if arg == "test" then
		for _, entry in ipairs(THRESHOLDS) do Alarm(entry, entry.pct - 1) end
	elseif arg == "button" or arg == "lock" or arg == "reset" then
		if InCombatLockdown() then
			Print(L.IN_COMBAT, "ff8000")
			return
		end
		if arg == "button" then
			WalkerDeadDB.panicHidden = not WalkerDeadDB.panicHidden
			Print(WalkerDeadDB.panicHidden and L.BUTTON_HIDDEN or L.BUTTON_SHOWN)
		elseif arg == "lock" then
			WalkerDeadDB.panicLocked = not WalkerDeadDB.panicLocked
			Print(WalkerDeadDB.panicLocked and L.BUTTON_LOCKED or L.BUTTON_UNLOCKED)
		else
			WalkerDeadDB.panicPos = nil
			Print(L.BUTTON_RESET)
		end
		ApplyPanicButton()
	elseif arg == "debug" then
		local hp, maxHp = UnitHealth("pet"), UnitHealthMax("pet")
		local secret = IsSecret(hp) or IsSecret(maxHp)
		Print("Pet exists: " .. tostring(UnitExists("pet")) ..
			" | family: " .. tostring(UnitCreatureFamily("pet")) ..
			" | Sacrifice on bar: " .. tostring(PetHasSacrifice()) ..
			" | detected as Voidwalker: " .. tostring(HasVoidwalker()))
		Print("Health: " .. (secret and "SECRET" or (tostring(hp) .. " / " .. tostring(maxHp))) ..
			" | in combat: " .. tostring(InCombatLockdown()) ..
			" | sacrificed: " .. tostring(sacrificed) ..
			" | Sacrifice name: " .. SacrificeName())
		Print("Combat display (color curve): " .. tostring(BuildCombatCurves()) ..
			(combatError and (" | error: " .. combatError) or ""))
	else
		local pct = PetHealthPct()
		if HasVoidwalker() then
			Print(string.format(L.ACTIVE, pct and (math.floor(pct) .. " %") or L.UNKNOWN))
		else
			Print(L.NOT_ACTIVE)
		end
		Print(L.HELP_TEST)
		Print(L.HELP_BUTTON)
	end
end
