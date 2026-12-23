-- Tests for src/engine/scoring.lua and src/engine/jokers.lua
local scoring = require("src.engine.scoring")
local stateMod = require("src.engine.state")
local data = require("src.engine.data")

return function(T)
    T.group("scoring.lua & jokers.lua")

    local c = T.card

    local function baseState(overrides)
        local st = stateMod.createNewRun("red", "SCORE_SEED")
        st.jokers = {}
        st.handsPlayedThisRound = 0
        st.handsLeft = 4
        st.discardsLeft = 3
        st.money = 10
        st.currentBlindKind = "small"
        st.currentBossId = nil
        st.crimsonDisabledJokerId = nil
        st.playedHandTypesThisRound = {}
        st.fullDeck = {}
        st.drawPile = {}
        if overrides then
            for k, v in pairs(overrides) do st[k] = v end
        end
        return st
    end

    local function mkJoker(st, defId, edition, sellValue, jState)
        local j = stateMod.makeJoker(st, defId, edition)
        if sellValue ~= nil then j.sellValue = sellValue end
        if jState then j.state = jState end
        return j
    end

    T.test("base hand scaling + The Flint halves base chips/mult (min 1)", function()
        local st = baseState()
        st.handLevels.pair.level = 3 -- 10+30=40 chips, 2+2=4 mult
        local res = scoring.evaluateHandScoring(st, { c("hearts", 5), c("spades", 5) }, {})
        T.eq(res.handType, "pair")
        T.eq(res.finalChips, 40 + 5 + 5)
        T.eq(res.finalMult, 4)
        T.eq(res.handScore, 50 * 4)

        -- The Flint halves base
        st.currentBlindKind = "boss"
        st.currentBossId = "the_flint"
        local flintRes = scoring.evaluateHandScoring(st, { c("hearts", 5), c("spades", 5) }, {})
        T.eq(flintRes.finalChips, 20 + 5 + 5)
        T.eq(flintRes.finalMult, 2)

        -- High Card base mult = 1, halved floor(0.5) must clamp to min 1
        st.handLevels.high_card.level = 1
        local hcRes = scoring.evaluateHandScoring(st, { c("hearts", 2) }, {})
        T.eq(hcRes.finalChips, 2 + 2) -- floor(5/2)=2 + card 2
        T.eq(hcRes.finalMult, 1)      -- max(1, floor(1/2)) = 1
    end)

    T.test("enhancements: bonus, mult, glass (x2 & shatter), steel held, stone, gold, lucky", function()
        local st = baseState()
        local res = scoring.evaluateHandScoring(st, {
            c("hearts", 10, { enhancement = "bonus" }),
            c("spades", 10, { enhancement = "mult" }),
            c("clubs", 10, { enhancement = "stone" }),
        }, {
            c("diamonds", 2, { enhancement = "steel" }),
            c("hearts", 3, { enhancement = "gold" }),
        })
        -- Three of a kind? No, Stone has no rank, so Pair of 10s + Stone
        T.eq(res.handType, "pair")
        -- base 10 + 10(bonus) + 30(bonus) + 10(mult) + 50(stone) = 110
        T.eq(res.finalChips, 110)
        -- (2 + 4) * 1.5 = 9
        T.eq(res.finalMult, 9)

        -- Glass x2 and shatter check across seeds
        local shatteredSeen = false
        for s = 1, 60 do
            local gs = baseState({ rngState = s * 9973 })
            local gCard = c("hearts", 10, { id = "gl_1", enhancement = "glass" })
            local gRes = scoring.evaluateHandScoring(gs, { gCard }, {})
            T.eq(gRes.finalMult, 2) -- High card 1 * 2
            if #gRes.shatteredCardIds == 1 then
                T.eq(gRes.shatteredCardIds[1], "gl_1")
                shatteredSeen = true
                break
            end
        end
        T.assert(shatteredSeen, "Glass card should shatter at least once across 60 seeds")

        -- Lucky card: verify +20 Mult and +$20 can trigger across many rolls
        local gotLuckyMult, gotLuckyMoney = false, false
        for s = 1, 250 do
            local ls = baseState({ rngState = s * 13337 })
            local lRes = scoring.evaluateHandScoring(ls, { c("hearts", 2, { enhancement = "lucky" }) }, {})
            if lRes.finalMult == 21 then gotLuckyMult = true end
            if lRes.moneyEarned == 20 then gotLuckyMoney = true end
            if gotLuckyMult and gotLuckyMoney then break end
        end
        T.assert(gotLuckyMult, "Lucky card +20 Mult never triggered")
        T.assert(gotLuckyMoney, "Lucky card +$20 never triggered")
    end)

    T.test("editions (foil, holographic, polychrome) and seals (red, gold)", function()
        local st = baseState()
        local res = scoring.evaluateHandScoring(st, {
            c("hearts", 10, { edition = "foil", seal = "gold" }),
            c("spades", 10, { edition = "holographic" }),
            c("clubs", 10, { edition = "polychrome", seal = "red" }),
        }, {
            c("hearts", 2, { enhancement = "steel", seal = "red" }),
        })
        T.eq(res.handType, "three_of_a_kind")
        -- base chips 30 + (10+50) + 10 + 10*2 = 120
        T.eq(res.finalChips, 120)
        -- base mult 3 -> +10 (holo) = 13 -> *1.5 *1.5 (red poly) = 29.25 -> held steel red *1.5 *1.5 = 65.8125
        T.near(res.finalMult, 13 * 1.5 * 1.5 * 1.5 * 1.5, 1e-6)
        T.eq(res.moneyEarned, 3)
    end)

    T.test("retriggers: hanging_chad, sock_and_buskin, mime", function()
        local st = baseState()
        st.jokers = { mkJoker(st, "hanging_chad") }
        local res = scoring.evaluateHandScoring(st, { c("hearts", 5), c("spades", 5) }, {})
        -- base 10 + 5*3 (first card + 2 retriggers) + 5 = 30
        T.eq(res.finalChips, 30)

        st.jokers = { mkJoker(st, "sock_and_buskin") }
        local sbRes = scoring.evaluateHandScoring(st, { c("hearts", 13), c("spades", 13) }, {})
        -- base 10 + 10*2 + 10*2 = 50
        T.eq(sbRes.finalChips, 50)

        st.jokers = { mkJoker(st, "mime") }
        local mRes = scoring.evaluateHandScoring(st, { c("hearts", 2) }, { c("spades", 3, { enhancement = "steel" }) })
        -- base mult 1 * 1.5 * 1.5 = 2.25
        T.near(mRes.finalMult, 2.25, 1e-6)
    end)

    T.test("suit jokers, hand-type chips/mult jokers, half_joker, banner, mystic_summit, misprint", function()
        local st = baseState()
        st.jokers = {
            mkJoker(st, "greedy_joker"),
            mkJoker(st, "lusty_joker"),
            mkJoker(st, "wrathful_joker"),
            mkJoker(st, "gluttonous_joker"),
        }
        local r = scoring.evaluateHandScoring(st, {
            c("diamonds", 5), c("hearts", 5), c("spades", 5), c("clubs", 5),
        }, {})
        -- Four of a kind base mult 7 + 4*3 = 19
        T.eq(r.finalMult, 19)

        -- Hand type jokers on Straight Flush (contains Straight & Flush)
        st.jokers = {
            mkJoker(st, "crazy_joker"),
            mkJoker(st, "droll_joker"),
            mkJoker(st, "devious_joker"),
            mkJoker(st, "crafty_joker"),
        }
        local sf = scoring.evaluateHandScoring(st, {
            c("hearts", 5), c("hearts", 6), c("hearts", 7), c("hearts", 8), c("hearts", 9),
        }, {})
        -- base 100 + 35(cards) + 100 + 80 = 315 chips
        T.eq(sf.finalChips, 315)
        -- base 8 + 12 + 10 = 30 mult
        T.eq(sf.finalMult, 30)

        -- Pair & Three of a kind jokers on Full House
        st.jokers = {
            mkJoker(st, "jolly_joker"),
            mkJoker(st, "zany_joker"),
            mkJoker(st, "sly_joker"),
            mkJoker(st, "wily_joker"),
        }
        local fh = scoring.evaluateHandScoring(st, {
            c("hearts", 10), c("spades", 10), c("clubs", 10), c("diamonds", 2), c("hearts", 2),
        }, {})
        T.eq(fh.finalChips, 40 + 34 + 50 + 100)
        T.eq(fh.finalMult, 4 + 8 + 12)

        -- half_joker (<=3 cards vs 4 cards)
        st.jokers = { mkJoker(st, "half_joker") }
        T.eq(scoring.evaluateHandScoring(st, { c("hearts", 2), c("spades", 3), c("clubs", 4) }, {}).finalMult, 21)
        T.eq(scoring.evaluateHandScoring(st, { c("hearts", 2), c("spades", 3), c("clubs", 4), c("diamonds", 5) }, {}).finalMult, 1)

        -- banner & mystic_summit
        st.jokers = { mkJoker(st, "banner"), mkJoker(st, "mystic_summit") }
        st.discardsLeft = 2
        local bRes = scoring.evaluateHandScoring(st, { c("hearts", 2) }, {})
        T.eq(bRes.finalChips, 5 + 2 + 60)
        T.eq(bRes.finalMult, 1)
        st.discardsLeft = 0
        local msRes = scoring.evaluateHandScoring(st, { c("hearts", 2) }, {})
        T.eq(msRes.finalChips, 5 + 2)
        T.eq(msRes.finalMult, 16)

        -- misprint in [0, 23]
        st.jokers = { mkJoker(st, "misprint") }
        for s = 1, 50 do
            st.rngState = s * 7919
            local mr = scoring.evaluateHandScoring(st, { c("hearts", 2) }, {})
            T.assert(mr.finalMult >= 1 and mr.finalMult <= 24, "misprint out of range: " .. tostring(mr.finalMult))
        end
    end)

    T.test("rank/face jokers: fibonacci, scary_face, smiley_face, even_steven, odd_todd, scholar, triboulet, photograph", function()
        local st = baseState()
        st.jokers = {
            mkJoker(st, "fibonacci"),
            mkJoker(st, "even_steven"),
            mkJoker(st, "odd_todd"),
            mkJoker(st, "scholar"),
        }
        -- Play Ace (odd, fib, scholar), 2 (even, fib), 8 (even, fib), 9 (odd) -> high card scores Ace
        -- Use Splash so all 4 score
        st.jokers[#st.jokers + 1] = mkJoker(st, "splash")
        local r = scoring.evaluateHandScoring(st, {
            c("hearts", 14), c("spades", 2), c("clubs", 8), c("diamonds", 9),
        }, {})
        -- chips: base 5 + (11+2+8+9=30) + odd_todd(A,9 = 62) + scholar(A = 20) = 117
        T.eq(r.finalChips, 117)
        -- mult: base 1 + fib(A,2,8 = 24) + even_steven(2,8 = 8) + scholar(A = 4) = 37
        T.eq(r.finalMult, 37)

        -- Face cards: scary_face, smiley_face, photograph (ONLY first face!), triboulet (K & Q only)
        st.jokers = {
            mkJoker(st, "scary_face"),
            mkJoker(st, "smiley_face"),
            mkJoker(st, "photograph"),
            mkJoker(st, "triboulet"),
        }
        local fr = scoring.evaluateHandScoring(st, {
            c("hearts", 13), c("spades", 13),
        }, {})
        -- Pair base chips 10 + 10 + 30 + 10 + 30 = 90
        T.eq(fr.finalChips, 90)
        -- Pair base mult 2:
        -- 1st K: +5 (smiley) = 7 -> *2 (photo) = 14 -> *2 (triboulet) = 28
        -- 2nd K: +5 (smiley) = 33 -> (NO photo!) -> *2 (triboulet) = 66
        T.eq(fr.finalMult, 66)

        -- Jacks do NOT trigger Triboulet, DO trigger photograph
        local jr = scoring.evaluateHandScoring(st, { c("hearts", 11), c("spades", 11) }, {})
        -- 1st J: (2+5)*2 = 14; 2nd J: 14+5 = 19
        T.eq(jr.finalMult, 19)
    end)

    T.test("abstract, gros_michel, cavendish, green_joker, runner, ice_cream, blue_joker, egg/swashbuckler", function()
        local st = baseState()
        st.jokers = {
            mkJoker(st, "abstract_joker"),
            mkJoker(st, "gros_michel"),
            mkJoker(st, "cavendish"),
        }
        local r = scoring.evaluateHandScoring(st, { c("hearts", 2) }, {})
        -- mult: (1 + 9 + 15) * 3 = 75
        T.eq(r.finalMult, 75)

        -- Green joker +1 on hand, -1 on discard (min 0)
        local gst = stateMod.createNewRun("red", "GREEN_J")
        gst.jokers = { mkJoker(gst, "green_joker", nil, 2, { mult = 0 }) }
        stateMod.selectBlind(gst)
        stateMod.toggleSelectCard(gst, gst.hand[1].id)
        local ok, pRes = stateMod.playSelectedHand(gst)
        T.assert(ok)
        T.eq(pRes.updatedJokers[1].state.mult, 1)
        stateMod.finishScoring(gst)
        T.eq(gst.jokers[1].state.mult, 1)
        -- Discard twice: 1 -> 0 -> 0 (min 0)
        stateMod.toggleSelectCard(gst, gst.hand[1].id)
        stateMod.discardSelected(gst)
        T.eq(gst.jokers[1].state.mult, 0)
        stateMod.toggleSelectCard(gst, gst.hand[1].id)
        stateMod.discardSelected(gst)
        T.eq(gst.jokers[1].state.mult, 0)

        -- Runner gains +15 Chips on Straight
        st.jokers = { mkJoker(st, "runner", nil, 2, { chips = 0 }) }
        local sr = scoring.evaluateHandScoring(st, {
            c("hearts", 2), c("spades", 3), c("clubs", 4), c("diamonds", 5), c("hearts", 6),
        }, {})
        T.eq(sr.updatedJokers[1].state.chips, 15)
        T.eq(sr.finalChips, 30 + 20 + 15)

        -- Ice Cream melts -5 & disappears at <= 0
        st.jokers = { mkJoker(st, "ice_cream", nil, 2, { chips = 5 }) }
        local ir = scoring.evaluateHandScoring(st, { c("hearts", 2) }, {})
        T.eq(ir.finalChips, 5 + 2 + 5)
        T.eq(#ir.updatedJokers, 0, "Ice Cream should disappear when chips <= 0")

        -- Blue Joker (+2 per card in drawPile)
        st.jokers = { mkJoker(st, "blue_joker") }
        st.drawPile = { c("hearts", 2), c("hearts", 3), c("hearts", 4) }
        local br = scoring.evaluateHandScoring(st, { c("hearts", 5) }, {})
        T.eq(br.finalChips, 5 + 5 + 6)

        -- Egg + Swashbuckler
        local egg = mkJoker(st, "egg", nil, 11)
        local sw = mkJoker(st, "swashbuckler", nil, 2)
        st.jokers = { egg, sw }
        local swr = scoring.evaluateHandScoring(st, { c("hearts", 2) }, {})
        T.eq(swr.finalMult, 1 + 11)
    end)

    T.test("bull, bootstraps, constellation, card_sharp, acrobat, blackboard, steel_joker, hologram, baron, raised_fist, duo/trio/family/tribe, baseball_card, dna", function()
        local st = baseState({ money = 23 })
        st.jokers = { mkJoker(st, "bull"), mkJoker(st, "bootstraps") }
        local r = scoring.evaluateHandScoring(st, { c("hearts", 2) }, {})
        T.eq(r.finalChips, 5 + 2 + 46)
        T.eq(r.finalMult, 1 + 8) -- floor(23/5)*2 = 8

        -- Constellation scales on Planet use
        local cst = stateMod.createNewRun("red", "CONSTELL")
        cst.jokers = { mkJoker(cst, "constellation", nil, 3, { xmult = 1 }) }
        local pl = stateMod.makeConsumable(cst, "pluto")
        cst.consumables = { pl }
        T.assert(stateMod.useConsumable(cst, pl.id))
        T.near(cst.jokers[1].state.xmult, 1.1, 1e-6)
        local cr = scoring.evaluateHandScoring(cst, { c("hearts", 2) }, {})
        T.near(cr.finalMult, 2 * 1.1, 1e-6) -- Pluto leveled high card to lv2 (mult 2)

        -- Card Sharp & Acrobat
        st.jokers = { mkJoker(st, "card_sharp"), mkJoker(st, "acrobat") }
        st.playedHandTypesThisRound = { high_card = true }
        st.handsLeft = 1
        local car = scoring.evaluateHandScoring(st, { c("hearts", 2) }, {})
        T.eq(car.finalMult, 1 * 3 * 3)

        -- Blackboard (all held S/C vs mixed)
        st.jokers = { mkJoker(st, "blackboard") }
        local bbYes = scoring.evaluateHandScoring(st, { c("hearts", 2) }, { c("spades", 5), c("clubs", 9) })
        T.eq(bbYes.finalMult, 3)
        local bbNo = scoring.evaluateHandScoring(st, { c("hearts", 2) }, { c("spades", 5), c("hearts", 9) })
        T.eq(bbNo.finalMult, 1)

        -- Steel Joker & Hologram
        st.fullDeck = { c("hearts", 2, { enhancement = "steel" }), c("spades", 3, { enhancement = "steel" }) }
        st.jokers = { mkJoker(st, "steel_joker"), mkJoker(st, "hologram", nil, 3, { xmult = 1.5 }) }
        local sh = scoring.evaluateHandScoring(st, { c("hearts", 2) }, {})
        T.near(sh.finalMult, 1 * 1.4 * 1.5, 1e-6)

        -- Baron & Raised Fist
        st.jokers = { mkJoker(st, "baron"), mkJoker(st, "raised_fist") }
        local br = scoring.evaluateHandScoring(st, { c("hearts", 2) }, { c("spades", 4), c("clubs", 13) })
        -- Held 4 triggers raised fist (+8 -> 9), held K triggers baron (*1.5 -> 13.5)
        T.near(br.finalMult, 13.5, 1e-6)

        -- The Duo / Trio / Family / Tribe + Baseball Card (Uncommon jokers give x1.5)
        st.jokers = {
            mkJoker(st, "the_duo"),
            mkJoker(st, "the_trio"),
            mkJoker(st, "the_family"),
            mkJoker(st, "the_tribe"),
            mkJoker(st, "baseball_card"),
            mkJoker(st, "shortcut"), -- uncommon
        }
        -- Flush Five of 7s contains pair, three, four, flush
        local ft = scoring.evaluateHandScoring(st, {
            c("hearts", 7), c("hearts", 7), c("hearts", 7), c("hearts", 7), c("hearts", 7),
        }, {})
        -- Base mult 16 * 2 * 3 * 4 * 2 * 1.5 = 1152
        T.near(ft.finalMult, 16 * 2 * 3 * 4 * 2 * 1.5, 1e-6)

        -- DNA clones single card on first hand
        st.jokers = { mkJoker(st, "dna") }
        st.handsPlayedThisRound = 0
        local dr = scoring.evaluateHandScoring(st, { c("spades", 14, { enhancement = "glass" }) }, {})
        T.assert(dr.dnaClonedCard ~= nil, "DNA should clone 1st hand single card")
        T.eq(dr.dnaClonedCard.rank, 14)
        T.eq(dr.dnaClonedCard.enhancement, "glass")
        -- Second hand does NOT trigger DNA
        st.handsPlayedThisRound = 1
        local dr2 = scoring.evaluateHandScoring(st, { c("spades", 14) }, {})
        T.eq(dr2.dnaClonedCard, nil)
    end)

    T.test("blueprint + brainstorm copying AND cycle-safety", function()
        local st = baseState()
        local jBase = mkJoker(st, "joker")
        local jBP = mkJoker(st, "blueprint")
        local jBS = mkJoker(st, "brainstorm")
        -- Order: [Joker (+4), Blueprint (right -> Brainstorm -> leftmost Joker), Brainstorm (leftmost Joker)]
        st.jokers = { jBase, jBP, jBS }
        local r = scoring.evaluateHandScoring(st, { c("hearts", 2) }, {})
        -- Base mult 1 + 4 + 4 + 4 = 13
        T.eq(r.finalMult, 13)

        -- Mutual cycle: [Brainstorm, Blueprint] -> both resolve to nil without hanging!
        st.jokers = { mkJoker(st, "brainstorm"), mkJoker(st, "blueprint") }
        local cyc = scoring.evaluateHandScoring(st, { c("hearts", 2) }, {})
        T.eq(cyc.finalMult, 1)

        -- Blueprint pointing to nothing on right
        st.jokers = { mkJoker(st, "blueprint") }
        local solo = scoring.evaluateHandScoring(st, { c("hearts", 2) }, {})
        T.eq(solo.finalMult, 1)
    end)

    T.test("Crimson Heart disabled joker AND Blueprint/Brainstorm copying it do NOT trigger", function()
        local st = baseState()
        local jDisabled = mkJoker(st, "joker")
        local jBP = mkJoker(st, "blueprint")
        local jBS = mkJoker(st, "brainstorm")
        st.jokers = { jBP, jDisabled, jBS }
        st.currentBlindKind = "boss"
        st.currentBossId = "crimson_heart"
        st.crimsonDisabledJokerId = jDisabled.id

        local r = scoring.evaluateHandScoring(st, { c("hearts", 2) }, {})
        T.eq(r.finalMult, 1, "disabled joker and copies must not trigger")
    end)

    T.test("Plasma Deck balances Chips and Mult to floor((chips + mult) / 2)", function()
        local st = baseState({ deckId = "plasma" })
        -- High card level 1 (5 chips, 1 mult) + card 10 -> 15 chips, 1 mult -> avg = floor(16/2) = 8 -> score 64
        local r = scoring.evaluateHandScoring(st, { c("hearts", 10) }, {})
        T.eq(r.finalChips, 8)
        T.eq(r.finalMult, 8)
        T.eq(r.handScore, 64)
    end)
end
