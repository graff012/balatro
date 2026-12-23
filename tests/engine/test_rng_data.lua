-- Tests for src/engine/rng.lua, src/engine/constants.lua, src/engine/data.lua
local rng = require("src.engine.rng")
local constants = require("src.engine.constants")
local data = require("src.engine.data")
local jokersMod = require("src.engine.jokers")

return function(T)
    T.group("rng.lua")

    T.test("hashSeed determinism and divergence", function()
        local s1 = rng.hashSeed("BALATRO1")
        local s2 = rng.hashSeed("BALATRO1")
        local s3 = rng.hashSeed("BALATRO2")
        T.eq(s1, s2, "same seed must produce identical hash")
        T.neq(s1, s3, "different seeds should produce different hashes")
        T.assert(s1 > 0 and s1 < 4294967296, "hash must be positive uint32")
    end)

    T.test("nextFloat determinism, divergence, and strictly in [0, 1)", function()
        local stA = rng.hashSeed("SEED_ALPHA")
        local stB = rng.hashSeed("SEED_ALPHA")
        local stC = rng.hashSeed("SEED_BETA")
        local diffCount = 0
        for i = 1, 500 do
            local fa, fb, fc
            fa, stA = rng.nextFloat(stA)
            fb, stB = rng.nextFloat(stB)
            fc, stC = rng.nextFloat(stC)
            T.eq(fa, fb, "sequence must match for same seed at step " .. i)
            if fa ~= fc then diffCount = diffCount + 1 end
            T.assert(fa >= 0 and fa < 1, "nextFloat out of [0,1): " .. tostring(fa))
        end
        T.assert(diffCount > 490, "different seeds must diverge strongly")
    end)

    T.test("randomInt hits both endpoints and stays in bounds", function()
        local st = rng.hashSeed("RANGE_TEST")
        local seenMin, seenMax = false, false
        for _ = 1, 400 do
            local v
            v, st = rng.randomInt(st, 1, 6)
            T.assert(v >= 1 and v <= 6 and v == math.floor(v), "randomInt out of [1,6]: " .. tostring(v))
            if v == 1 then seenMin = true end
            if v == 6 then seenMax = true end
        end
        T.assert(seenMin, "randomInt never hit lower endpoint 1")
        T.assert(seenMax, "randomInt never hit upper endpoint 6")

        local eqVal
        eqVal, st = rng.randomInt(st, 5, 5)
        T.eq(eqVal, 5, "randomInt with equal min/max returns min")
    end)

    T.test("shuffle preserves exact elements without mutating input", function()
        local orig = { "a", "b", "c", "d", "e", "f", "g", "h", "i", "j" }
        local origCopy = {}
        for i, v in ipairs(orig) do origCopy[i] = v end

        local st = rng.hashSeed("SHUFFLE_123")
        local shuf
        shuf, st = rng.shuffle(st, orig)

        T.deepEq(orig, origCopy, "shuffle must not mutate input")
        T.eq(#shuf, #orig, "shuffle length mismatch")
        local sortedOrig, sortedShuf = {}, {}
        for i = 1, #orig do
            sortedOrig[i] = orig[i]
            sortedShuf[i] = shuf[i]
        end
        table.sort(sortedOrig)
        table.sort(sortedShuf)
        T.deepEq(sortedShuf, sortedOrig, "shuffle must preserve exact elements")
    end)

    T.test("pickRandom handles empty list safely", function()
        local st = rng.hashSeed("PICK")
        local val, nextSt = rng.pickRandom(st, {})
        T.eq(val, nil)
        T.eq(nextSt, st)
    end)

    T.test("generateRandomSeed produces 8-char alphanumeric seeds", function()
        local s1 = rng.generateRandomSeed()
        local s2 = rng.generateRandomSeed()
        T.eq(#s1, 8)
        T.eq(#s2, 8)
        T.assert(s1:match("^[A-Z0-9]+$") ~= nil, "invalid seed chars: " .. s1)
        T.neq(s1, s2, "consecutive generated seeds should differ")
    end)

    T.group("constants.lua & data.lua")

    T.test("all 12 hand types present in HAND_ORDER and initial hand levels", function()
        T.eq(#constants.HAND_ORDER, 12, "expected 12 hand types")
        local levels = data.createInitialHandLevels()
        for _, hType in ipairs(constants.HAND_ORDER) do
            local hl = levels[hType]
            T.assert(hl ~= nil, "missing hand level for " .. hType)
            local chips, mult = data.getHandChipsAndMult(hl)
            T.assert(chips > 0 and mult > 0, "invalid base chips/mult for " .. hType)
            hl.level = 3
            local c3, m3 = data.getHandChipsAndMult(hl)
            T.eq(c3, hl.baseChips + 2 * hl.chipsPerLevel)
            T.eq(m3, hl.baseMult + 2 * hl.multPerLevel)
        end
    end)

    T.test("Ante 1-15 scaling is strictly increasing and positive", function()
        local prev = 0
        for ante = 1, 15 do
            local base = constants.getAnteBaseChips(ante)
            T.assert(base > prev, "Ante " .. ante .. " (" .. base .. ") must exceed Ante " .. (ante - 1) .. " (" .. prev .. ")")
            prev = base
        end
        T.eq(constants.getAnteBaseChips(1), 300)
        T.eq(constants.getAnteBaseChips(8), 50000)
        T.eq(constants.getAnteBaseChips(13), 47000000000)
        T.assert(constants.getAnteBaseChips(14) > constants.getAnteBaseChips(13))
        T.assert(constants.getAnteBaseChips(15) > constants.getAnteBaseChips(14))
    end)

    T.test("all 7 starter decks defined", function()
        T.eq(#data.DECK_ORDER, 7)
        for _, id in ipairs(data.DECK_ORDER) do
            local d = data.DECKS[id]
            T.assert(d ~= nil and d.name and d.description, "incomplete deck " .. id)
        end
    end)

    T.test("all 16 boss blinds defined with 2 finishers", function()
        T.eq(#data.BOSS_BLIND_IDS, 16)
        local finishers = 0
        for _, id in ipairs(data.BOSS_BLIND_IDS) do
            local b = data.BOSS_BLINDS[id]
            T.assert(b ~= nil and b.name and b.scoreMult and b.reward, "incomplete boss " .. id)
            if b.finisher then finishers = finishers + 1 end
        end
        T.eq(finishers, 2, "expected 2 Ante-8 finisher bosses")
    end)

    T.test("all 12 planets, 21 tarots, 7 spectrals defined and mapped", function()
        T.eq(#data.PLANET_IDS, 12)
        T.eq(#data.TAROT_IDS, 21)
        T.eq(#data.SPECTRAL_IDS, 7)
        for _, id in ipairs(data.PLANET_IDS) do
            local p = data.PLANETS[id]
            T.assert(p ~= nil and p.kind == "planet" and p.handType, "invalid planet " .. id)
            T.eq(data.HAND_TO_PLANET[p.handType], id)
            T.eq(data.getConsumableDef(id), p)
        end
        for _, id in ipairs(data.TAROT_IDS) do
            local t = data.TAROTS[id]
            T.assert(t ~= nil and t.kind == "tarot" and t.description, "invalid tarot " .. id)
            T.eq(data.getConsumableDef(id), t)
        end
        for _, id in ipairs(data.SPECTRAL_IDS) do
            local s = data.SPECTRALS[id]
            T.assert(s ~= nil and s.kind == "spectral" and s.description, "invalid spectral " .. id)
            T.eq(data.getConsumableDef(id), s)
        end
    end)

    T.test("all 10 vouchers, 9 skip tags, 8 pack templates defined", function()
        T.eq(#data.VOUCHER_IDS, 10)
        for _, id in ipairs(data.VOUCHER_IDS) do
            T.assert(data.VOUCHERS[id] ~= nil and data.VOUCHERS[id].cost > 0, "invalid voucher " .. id)
        end
        T.eq(#data.TAG_IDS, 9)
        for _, id in ipairs(data.TAG_IDS) do
            T.assert(data.TAGS[id] ~= nil and data.TAGS[id].description, "invalid tag " .. id)
        end
        T.eq(#data.PACK_IDS, 8)
        for _, id in ipairs(data.PACK_IDS) do
            local pk = data.PACK_TEMPLATES[id]
            T.assert(pk ~= nil and pk.choices >= pk.picks and pk.cost > 0, "invalid pack " .. id)
        end
    end)

    T.test("all 61 joker definitions valid and complete", function()
        T.eq(#jokersMod.JOKER_IDS, 61)
        for _, id in ipairs(jokersMod.JOKER_IDS) do
            local def = jokersMod.JOKER_DEFS[id]
            T.assert(def ~= nil and def.name and def.rarity and def.cost, "invalid joker " .. id)
            T.eq(type(def.description), "function", "joker description must be function: " .. id)
            local desc = def.description({ id = "j_1", defId = id, sellValue = 2, state = jokersMod.createInitialState(id) }, { discardsLeft = 2, money = 10, jokers = {}, drawPile = {}, fullDeck = {} })
            T.assert(type(desc) == "string" and #desc > 0, "empty description for " .. id)
        end
    end)
end
