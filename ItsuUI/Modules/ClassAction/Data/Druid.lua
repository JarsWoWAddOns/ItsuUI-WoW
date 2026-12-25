-- Druid alerts, all ids checked against 12.1.7 (71586) spell data
-- same fields as Monk.lua. hero trees: keeper of the grove (bal, resto), elune's chosen (bal, guardian),
-- druid of the claw (feral, guardian), wildstalker (feral, resto)

local _, ns = ...
ns.caAlerts = ns.caAlerts or {}

local ALL = "all"
local BAL, FERAL, GUARD, RESTO = 1, 2, 3, 4

-- buttons. some specs have their own copy of a spell, the engine drops the ones you dont know
local WRATH_BAL, STARFIRE_BAL, SS, SF, WRATH, STARFIRE = 190984, 194153, 78674, 191034, 5176, 197628
local SOLAR, LUNAR, CA, CA_OS, INC_BAL, INC_BAL_OS = 1233346, 1233272, 194223, 383410, 102560, 390414
local CONVOKE, FON, FOE = 391528, 205636, 202770
local SHRED, RAKE, RIP, FB, PW, MAIM = 5221, 1822, 1079, 22568, 285381, 22570
local SWIPE, SWIPE_CAT, MANGLE, THRASH, MAUL, RAZE, MOONFIRE = 213764, 106785, 33917, 77758, 6807, 400254, 8921
local RAVAGE_BEAR, RAVAGE_CAT, CAT, BEAR, PROWL, PROWL_INC = 441605, 441591, 768, 5487, 5215, 102547
local TF, BERSERK_FERAL, INC_FERAL, BERSERK_GUARD, INC_GUARD = 5217, 106951, 102543, 50334, 102558
local IRONFUR, FR, BARK, SI, BFUR, BEAM, SROAR, WGUARD = 192081, 22842, 22812, 61336, 155835, 204066, 1253799, 1269658
local REGROWTH, REJUV, SWIFTMEND, WGROWTH, NS, IRONBARK, TOL = 8936, 774, 18562, 48438, 132158, 102342, 33891
local ROOTS, REBIRTH, MOTW, SKULL, SYMBIO, INNERVATE = 339, 20484, 1126, 106839, 474750, 29166

