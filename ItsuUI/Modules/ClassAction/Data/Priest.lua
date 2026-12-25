-- Priest alerts, all ids checked against 12.1.7 (71586) spell data
-- same fields as Monk.lua. hero trees: oracle (disc, holy), voidweaver (disc, shadow), archon (holy, shadow)

local _, ns = ...
ns.caAlerts = ns.caAlerts or {}

local ALL = "all"
local DISC, HOLY, SHADOW = 1, 2, 3

-- buttons
local PWS, VSHIELD, PEN, DARKREP, RAD, EVANG = 17, 1253593, 47540, 400169, 194509, 472433
local MB, VB, SMITE, FH, SMEND, BENED, LOF = 8092, 450983, 585, 2061, 186263, 1262763, 73325
local POH, POM, HFIRE, CHASTISE, HALO_HOLY, HALO_SP = 596, 33076, 14914, 88625, 120517, 120644
local MF, MFI, SWM, VF, VV, DISP, VE = 15407, 391403, 335467, 228260, 1242173, 47585, 15286
local APOTH, HYMN, GSPIRIT, PI, DP, FADE, PSUP, BARRIER = 200183, 64843, 47788, 10060, 19236, 586, 33206, 62618

ns.caAlerts.PRIEST = {
    ---------------------------------------------------------------------------
    -- discipline
    ---------------------------------------------------------------------------
    -- harsh discipline
    { key = "disc_harsh", spec = DISC, talent = 373180, buff = 373183, press = { PEN, DARKREP },
      gain = { [RAD] = 1 }, spend = { [PEN] = 1, [DARKREP] = 1 }, max = 2, dur = 30 },
    -- master the darkness, mind blast pick
    { key = "disc_darkness_mb", spec = DISC, talent = 1253827, buff = 1253591, press = { PWS },
      gain = { [MB] = 1 }, spend = { [PWS] = 1, [VSHIELD] = 1 }, max = 2, dur = 30,
      note = "Power Word: Shield turns into Void Shield" },
    -- dark transference
    { key = "disc_transference", spec = DISC, talent = 1296578, buff = 1307795, press = { PWS },
      gain = { [MB] = 1 }, spend = { [PWS] = ALL, [VSHIELD] = ALL }, dur = 30, note = "12.1 tier set 4 piece" },
    { key = "disc_evang", spec = DISC, kind = "glow", talent = EVANG, buff = EVANG, press = { RAD }, glow = { RAD },
      note = "next 2 Radiance are instant" },

    -- master the darkness, penance pick
    { key = "disc_darkness", spec = DISC, kind = "show", talent = 1253590, aura = 1253591, buff = 1253591, press = { PWS }, stacks = true,
      note = "Power Word: Shield turns into Void Shield" },
    { key = "disc_weal", spec = DISC, kind = "show", talent = 390786, aura = 390787, buff = 390787, press = { PWS }, stacks = true },
    -- power of the dark side. its glow is on the penance channel ids, not the button
    { key = "disc_darkside", spec = DISC, kind = "show", talent = 198068, aura = 198069, buff = 198069, press = { PEN, DARKREP } },
    -- voidweaver, rift time grows w/ darkening horizon so let blizz draw it
    { key = "disc_rift", spec = DISC, kind = "show", talent = 450405, aura = 450193, buff = 450193, press = { SMITE },
      note = "Smite is Void Blast while the rift is up" },

    -- windows
    { key = "disc_archangel", spec = DISC, talent = 197862, buff = 81700, gain = { [EVANG] = 1 }, dur = 18 },
    { key = "disc_painsup", spec = DISC, kind = "show", talent = PSUP, aura = PSUP, buff = PSUP, note = "only when it's on you" },
    { key = "disc_barrier", spec = DISC, kind = "show", talent = BARRIER, aura = 81782, buff = 81782, note = "while you stand in it" },

    ---------------------------------------------------------------------------
    -- holy
    ---------------------------------------------------------------------------
    -- lightweaver, each prayer of healing eats one
    { key = "holy_lightweaver", spec = HOLY, talent = 390992, buff = 390993, press = { POH },
      gain = { [FH] = 1, [BENED] = 1 }, spend = { [POH] = 1 }, max = 4, dur = 20 },
    -- empyreal blaze
    { key = "holy_blaze", spec = HOLY, talent = 372616, buff = 372617, press = { HFIRE },
      gain = { [CHASTISE] = 2 }, spend = { [HFIRE] = 1 }, max = 2, dur = 30 },
    -- epiphany
    { key = "holy_epiphany", spec = HOLY, kind = "glow", talent = 414553, buff = 414556, press = { POM }, glow = { POM } },
    -- divinity, off apotheosis
    { key = "holy_divinity", spec = HOLY, kind = "glow", talent = 1215241, buff = 1216314, press = { POH }, glow = { POH } },

    { key = "holy_benediction", spec = HOLY, kind = "show", talent = 1262755, aura = 1262766, buff = 1262766, press = { FH }, stacks = true,
      note = "Flash Heal turns into Benediction" },
    { key = "holy_image", spec = HOLY, kind = "show", talent = 392988, aura = 405963, buff = 405963, stacks = true },
    -- archon
    { key = "holy_surge", spec = HOLY, talent = 453109, buff = 453112, gain = { [HALO_HOLY] = 1 }, dur = 10,
      tweaks = { { talent = 1272308, dur = 15 } }, -- energy conservation
      note = "a Halo goes out every 5 sec" },
    { key = "holy_potency", spec = HOLY, kind = "show", talent = 454001, aura = 454002, buff = 454002, press = { APOTH }, stacks = true,
      note = "seconds added to your next Apotheosis" },

    -- windows
    { key = "holy_apoth", spec = HOLY, talent = APOTH, buff = APOTH, gain = { [APOTH] = 1 }, dur = 20,
      tweaks = { { talent = 1215245, dur = 32 } } }, -- eternal sanctity
    { key = "holy_hymn", spec = HOLY, talent = HYMN, buff = 64844, gain = { [HYMN] = 1 }, dur = 20,
      note = "healing taken goes up while it lasts" },
    { key = "holy_gs_self", spec = HOLY, kind = "show", talent = GSPIRIT, aura = GSPIRIT, buff = GSPIRIT, note = "only when it's on you" },

    ---------------------------------------------------------------------------
    -- shadow
    ---------------------------------------------------------------------------
    { key = "sp_insight", spec = SHADOW, kind = "glow", talent = { 375888, 450138 }, buff = 375981, press = { MB }, glow = { MB, VB } },
    { key = "sp_devourer", spec = SHADOW, kind = "glow", talent = 373202, buff = 373204, press = { SWM }, glow = { SWM } },
    -- manifested power (archon), every halo
    { key = "sp_mfi", spec = SHADOW, kind = "glow", talent = 453783, buff = 391401, press = { MF }, glow = { MF, MFI },
      note = "Mind Flay turns into Mind Flay: Insanity" },
    { key = "sp_volley", spec = SHADOW, kind = "glow", talent = VF, buff = 1242171, press = { VF }, glow = { VV },
      note = "Voidform button turns into Void Volley" },

    { key = "sp_rift", spec = SHADOW, kind = "show", talent = 450405, aura = 450193, buff = 450193, press = { MB },
      note = "Mind Blast is Void Blast while it's up" },
    { key = "sp_voidheart", spec = SHADOW, kind = "show", talent = 449880, aura = 449887, buff = 449887 },
    { key = "sp_psyche", spec = SHADOW, kind = "show", talent = 391090, aura = 391092, buff = 391092, press = { MB }, stacks = true },
    { key = "sp_resonant", spec = SHADOW, kind = "show", talent = 453845, aura = 453850, buff = 453850, stacks = true },
    { key = "sp_potency", spec = SHADOW, kind = "show", talent = 454001, aura = 454002, buff = 454002, press = { VF }, stacks = true,
      note = "stored seconds go on your next Voidform" },
    -- idol of yogg-saron
    { key = "sp_thing", spec = SHADOW, kind = "show", talent = 373273, aura = 373277, buff = 373277 },
    { key = "sp_yshaarj", spec = SHADOW, kind = "show", talent = 373310, aura = 373316, buff = 373316, note = "up while a fiend is out" },

    -- windows
    -- { key = "sp_voidform", spec = SHADOW, talent = VF, buff = 194249, gain = { [VF] = 1 }, dur = 20 },
    -- ancient madness + sustained potency stretch it, so blizz draws it
    { key = "sp_voidform", spec = SHADOW, kind = "show", talent = VF, aura = 194249, buff = 194249 },
    { key = "sp_surge", spec = SHADOW, talent = 453109, buff = 453113, gain = { [HALO_SP] = 1 }, dur = 10,
      tweaks = { { talent = 1272308, dur = 15 } } }, -- energy conservation
    { key = "sp_dispersion", spec = SHADOW, talent = DISP, buff = DISP, gain = { [DISP] = 1 }, dur = 6,
      tweaks = { { talent = 453729, dur = 8 } } }, -- heightened alteration
    { key = "sp_embrace", spec = SHADOW, talent = VE, buff = VE, gain = { [VE] = 1 }, dur = 12 },

    ---------------------------------------------------------------------------
    -- any spec, talents sort it out
    ---------------------------------------------------------------------------
    { key = "surge", kind = "glow", talent = 109186, buff = 114255, press = { FH, SMEND }, glow = { FH, SMEND, BENED },
      note = "Spiritwell lets Prayer of Healing use it too" },
    -- oracle
    { key = "save_day", kind = "glow", talent = 440669, buff = 458650, press = { LOF }, glow = { LOF } },
    -- twins of the sun priestess puts it on you too, so this covers both
    { key = "pi", kind = "show", talent = PI, aura = PI, buff = PI, note = "only when it's on you" },
    { key = "desperate", talent = DP, buff = DP, gain = { [DP] = 1 }, dur = 10,
      tweaks = { { talent = 458718, dur = 20 } } }, -- desperate measures
    -- fade is only a defensive w/ translucent image
    { key = "fade", talent = 373446, buff = 373447, gain = { [FADE] = 1 }, dur = 8 },
    { key = "bulwark", kind = "show", talent = 108945, aura = 114214, buff = 114214 },
    { key = "prot_light", kind = "show", talent = 193063, aura = 193065, buff = 193065, note = "after a Flash Heal on yourself" },
    { key = "twist", kind = "show", talent = 390972, aura = 390978, buff = 390978 },
}
