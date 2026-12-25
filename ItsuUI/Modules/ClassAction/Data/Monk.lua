-- Monk alerts, all ids checked against 12.1.7 (71586) spell data
--
-- kind   cast (default): counted off your own casts. gain / spend are cast id -> amount
--        glow: up while blizzard glows one of the glow ids on your bar
--        show: blizzard draws the real buff (aura id) in the buff row
-- buff   the buff itself, small in the corner of every icon (and the name in /ca)
-- press  every button that uses the buff, one big icon each. none = the buff shows big
-- talent has to be known to load, a table means any of them
-- tweaks extra talents that change gain / max / dur / buff when you have them
-- note   extra line for the /ca list

local _, ns = ...
ns.caAlerts = ns.caAlerts or {}

local ALL = "all"
local BREW, MIST, WIND = 1, 2, 3

-- buttons
local TP, BOK, BOK_BRM, KS, PB = 100780, 100784, 205523, 121253, 119582
local CB, CI, FORT, EK, CELLAR, BOF = 322507, 1241059, 115203, 325153, 1263438, 115181
local SCK, SCK_BRM, RSK, RWK, VIV, SHEILUN = 101546, 322729, 107428, 467307, 116670, 399491
local EM, REM, TFT = 124682, 115151, 116680
local YULON, CHIJI, XUEN, NIUZAO, CONDUIT, UNITY = 322118, 325197, 123904, 132578, 443028, 443591
local SOTWL, WDP, FOF, ZENITH, STOMP, KARMA = 392983, 152175, 113656, 1249625, 1272696, 122470