ns.caAlerts.DRUID = {
    ---------------------------------------------------------------------------
    -- balance
    ---------------------------------------------------------------------------
    -- eclipse, the other one ends it
    { key = "bal_solar", spec = BAL, talent = 1239669, buff = 48517, press = { WRATH_BAL },
      gain = { [SOLAR] = 1 }, spend = { [LUNAR] = ALL }, dur = 15, note = "not used up, Wrath hits harder while it lasts" },
    { key = "bal_lunar", spec = BAL, talent = 1239669, buff = 48518, press = { STARFIRE_BAL },
      gain = { [LUNAR] = 1 }, spend = { [SOLAR] = ALL }, dur = 15, note = "not used up, Starfire hits harder while it lasts" },
    -- ascendant eclipses
    { key = "bal_asc_fires", spec = BAL, talent = 1261564, buff = 1263363, press = { WRATH_BAL, STARFIRE_BAL },
      gain = { [SOLAR] = 1, [LUNAR] = 1 }, spend = { [WRATH_BAL] = ALL, [STARFIRE_BAL] = ALL }, dur = 15 },
    -- astral communion
    { key = "bal_communion", spec = BAL, talent = 450598, buff = 450599, press = { SS, SF },
      gain = { [SOLAR] = 1, [LUNAR] = 1 }, spend = { [SS] = ALL, [SF] = ALL }, dur = 15 },
    -- dream burst (keeper)
    { key = "bal_dreamburst", spec = BAL, talent = 433831, buff = 433832, press = { WRATH_BAL, STARFIRE_BAL },
      gain = { [FON] = 3 }, spend = { [WRATH_BAL] = 1, [STARFIRE_BAL] = 1 }, max = 3, dur = 30,
      tweaks = { { talent = 434220, gain = { [FON] = 4 }, max = 4 } } }, -- power of the dream
    -- elune's chosen / keeper, eclipse calls a dryad
    { key = "bal_dryad", spec = BAL, talent = 1264614, buff = 1264618, gain = { [SOLAR] = 1, [LUNAR] = 1 }, dur = 8 },
    { key = "bal_cenarius", spec = BAL, talent = 455797, buff = 455801, gain = { [SOLAR] = 1, [LUNAR] = 1 }, dur = 6 },

    -- starweaver + touch the cosmos light the same buttons, one alert per button
    { key = "bal_free_ss", spec = BAL, kind = "glow", talent = { 393940, 450356 }, buff = 450360, press = { SS }, glow = { SS },
      tweaks = { { talent = 393940, buff = 393944 } }, -- starweaver's weft
      note = "free Starsurge" },
    { key = "bal_free_sf", spec = BAL, kind = "glow", talent = { 393940, 450356 }, buff = 450360, press = { SF }, glow = { SF },
      tweaks = { { talent = 393940, buff = 393942 } }, -- starweaver's warp
      note = "free Starfall" },

    -- starfire glows for 3 diff procs, so these get drawn by blizz
    { key = "bal_owlkin", spec = BAL, kind = "show", talent = 231042, aura = 157228, buff = 157228, press = { STARFIRE_BAL },
      note = "moonkin form only" },
    { key = "bal_umbral", spec = BAL, kind = "show", talent = 393760, aura = 393763, buff = 393763, press = { WRATH_BAL, STARFIRE_BAL },
      note = "only counts during an Eclipse" },
    { key = "bal_dreamstate", spec = BAL, kind = "show", talent = 450347, aura = 450346, buff = 450346, press = { WRATH_BAL, STARFIRE_BAL }, stacks = true },
    { key = "bal_challenge", spec = BAL, kind = "show", talent = 1240283, aura = 1240285, buff = 1240285, press = { WRATH_BAL, STARFIRE_BAL } },
    { key = "bal_asc_stars", spec = BAL, kind = "show", talent = 1261564, aura = 1263382, buff = 1263382, press = { SS, SF }, stacks = true },
    -- starlord stacks dont refresh the timer, cast rules would
    { key = "bal_starlord", spec = BAL, kind = "show", talent = 202345, aura = 279709, buff = 279709, stacks = true },
    { key = "bal_solstice", spec = BAL, kind = "show", talent = 343647, aura = 343648, buff = 343648 },

    -- windows. one alert for ca, incarnation replaces it
    { key = "bal_ca", spec = BAL, talent = 395022, buff = CA,
      gain = { [CA] = 1, [CA_OS] = 1, [INC_BAL] = 1, [INC_BAL_OS] = 1 }, dur = 15,
      tweaks = {
          { talent = 390378, buff = CA_OS },             -- orbital strike
          { talent = 394013, buff = INC_BAL, dur = 20 }, -- incarnation: chosen of elune
      } },
    { key = "bal_convoke", spec = BAL, talent = CONVOKE, buff = CONVOKE, gain = { [CONVOKE] = 1 }, dur = 4,
      tweaks = {
          { talent = 393991, dur = 3 }, -- elune's guidance
          { talent = 429536, dur = 5 }, -- astral insight
      } },
    { key = "bal_foe", spec = BAL, talent = FOE, buff = FOE, gain = { [FOE] = 1 }, dur = 8 },
    { key = "bal_treants", spec = BAL, talent = FON, buff = FON, gain = { [FON] = 1 }, dur = 10,
      tweaks = {
          { talent = 428731, buff = 428735, gain = { [FON] = 3 }, max = 3 }, -- harmony of the grove
          { talent = 429215, dur = 14 },                                     -- bounteous bloom
      } },

    ---------------------------------------------------------------------------
    -- feral
    ---------------------------------------------------------------------------
    -- tiger's tenacity
    { key = "fer_tenacity", spec = FERAL, talent = 391872, buff = 391873, press = { FB, RIP, PW },
      gain = { [TF] = 3 }, spend = { [FB] = 1, [RIP] = 1, [PW] = 1, [MAIM] = 1 }, max = 3, dur = 15 },
    -- incarnation gives one prowl in combat
    { key = "fer_incarn_prowl", spec = FERAL, talent = INC_FERAL, buff = 252071, press = { PROWL },
      gain = { [INC_FERAL] = 1 }, spend = { [PROWL] = ALL, [PROWL_INC] = ALL }, dur = 30 },
    -- wildpower surge (dotc), cat side
    { key = "fer_ursine", spec = FERAL, talent = 441691, buff = 441695, press = { BEAR },
      gain = { [SHRED] = 1, [SWIPE] = 1, [SWIPE_CAT] = 1 }, spend = { [BEAR] = ALL }, max = 8, dur = 20,
      note = "at 8, shift to bear" },
    { key = "fer_swiftness", spec = FERAL, kind = "glow", buff = 69369, press = { REGROWTH, ROOTS }, glow = { REGROWTH, ROOTS } },
    { key = "fer_apex", spec = FERAL, kind = "glow", talent = 391881, buff = 391882, press = { FB }, glow = { FB, RAVAGE_CAT } },

    -- feral clearcasting has screen art but no button glow
    { key = "fer_clearcast", spec = FERAL, kind = "show", talent = 16864, aura = 135700, buff = 135700, press = { SHRED, SWIPE, SWIPE_CAT }, stacks = true },
    { key = "fer_ravage", spec = FERAL, kind = "show", talent = 441583, aura = 441585, buff = 441585, press = { FB } },
    { key = "fer_coiled", spec = FERAL, kind = "show", talent = 449537, aura = 449538, buff = 449538, press = { FB, PW } },
    { key = "fer_ambush", spec = FERAL, kind = "show", talent = 384667, aura = 1244483, buff = 1244483, press = { RAKE, SHRED, SWIPE, SWIPE_CAT } },
    { key = "fer_overflow", spec = FERAL, kind = "show", talent = 343223, aura = 405189, buff = 405189, press = { FB, RIP, PW }, stacks = true,
      note = "next finisher gives combo points back" },
    { key = "fer_stalking", spec = FERAL, kind = "show", talent = 1263660, aura = 1263962, buff = 1263962, press = { SHRED, RAKE, SWIPE, SWIPE_CAT }, stacks = true },
    { key = "fer_implant", spec = FERAL, kind = "show", talent = 440118, aura = 455496, buff = 455496, press = { SHRED, RAKE, FB, RIP } },
    { key = "fer_ursine_up", spec = FERAL, kind = "show", talent = 441691, aura = 441698, buff = 441698, press = { MANGLE, SWIPE } },
    { key = "fer_hunger", spec = FERAL, kind = "show", talent = 1244547, aura = 1244553, buff = 1244553, stacks = true },
    { key = "fer_frantic", spec = FERAL, kind = "show", talent = 391875, aura = 391876, buff = 391876 },
    { key = "fer_halazzi", spec = FERAL, kind = "show", talent = 1296605, aura = 1301600, buff = 1301600, note = "12.1 tier set 2 piece" },

    -- windows. tweaks replace dur, they dont add up
    { key = "fer_tf", spec = FERAL, talent = TF, buff = TF, gain = { [TF] = 1 }, dur = 10,
      tweaks = {
          { talent = 202021, dur = 15 }, -- predator
          { talent = 391078, dur = 15 }, -- raging fury
      } },
    { key = "fer_savage", spec = FERAL, talent = 449645, buff = 449646, gain = { [TF] = 1 }, dur = 8 },
    { key = "fer_berserk", spec = FERAL, talent = { 343223, INC_FERAL }, buff = BERSERK_FERAL,
      gain = { [BERSERK_FERAL] = 1, [INC_FERAL] = 1 }, dur = 15,
      tweaks = {
          { talent = INC_FERAL, buff = INC_FERAL, dur = 20 },
          { talent = 1296606, dur = 25 }, -- 12.1 4pc
      } },

    ---------------------------------------------------------------------------
    -- guardian
    ---------------------------------------------------------------------------
    { key = "guard_goe", spec = GUARD, talent = 155578, buff = 213680, press = { IRONFUR, FR },
      gain = { [MANGLE] = 1 }, spend = { [IRONFUR] = ALL, [FR] = ALL }, dur = 15 },
    -- wildpower surge (dotc), bear side
    { key = "guard_feline", spec = GUARD, talent = 441691, buff = 441701, press = { CAT },
      gain = { [MANGLE] = 1 }, spend = { [CAT] = ALL }, max = 6, dur = 15,
      note = "shift to cat at 6 for 5 combo points" },
    -- wild guardian rank 4, berserk turns into the wild guardian button
    { key = "guard_wildcall", spec = GUARD, talent = 1269619, buff = 1269616, press = { BERSERK_GUARD },
      gain = { [BERSERK_GUARD] = 1, [INC_GUARD] = 1 }, spend = { [WGUARD] = ALL }, dur = 15,
      tweaks = { { talent = INC_GUARD, dur = 30 } } },
    { key = "guard_sroar", spec = GUARD, talent = SROAR, buff = SROAR, press = { THRASH },
      gain = { [SROAR] = 1 }, dur = 12, note = "Thrash stacks 5 higher while it lasts" },

    { key = "guard_gore", spec = GUARD, kind = "glow", talent = 210706, buff = 93622, press = { MANGLE }, glow = { MANGLE } },
    { key = "guard_gg", spec = GUARD, kind = "glow", talent = 203964, buff = 213708, press = { MOONFIRE }, glow = { MOONFIRE } },
    { key = "guard_goryfur", spec = GUARD, kind = "glow", talent = 200854, buff = 1307881, press = { MAUL, RAZE },
      glow = { MAUL, RAZE, RAVAGE_BEAR } },
    -- nothing hands out the old free ironfur buff anymore
    -- { key = "guard_goryfur_if", spec = GUARD, kind = "glow", talent = 200854, buff = 201671, press = { IRONFUR }, glow = { IRONFUR } },
    { key = "guard_doc", spec = GUARD, kind = "glow", talent = 372119, buff = 372152, press = { REGROWTH }, glow = { REGROWTH } },
    { key = "guard_conduit", spec = GUARD, kind = "glow", talent = 1269619, buff = 1308176, press = { MAUL, RAZE },
      glow = { MAUL, RAZE, RAVAGE_BEAR }, note = "next one wakes a guardian spirit" },
    { key = "guard_gorestained", spec = GUARD, kind = "glow", talent = 1296607, buff = 1301286, press = { MANGLE }, glow = { MANGLE },
      note = "12.1 tier set 2 piece" },

    { key = "guard_ravage", spec = GUARD, kind = "show", talent = 441583, aura = 441602, buff = 441602, press = { MAUL, RAZE },
      note = "Maul / Raze turns into Ravage" },
    { key = "guard_feline_up", spec = GUARD, kind = "show", talent = 441691, aura = 441702, buff = 441702, press = { FB, RIP } },
    { key = "guard_spirit", spec = GUARD, kind = "show", talent = 1269614, aura = 1308647, buff = 1308647, press = { MANGLE, THRASH } },
    { key = "guard_lunarwrath", spec = GUARD, kind = "show", talent = 1252871, aura = 1253600, buff = 1253600, press = { MAUL, RAZE },
      stacks = true, note = "any rage spender uses one" },
    { key = "guard_dreamguide", spec = GUARD, kind = "show", talent = 1278886, aura = 1278914, buff = 1278914, stacks = true,
      note = "auto Regrowth when someone drops under 40%" },

    -- windows
    { key = "guard_berserk", spec = GUARD, talent = { BERSERK_GUARD, INC_GUARD }, buff = BERSERK_GUARD,
      gain = { [BERSERK_GUARD] = 1, [INC_GUARD] = 1 }, dur = 15,
      tweaks = { { talent = INC_GUARD, dur = 30, buff = INC_GUARD } } },
    { key = "guard_bfur", spec = GUARD, talent = BFUR, buff = BFUR, gain = { [BFUR] = 1 }, dur = 8 },
    { key = "guard_beam", spec = GUARD, talent = BEAM, buff = BEAM, gain = { [BEAM] = 1 }, dur = 8.5,
      tweaks = { { talent = 424113, dur = 11.5 } } }, -- the eternal moon

    ---------------------------------------------------------------------------
    -- restoration
    ---------------------------------------------------------------------------
    -- no timer, waits for the next one
    { key = "resto_ns", spec = RESTO, talent = NS, buff = NS, press = { REGROWTH, REBIRTH, ROOTS },
      gain = { [NS] = 1 }, spend = { [REGROWTH] = ALL, [REBIRTH] = ALL, [ROOTS] = ALL } },
    { key = "resto_sotf", spec = RESTO, talent = 158478, buff = 114108, press = { REGROWTH, REJUV },
      gain = { [SWIFTMEND] = 1 }, spend = { [REGROWTH] = ALL, [REJUV] = ALL }, dur = 15 },
    -- spirit of the thicket (keeper), ironbark drops a dryad
    { key = "resto_thicket", spec = RESTO, talent = 1264899, buff = 1264911, gain = { [IRONBARK] = 1 }, dur = 6 },
    -- wild growth only glows in tree form, so this catches the reforestation trees too
    -- { key = "resto_tol", spec = RESTO, talent = TOL, buff = 117679, gain = { [TOL] = 1 }, dur = 30 },
    { key = "resto_tol", spec = RESTO, kind = "glow", talent = { TOL, 392356 }, buff = TOL, glow = { WGROWTH },
      note = "your cast, or every 4th Swiftmend with Reforestation" },

    -- regrowth glows for 3 diff procs, so these get drawn by blizz
    { key = "resto_cc", spec = RESTO, kind = "show", talent = 113043, aura = 16870, buff = 16870, press = { REGROWTH }, stacks = true },
    { key = "resto_abundance", spec = RESTO, kind = "show", talent = 207383, aura = 207640, buff = 207640, press = { REGROWTH } },
    { key = "resto_elder", spec = RESTO, kind = "show", talent = 426784, aura = 319454, buff = 319454 },
    { key = "resto_ironbark", spec = RESTO, kind = "show", talent = IRONBARK, aura = IRONBARK, buff = IRONBARK, note = "only when it's on you" },
    { key = "resto_genesis", spec = RESTO, kind = "show", talent = 1296609, aura = 1302255, buff = 1302255, stacks = true,
      note = "12.1 tier set 2 piece" },
    { key = "resto_beckon", spec = RESTO, kind = "show", talent = 1264614, aura = 1264680, buff = 1264680, press = { SWIFTMEND }, stacks = true },
    { key = "resto_dryad", spec = RESTO, kind = "show", talent = 1264614, aura = 1264618, buff = 1264618 },
    { key = "resto_harmony", spec = RESTO, kind = "show", talent = 428731, aura = 428737, buff = 428737, stacks = true },

    ---------------------------------------------------------------------------
    -- hero trees on 2 specs
    ---------------------------------------------------------------------------
    -- druid of the claw
    { key = "killstrikes", talent = 441824, buff = 441825, gain = { [RAVAGE_BEAR] = 1, [RAVAGE_CAT] = 1 }, dur = 8 },
    { key = "ruthless", talent = 441814, buff = 441817, gain = { [RAVAGE_BEAR] = 1, [RAVAGE_CAT] = 1 }, dur = 6 },
    -- keeper of the grove, blooming infusion
    { key = "bloom_heal", kind = "show", talent = 429433, aura = 429438, buff = 429438, press = { REGROWTH, ROOTS } },
    { key = "bloom_dmg", kind = "show", talent = 429433, aura = 429474, buff = 429474, press = { WRATH_BAL, WRATH, STARFIRE_BAL, STARFIRE, ROOTS } },
    -- wildstalker, opener from prowl
    { key = "strategic", kind = "show", talent = 439890, aura = 439891, buff = 439891, press = { SHRED, RAKE, SWIPE, SWIPE_CAT } },

    ---------------------------------------------------------------------------
    -- any spec, talents sort it out
    ---------------------------------------------------------------------------
    { key = "barkskin", buff = BARK, gain = { [BARK] = 1 }, dur = 8,
      tweaks = {
          { talent = 327993, dur = 12 },   -- improved barkskin
          { talent = 393611, dur = 14 },   -- ursoc's endurance
          { talent = 1250923, dur = 7.2 }, -- ward of the forest, 40% shorter
      } },
    { key = "survival", talent = SI, buff = SI, gain = { [SI] = 1 }, dur = 6 },
    { key = "ironfur", talent = IRONFUR, buff = IRONFUR, gain = { [IRONFUR] = 1 }, dur = 7,
      tweaks = { { talent = 393611, dur = 9 } } }, -- ursoc's endurance
    { key = "frenzied", talent = FR, buff = FR, gain = { [FR] = 1 }, dur = 3,
      tweaks = { { talent = 372945, dur = 4 } } }, -- reinvigoration
    { key = "ursine", talent = 377842, buff = 340541, gain = { [BEAR] = 1 }, dur = 4 },
    -- absorb can get eaten early
    { key = "matted", kind = "show", talent = 385786, aura = 385787, buff = 385787 },
    { key = "innervate", kind = "show", talent = INNERVATE, aura = INNERVATE, buff = INNERVATE, note = "only when it's on you" },
    -- heart of the wild, what you get depends on your form
    { key = "hotw_moonkin", kind = "show", talent = 1261867, aura = 1261870, buff = 1261870 },
    { key = "hotw_bear", kind = "show", talent = 1261867, aura = 1261872, buff = 1261872 },

    -- blizzards own highlights
    { key = "motw_glow", kind = "glow", talent = MOTW, buff = MOTW, press = { MOTW }, glow = { MOTW },
      note = "someone is missing Mark of the Wild" },
    { key = "symbiotic_glow", kind = "glow", talent = SYMBIO, buff = SYMBIO, press = { SYMBIO }, glow = { SYMBIO } },
    { key = "skullbash_glow", kind = "glow", talent = SKULL, buff = SKULL, press = { SKULL }, glow = { SKULL },
      note = "blizzard's interrupt highlight" },
    { key = "rebirth_glow", kind = "glow", talent = REBIRTH, buff = REBIRTH, press = { REBIRTH }, glow = { REBIRTH },
      note = "blizzard's battle res highlight" },
}
