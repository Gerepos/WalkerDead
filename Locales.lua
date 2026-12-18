-- Localization. English is the default; other languages override single strings.

local _, ns = ...

local L = {
	-- used only if the client does not return the spell names
	FALLBACK_SACRIFICE = "Sacrifice",
	FALLBACK_SUMMON = "Summon Voidwalker",

	WARN_20 = "Voidwalker below 20 %% (%d %%)",
	WARN_10 = "Voidwalker below 10 %% (%d %%) - get ready to sacrifice!",
	WARN_5 = "VOIDWALKER BELOW 5 %% (%d %%) - SACRIFICE NOW!",
	COMBAT_20 = "Voidwalker below 20 %",
	COMBAT_10 = "Voidwalker below 10 % - get ready to sacrifice!",
	COMBAT_5 = "VOIDWALKER BELOW 5 % - SACRIFICE NOW!",
	HEALTH_HIDDEN = "The game hides the Voidwalker's health in combat - no warning possible! (%s)",

	BINDING = "Panic: sacrifice / resummon Voidwalker",
	PANIC = "PANIC",
	TOOLTIP_TITLE = "WalkerDead - panic button",
	TOOLTIP_PRESS = "Press: sacrifice the Voidwalker",
	TOOLTIP_RELEASE = "Release: summon a new Voidwalker",
	TOOLTIP_LOCKED = "Locked (/wd lock)",
	TOOLTIP_DRAG = "Shift + drag to move",

	LOADED = "loaded. Use the panic button or set a key under Key Bindings > AddOns > WalkerDead. Help: /wd",
	ACTIVE = "Voidwalker active, health: %s",
	UNKNOWN = "unknown",
	NOT_ACTIVE = "No Voidwalker active.",
	HELP_TEST = "/wd test - show the warnings | /wd debug - diagnostics",
	HELP_BUTTON = "/wd button - show or hide the panic button | /wd lock - lock or unlock | /wd reset - reset position",
	IN_COMBAT = "The panic button cannot be changed in combat.",
	BUTTON_HIDDEN = "Panic button hidden.",
	BUTTON_SHOWN = "Panic button shown.",
	BUTTON_LOCKED = "Panic button locked.",
	BUTTON_UNLOCKED = "Panic button can be moved.",
	BUTTON_RESET = "Panic button position reset.",
}

if GetLocale() == "deDE" then
	L.FALLBACK_SACRIFICE = "Opferung"
	L.FALLBACK_SUMMON = "Leerwandler beschwören"

	L.WARN_20 = "Leerwandler unter 20 %% (%d %%)"
	L.WARN_10 = "Leerwandler unter 10 %% (%d %%) - Opferung bereithalten!"
	L.WARN_5 = "LEERWANDLER UNTER 5 %% (%d %%) - JETZT OPFERN!"
	L.COMBAT_20 = "Leerwandler unter 20 %"
	L.COMBAT_10 = "Leerwandler unter 10 % - Opferung bereithalten!"
	L.COMBAT_5 = "LEERWANDLER UNTER 5 % - JETZT OPFERN!"
	L.HEALTH_HIDDEN = "Das Spiel verbirgt das Leben des Leerwandlers im Kampf - keine Warnung möglich! (%s)"

	L.BINDING = "Panik: Leerwandler opfern / neu beschwören"
	L.PANIC = "PANIK"
	L.TOOLTIP_TITLE = "WalkerDead - Panikknopf"
	L.TOOLTIP_PRESS = "Drücken: Leerwandler opfern"
	L.TOOLTIP_RELEASE = "Loslassen: Leerwandler neu beschwören"
	L.TOOLTIP_LOCKED = "Fixiert (/wd lock)"
	L.TOOLTIP_DRAG = "Umschalt + Ziehen zum Verschieben"

	L.LOADED = "geladen. Nutze den Panikknopf oder belege eine Taste unter Tastaturbelegung > AddOns > WalkerDead. Hilfe: /wd"
	L.ACTIVE = "Leerwandler aktiv, Leben: %s"
	L.UNKNOWN = "unbekannt"
	L.NOT_ACTIVE = "Kein Leerwandler aktiv."
	L.HELP_TEST = "/wd test - Warnungen anzeigen | /wd debug - Diagnose"
	L.HELP_BUTTON = "/wd button - Panikknopf ein- oder ausblenden | /wd lock - fixieren oder lösen | /wd reset - Position zurücksetzen"
	L.IN_COMBAT = "Der Panikknopf lässt sich im Kampf nicht ändern."
	L.BUTTON_HIDDEN = "Panikknopf ausgeblendet."
	L.BUTTON_SHOWN = "Panikknopf eingeblendet."
	L.BUTTON_LOCKED = "Panikknopf fixiert."
	L.BUTTON_UNLOCKED = "Panikknopf verschiebbar."
	L.BUTTON_RESET = "Position des Panikknopfs zurückgesetzt."
end

ns.L = L