ns.caAlerts.MONK = {
    ---------------------------------------------------------------------------
    -- brewmaster
    ---------------------------------------------------------------------------
    { key = "brm_combo", spec = BREW, talent = 196736, buff = 228563, press = { KS, TP },
      gain = { [BOK_BRM] = 1 }, spend = { [KS] = ALL, [TP] = ALL }, dur = 15 },
    { key = "brm_energy", spec = BREW, talent = { 1271048, 1270958 }, buff = 1270990, press = { TP, VIV },
      spend = { [TP] = ALL, [VIV] = ALL }, max = 6, dur = 30,
      tweaks = {
          { talent = 1271048, gain = { [KS] = 1 } },          -- potential energy
          { talent = 1270958, gain = { [CB] = 2, [CI] = 2 } }, -- harmonic surge
      } },
    { key = "brm_fuel", spec = BREW, talent = 1262017, buff = 1262035, press = { KS },
      gain = { [EK] = 2 }, spend = { [KS] = 1 }, max = 2, dur = 20 },
    { key = "brm_cellar", spec = BREW, talent = 1262329, buff = 1262768, press = { CELLAR },
      gain = { [EK] = 1 }, spend = { [CELLAR] = ALL }, dur = 20 },
    { key = "brm_potato", spec = BREW, talent = 1296617, buff = 1301477, press = { KS },
      gain = { [BOF] = 1 }, spend = { [KS] = ALL }, dur = 12, note = "12.1 tier set 2 piece" },
    { key = "brm_charred", spec = BREW, talent = 386965, buff = 386963, press = { BOK_BRM, SCK_BRM },
      gain = { [BOF] = 1 }, dur = 8, note = "not used up, they hit harder while it lasts" },
    { key = "brm_purified", spec = BREW, talent = CB, buff = 325092, press = { CB },
      gain = { [PB] = 1 }, spend = { [CB] = ALL }, max = 6, dur = 15 },
    { key = "brm_vivify", spec = BREW, talent = 388812, buff = 392883, press = { VIV },
      gain = { [KS] = 1 }, spend = { [VIV] = ALL }, dur = 20 },
    { key = "brm_stagger", spec = BREW, kind = "glow", buff = 1260619, press = { PB }, glow = { PB } },

    { key = "brm_counter", spec = BREW, kind = "show", talent = 383785, aura = 383800, buff = 383800, press = { TP, SCK_BRM } },
    { key = "brm_barrel", spec = BREW, kind = "show", talent = 1265129, aura = 1265307, buff = 1265307, press = { KS } },
    { key = "brm_flames", spec = BREW, kind = "show", talent = 1263353, aura = 1263641, buff = 1263641 },
    { key = "brm_press", spec = BREW, kind = "show", talent = 418359, aura = 418361, buff = 418361, stacks = true,
      note = "free Tiger Palm fires by itself at 10" },
    { key = "brm_flurry", spec = BREW, kind = "show", talent = 450615, aura = 451021, buff = 451021, press = { KS }, stacks = true },
    { key = "brm_ready", spec = BREW, kind = "show", talent = 1262603, aura = 1262605, buff = 1262605, stacks = true },
    { key = "brm_elixir", spec = BREW, kind = "show", talent = 455139, aura = 455179, buff = 455179 },

    -- defensive windows
    { key = "brm_cb", spec = BREW, talent = CB, buff = CB, gain = { [CB] = 1 }, dur = 8 },
    { key = "brm_ci", spec = BREW, talent = CI, buff = CI, gain = { [CI] = 1 }, dur = 16 },
    { key = "brm_cocoon", spec = BREW, talent = 451029, buff = 451299, gain = { [FORT] = 1 }, dur = 10 },
    { key = "brm_awaken", spec = BREW, talent = 1262628, buff = 1263631, gain = { [PB] = 1 }, dur = 15 },
    { key = "brm_mantra", spec = BREW, talent = 451036, buff = 451253, gain = { [PB] = 1 }, dur = 8 },
    { key = "brm_niuzao", spec = BREW, talent = NIUZAO, buff = NIUZAO, gain = { [NIUZAO] = 1 }, dur = 25 },

    ---------------------------------------------------------------------------
    -- mistweaver
    ---------------------------------------------------------------------------
    { key = "mw_teachings", spec = MIST, buff = 202090, press = { BOK },
      gain = { [TP] = 1 }, spend = { [BOK] = ALL }, max = 4, dur = 20,
      tweaks = {
          { talent = 388779, gain = { [TP] = 2 } },    -- way of the crane
          { talent = 343655, gain = { [CHIJI] = 4 } }, -- celestial harmony
      } },
    { key = "mw_tft", spec = MIST, talent = TFT, buff = TFT, press = { EM, REM, RSK },
      gain = { [TFT] = 1 }, spend = { [EM] = 1, [REM] = 1, [RSK] = 1, [RWK] = 1 }, dur = 30,
      tweaks = { { talent = 197895, gain = { [TFT] = 2 }, max = 2 } } }, -- focused thunder
    { key = "mw_vivify", spec = MIST, talent = { 388812, 1266734 }, buff = 392883, press = { VIV, SHEILUN },
      spend = { [VIV] = ALL, [SHEILUN] = ALL }, dur = 20,
      tweaks = {
          { talent = 388812, gain = { [RSK] = 1, [RWK] = 1 } },          -- vivacious vivification
          { talent = 1266734, gain = { [EM] = 1 }, buff = 1266735 },     -- serene surge
      } },
    { key = "mw_energy", spec = MIST, talent = { 1271048, 1270958 }, buff = 1270990, press = { TP, VIV },
      spend = { [TP] = ALL, [VIV] = ALL }, max = 6, dur = 30,
      tweaks = {
          { talent = 1271048, gain = { [RSK] = 1, [RWK] = 1 } },
          { talent = 1270958, gain = { [TFT] = 2 } },
      } },
    { key = "mw_courage", spec = MIST, talent = 443087, buff = 460127, press = { TP, VIV },
      gain = { [YULON] = 1, [CHIJI] = 1 }, spend = { [TP] = ALL, [VIV] = ALL }, dur = 30 },
    { key = "mw_harmony", spec = MIST, talent = 450508, buff = 450711, gain = { [TFT] = 1 }, dur = 10 },
    { key = "mw_serpent", spec = MIST, talent = 443294, buff = 443421, gain = { [TFT] = 1 }, dur = 8,
      note = "cooldowns come back 75% faster" },

    { key = "mw_zenpulse", spec = MIST, kind = "glow", talent = 446326, buff = 446334, press = { VIV, SHEILUN }, glow = { VIV, SHEILUN } },
    { key = "mw_chiji", spec = MIST, kind = "glow", talent = 438439, buff = 438443, press = { SCK }, glow = { SCK } },
    { key = "mw_ox", spec = MIST, kind = "glow", talent = 443110, buff = 443112, press = { EM }, glow = { EM } },

    { key = "mw_spiritfont", spec = MIST, kind = "show", talent = 1260511, aura = 1260565, buff = 1260565, press = { EM }, stacks = true },
    { key = "mw_life_viv", spec = MIST, kind = "show", talent = 197915, aura = 197916, buff = 197916, press = { VIV, SHEILUN } },
    { key = "mw_life_em", spec = MIST, kind = "show", talent = 197915, aura = 197919, buff = 197919, press = { EM, RSK } },
    { key = "mw_chiwave", spec = MIST, kind = "show", talent = 450391, aura = 450380, buff = 450380, press = { RSK, VIV, SHEILUN } },
    { key = "mw_avatar", spec = MIST, kind = "show", talent = 1262667, aura = 1238904, buff = 1238904 },
    { key = "mw_cocoon", spec = MIST, kind = "show", talent = 116849, aura = 116849, buff = 116849, note = "only when it's on you" },
    { key = "mw_dome", spec = MIST, kind = "show", aura = 205655, buff = 205655 },

    -- windows
    { key = "mw_yulon", spec = MIST, talent = YULON, buff = YULON, gain = { [YULON] = 1 }, dur = 25,
      tweaks = { { talent = 388212, dur = 12 } } }, -- gift of the celestials
    { key = "mw_chiji_up", spec = MIST, talent = CHIJI, buff = CHIJI, gain = { [CHIJI] = 1 }, dur = 25,
      tweaks = { { talent = 388212, dur = 12 } } },

    ---------------------------------------------------------------------------
    -- windwalker
    ---------------------------------------------------------------------------
    { key = "ww_teachings", spec = WIND, buff = 202090, press = { BOK },
      gain = { [TP] = 1 }, spend = { [BOK] = ALL }, max = 4, dur = 20,
      tweaks = { { talent = 451529, gain = { [SOTWL] = 4, [WDP] = 4 }, max = 8 } } }, -- knowledge of the broken temple
    { key = "ww_conduit", spec = WIND, talent = 1248989, buff = 1248992, press = { CONDUIT },
      gain = { [XUEN] = 1 }, spend = { [CONDUIT] = ALL }, dur = 60 },
    { key = "ww_courage", spec = WIND, talent = 443087, buff = 460127, press = { TP },
      gain = { [XUEN] = 1 }, spend = { [TP] = ALL }, dur = 30 },
    { key = "ww_serpent", spec = WIND, talent = 443294, buff = 443421, gain = { [SOTWL] = 1, [WDP] = 1 }, dur = 8,
      note = "cooldowns come back 75% faster" },
    { key = "ww_avatar", spec = WIND, talent = 1262667, buff = 1238904, gain = { [ZENITH] = 1 }, dur = 4 },

    { key = "ww_bok", spec = WIND, kind = "glow", talent = { 137384, 443110 }, buff = 116768, press = { BOK }, glow = { BOK },
      note = "Strength of the Black Ox lights the same button" },
    { key = "ww_chiji", spec = WIND, kind = "glow", talent = 325201, buff = 325202, press = { SCK }, glow = { SCK } },
    { key = "ww_rwk", spec = WIND, kind = "glow", talent = 1250566, buff = 1250554, press = { RWK }, glow = { RWK, RSK } },

    { key = "ww_wisdom", spec = WIND, kind = "show", talent = 121817, aura = 129914, buff = 129914, press = { TP } },
    { key = "ww_stomp", spec = WIND, kind = "show", talent = 1272694, aura = 1291484, buff = 1291484, press = { STOMP }, stacks = true },
    { key = "ww_flurry", spec = WIND, kind = "show", talent = 450615, aura = 451021, buff = 451021, press = { FOF }, stacks = true },
    { key = "ww_rhythm", spec = WIND, kind = "show", talent = 1296624, aura = 1297033, buff = 1297033, press = { RSK, SCK }, stacks = true,
      note = "12.1 tier set 4 piece" },
    { key = "ww_thunder", spec = WIND, kind = "show", talent = 392985, aura = 393565, buff = 393565, stacks = true,
      note = "each melee hit uses one" },
    { key = "ww_ready", spec = WIND, kind = "show", talent = 1262603, aura = 1262605, buff = 1262605, stacks = true },
    { key = "ww_momentum", spec = WIND, kind = "show", talent = 451294, aura = 451298, buff = 451298 },

    -- windows
    { key = "ww_zenith", spec = WIND, talent = ZENITH, buff = ZENITH, gain = { [ZENITH] = 1 }, dur = 15,
      tweaks = { { talent = 391370, dur = 20 } } }, -- drinking horn cover
    { key = "ww_karma", spec = WIND, talent = KARMA, buff = 125174, gain = { [KARMA] = 1 }, dur = 10 },
    { key = "ww_xuen", spec = WIND, talent = XUEN, buff = XUEN, gain = { [XUEN] = 1 }, dur = 20 },

    ---------------------------------------------------------------------------
    -- any spec, talents sort out who gets them
    ---------------------------------------------------------------------------
    { key = "fort", talent = FORT, buff = 120954, gain = { [FORT] = 1 }, dur = 15 },
    { key = "niuzao_prot", talent = 442747, buff = 442749, gain = { [FORT] = 1 }, dur = 15 },
    { key = "sanctuary", talent = 443059, buff = 448508, gain = { [CONDUIT] = 1 }, dur = 12 },
    { key = "unity", kind = "glow", talent = 443589, buff = 443592, press = { UNITY }, glow = { CONDUIT, UNITY } },
    { key = "steel", kind = "show", talent = 450991, aura = 451214, buff = 451214 },
    { key = "predict", kind = "show", talent = 450992, aura = 451230, buff = 451230 },
}
