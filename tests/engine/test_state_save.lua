-- Tests for src/engine/state.lua and src/engine/save.lua
local stateMod = require("src.engine.state")
local saveMod = require("src.engine.save")
local constants = require("src.engine.constants")
local data = require("src.engine.data")
local poker = require("src.engine.poker")

return function(T)
    T.group("state.lua & save.lua")

    local function countSuit(deck, suit)
        local n = 0
        for _, c in ipairs(deck) do
            if c.suit == suit then n = n + 1 end
        end
        return n
    end

    T.test("all 7 starter decks initialize properly", function()
        local red = stateMod.createNewRun("red", "D1")
        T.eq(stateMod.getMaxDiscards(red), 4)
        T.eq(stateMod.getMaxHands(red), 4)
        T.eq(#red.fullDeck, 52)
        T.eq(red.money, 4)

        local blue = stateMod.createNewRun("blue", "D2")
        T.eq(stateMod.getMaxHands(blue), 5)
        T.eq(stateMod.getMaxDiscards(blue), 3)

        local yellow = stateMod.createNewRun("yellow", "D3")
        T.eq(yellow.money, 14)

        local green = stateMod.createNewRun("green", "D4")
        green.money = 100
        stateMod.selectBlind(green)
        green.roundScore = green.roundTarget
        green.pendingScoring = { handType = "high_card", handScore = 0, updatedJokers = {} }
        green.phase = "scoring"
        stateMod.finishScoring(green)
        T.eq(green.phase, "cashout")
        T.eq(green.cashout.interest, 0, "Green deck gives no interest")
        T.eq(green.cashout.handsBonus, green.handsLeft * 2)
        T.eq(green.cashout.discardsBonus, green.discardsLeft * 1)

        local check = stateMod.createNewRun("checkered", "D5")
        T.eq(#check.fullDeck, 52)
        T.eq(countSuit(check.fullDeck, "spades"), 26)
        T.eq(countSuit(check.fullDeck, "hearts"), 26)
        T.eq(countSuit(check.fullDeck, "clubs"), 0)
        T.eq(countSuit(check.fullDeck, "diamonds"), 0)

        local aband = stateMod.createNewRun("abandoned", "D6")
        T.eq(#aband.fullDeck, 40)
        for _, c in ipairs(aband.fullDeck) do
            T.assert(c.rank < 11 or c.rank > 13, "Abandoned deck should have no face cards")
        end

        local plasma = stateMod.createNewRun("plasma", "D7")
        T.eq(stateMod.getBlindTarget(plasma, "small"), stateMod.getBlindTarget(red, "small") * 2)
        T.eq(stateMod.getBlindTarget(plasma, "big"), stateMod.getBlindTarget(red, "big") * 2)
    end)

    T.test("all 9 skip tags function as specified", function()
        -- investment
        local st = stateMod.createNewRun("red", "TAG1")
        st.smallSkipTag = "investment"
        T.assert(stateMod.skipBlind(st))
        T.eq(st.investmentTags, 1)

        -- economy (max $40)
        st = stateMod.createNewRun("red", "TAG2")
        st.money = 12
        st.smallSkipTag = "economy"
        T.assert(stateMod.skipBlind(st))
        T.eq(st.money, 24)
        st.money = 60
        st.bigSkipTag = "economy"
        T.assert(stateMod.skipBlind(st))
        T.eq(st.money, 100)

        -- foil / holographic / polychrome
        for _, ed in ipairs({ "foil", "holographic", "polychrome" }) do
            st = stateMod.createNewRun("red", "TAG_" .. ed)
            st.smallSkipTag = ed
            T.assert(stateMod.skipBlind(st))
            T.eq(st.pendingShopEdition, ed)
        end

        -- coupon
        st = stateMod.createNewRun("red", "TAG_COUPON")
        st.smallSkipTag = "coupon"
        T.assert(stateMod.skipBlind(st))
        T.eq(st.couponActive, true)
        stateMod.openShop(st)
        for _, item in ipairs(st.shop.items) do T.eq(item.cost, 0) end
        for _, pk in ipairs(st.shop.packs) do T.eq(pk.cost, 0) end

        -- d6
        st = stateMod.createNewRun("red", "TAG_D6")
        st.smallSkipTag = "d6"
        T.assert(stateMod.skipBlind(st))
        T.eq(st.freeRerollsNextShop, true)
        stateMod.openShop(st)
        T.eq(st.shop.rerollCost, 0)

        -- orbital (+3 levels to a random hand)
        st = stateMod.createNewRun("red", "TAG_ORBITAL")
        st.smallSkipTag = "orbital"
        T.assert(stateMod.skipBlind(st))
        local lvSum = 0
        for _, hType in ipairs(constants.HAND_ORDER) do
            lvSum = lvSum + st.handLevels[hType].level
        end
        T.eq(lvSum, 12 + 3)

        -- buffoon (gains a joker if room)
        st = stateMod.createNewRun("red", "TAG_BUFFOON")
        st.smallSkipTag = "buffoon"
        T.assert(stateMod.skipBlind(st))
        T.eq(#st.jokers, 1)

        -- Cannot skip Boss Blind
        st.currentBlindKind = "boss"
        local ok = stateMod.skipBlind(st)
        T.eq(ok, false)
    end)

    T.test("full run lifecycle incl. buyAndUseShopItem with full consumable tray and all 5 pack kinds", function()
        local st = stateMod.createNewRun("yellow", "LIFE_1")
        T.assert(stateMod.selectBlind(st))
        T.eq(st.phase, "playing")
        T.eq(#st.hand, 8)

        -- sortHand & reorderHand & reorderJoker
        stateMod.sortHand(st, "suit")
        T.eq(st.sortMode, "suit")
        stateMod.sortHand(st, "rank")
        local h1, h2 = st.hand[1].id, st.hand[2].id
        T.assert(stateMod.reorderHand(st, 1, 2))
        T.eq(st.hand[1].id, h2)
        T.eq(st.hand[2].id, h1)

        st.jokers = { stateMod.makeJoker(st, "joker"), stateMod.makeJoker(st, "greedy_joker") }
        local j1, j2 = st.jokers[1].id, st.jokers[2].id
        T.assert(stateMod.reorderJoker(st, 1, 2))
        T.eq(st.jokers[1].id, j2)
        T.eq(st.jokers[2].id, j1)

        -- Discard with Purple Seal creates a Tarot
        st.hand[1].seal = "purple"
        st.hand[1].debuffed = false
        T.assert(stateMod.toggleSelectCard(st, st.hand[1].id))
        T.assert(stateMod.discardSelected(st))
        T.eq(#st.consumables, 1)
        T.eq(st.consumables[1].kind, "tarot")

        -- Play hand -> score -> win blind -> cashout
        stateMod.toggleSelectCard(st, st.hand[1].id)
        local ok, pRes = stateMod.playSelectedHand(st)
        T.assert(ok and pRes ~= nil)
        T.eq(st.phase, "scoring")
        st.pendingScoring.handScore = st.roundTarget + 100
        local finOk, outcome = stateMod.finishScoring(st)
        T.assert(finOk)
        T.eq(outcome, "cashout")
        T.assert(stateMod.collectCashout(st))
        T.eq(st.phase, "shop")

        -- Give plenty of money and fill consumable tray to test buyAndUseShopItem
        st.money = 200
        st.consumables = {
            stateMod.makeConsumable(st, "the_empress"),
            stateMod.makeConsumable(st, "the_sun"),
        }
        T.eq(#st.consumables, st.maxConsumables)

        -- Inject a Planet item into shop and Buy&Use it even while tray is FULL
        local plItem = {
            id = "si_test_planet",
            kind = "consumable",
            consumable = stateMod.makeConsumable(st, "mercury"),
            cost = 3,
            sold = false,
        }
        st.shop.items[#st.shop.items + 1] = plItem
        local okBuyUse, _, kind = stateMod.buyAndUseShopItem(st, "si_test_planet")
        T.assert(okBuyUse, "buyAndUseShopItem must succeed even when consumable tray is full")
        T.eq(kind, "planet")
        T.eq(st.handLevels.pair.level, 2)
        T.eq(st.lastUsedTarotOrPlanet, "mercury")

        -- Also test Buy&Use with a non-targeted Tarot (The Hermit) when tray is FULL
        local preHermit = st.money
        st.shop.items[#st.shop.items + 1] = {
            id = "si_test_hermit",
            kind = "consumable",
            consumable = stateMod.makeConsumable(st, "the_hermit"),
            cost = 3,
            sold = false,
        }
        local okH, _, hKind = stateMod.buyAndUseShopItem(st, "si_test_hermit")
        T.assert(okH, "buyAndUseShopItem non-targeted tarot must succeed when tray full")
        T.eq(hKind, "tarot")
        T.eq(st.money, preHermit - 3 + 20)
        T.eq(st.lastUsedTarotOrPlanet, "the_hermit")

        -- Targeted tarot must be rejected by buyAndUseShopItem
        st.shop.items[#st.shop.items + 1] = {
            id = "si_test_sun",
            kind = "consumable",
            consumable = stateMod.makeConsumable(st, "the_sun"),
            cost = 3,
            sold = false,
        }
        local okSun = stateMod.buyAndUseShopItem(st, "si_test_sun")
        T.eq(okSun, false, "targeted tarot cannot be bought & used directly without targets")

        -- Also test buying normal shop item (joker) and voucher and reroll
        local jItem = {
            id = "si_test_joker",
            kind = "joker",
            joker = stateMod.makeJoker(st, "abstract_joker"),
            cost = 4,
            sold = false,
        }
        st.shop.items[#st.shop.items + 1] = jItem
        T.assert(stateMod.buyShopItem(st, "si_test_joker"))
        T.eq(#st.jokers, 3)

        T.assert(stateMod.buyVoucher(st))
        local rCost = st.shop.rerollCost
        T.assert(stateMod.rerollShop(st))
        T.assert(st.shop.rerollCost > rCost)

        -- Test all 5 pack kinds: arcana, celestial, buffoon, standard, spectral
        local packDefs = { "arcana_normal", "celestial_normal", "buffoon_normal", "standard_normal", "spectral_normal" }
        for _, pid in ipairs(packDefs) do
            local tpl = data.PACK_TEMPLATES[pid]
            local pk = {
                id = "pk_" .. pid, defId = pid, name = tpl.name, kind = tpl.kind,
                choices = tpl.choices, picks = tpl.picks, cost = 4, sold = false,
            }
            st.shop.packs = { pk }
            T.assert(stateMod.buyPack(st, pk.id), "open pack " .. pid)
            T.assert(st.activePack ~= nil)
            if tpl.kind == "arcana" or tpl.kind == "spectral" then
                T.eq(st.tempHandActive, true)
                T.assert(#st.hand > 0)
            end
            if tpl.kind == "celestial" or tpl.kind == "buffoon" or tpl.kind == "standard" then
                local optId = st.activePack.options[1].id
                T.assert(stateMod.pickPackOption(st, optId), "pick option from " .. pid)
                T.eq(st.activePack, nil)
            else
                T.assert(stateMod.skipPack(st), "skip pack " .. pid)
                T.eq(st.activePack, nil)
            end
        end

        T.assert(stateMod.leaveShop(st))
        T.eq(st.phase, "blind_select")
    end)

    T.test("boss rules: Psychic, Eye, Mouth, Water, Needle, Manacle, Hook, Mark, suit debuffs, Violet Vessel, Crimson Heart", function()
        -- The Psychic: blocks != 5
        local st = stateMod.createNewRun("red", "BOSS_1")
        st.currentBlindKind = "boss"
        st.currentBossId = "the_psychic"
        stateMod.selectBlind(st)
        stateMod.toggleSelectCard(st, st.hand[1].id)
        local ok, msg = stateMod.canPlayHand(st)
        T.eq(ok, false)
        T.contains(msg, "Psychic")
        for i = 2, 5 do stateMod.toggleSelectCard(st, st.hand[i].id) end
        T.eq(stateMod.canPlayHand(st), true)

        -- The Eye: blocks repeat hand type
        st = stateMod.createNewRun("red", "BOSS_EYE")
        st.currentBlindKind = "boss"
        st.currentBossId = "the_eye"
        stateMod.selectBlind(st)
        st.playedHandTypesThisRound = { high_card = true }
        -- Find a non-pair single card
        stateMod.toggleSelectCard(st, st.hand[1].id)
        ok, msg = stateMod.canPlayHand(st)
        T.eq(ok, false)
        T.contains(msg, "Eye")

        -- The Mouth: locks to 1st hand type
        st = stateMod.createNewRun("red", "BOSS_MOUTH")
        st.currentBlindKind = "boss"
        st.currentBossId = "the_mouth"
        stateMod.selectBlind(st)
        st.mouthLockedHandType = "pair"
        stateMod.toggleSelectCard(st, st.hand[1].id)
        ok, msg = stateMod.canPlayHand(st)
        T.eq(ok, false)
        T.contains(msg, "Mouth")

        -- The Water: 0 discards
        st = stateMod.createNewRun("red", "BOSS_WATER")
        st.currentBlindKind = "boss"
        st.currentBossId = "the_water"
        stateMod.selectBlind(st)
        T.eq(st.discardsLeft, 0)

        -- The Needle: 1 hand
        st = stateMod.createNewRun("red", "BOSS_NEEDLE")
        st.currentBlindKind = "boss"
        st.currentBossId = "the_needle"
        stateMod.selectBlind(st)
        T.eq(st.handsLeft, 1)

        -- The Manacle: -1 hand size
        st = stateMod.createNewRun("red", "BOSS_MANACLE")
        st.currentBlindKind = "boss"
        st.currentBossId = "the_manacle"
        stateMod.selectBlind(st)
        T.eq(#st.hand, 7)

        -- The Hook: discards 2 random cards after non-winning hand
        st = stateMod.createNewRun("red", "BOSS_HOOK")
        st.currentBlindKind = "boss"
        st.currentBossId = "the_hook"
        stateMod.selectBlind(st)
        stateMod.toggleSelectCard(st, st.hand[1].id)
        stateMod.playSelectedHand(st)
        st.pendingScoring.handScore = 1
        local prevDiscard = #st.discardPile
        stateMod.finishScoring(st)
        T.eq(#st.discardPile, prevDiscard + 3) -- 1 played + 2 hooked

        -- The Mark: face cards drawn faceDown
        st = stateMod.createNewRun("red", "BOSS_MARK")
        st.currentBlindKind = "boss"
        st.currentBossId = "the_mark"
        stateMod.selectBlind(st)
        for _, c in ipairs(st.hand) do
            if poker.isFaceCard(c, false) then
                T.eq(c.faceDown, true, "face card must be faceDown under The Mark")
            else
                T.eq(c.faceDown, false)
            end
        end

        -- Suit debuffs
        local suitBosses = { the_club = "clubs", the_goad = "spades", the_head = "hearts", the_window = "diamonds" }
        for bId, suit in pairs(suitBosses) do
            st = stateMod.createNewRun("red", "BOSS_" .. bId)
            st.currentBlindKind = "boss"
            st.currentBossId = bId
            stateMod.selectBlind(st)
            for _, c in ipairs(st.fullDeck) do
                T.eq(c.debuffed, c.suit == suit, bId .. " debuff mismatch for " .. c.suit)
            end
        end

        -- Violet Vessel (6x)
        st = stateMod.createNewRun("red", "BOSS_VV")
        st.ante = 8
        st.currentBlindKind = "boss"
        st.currentBossId = "violet_vessel"
        T.eq(stateMod.getBlindTarget(st, "boss"), constants.getAnteBaseChips(8) * 6)

        -- Crimson Heart picks a disabled joker
        st = stateMod.createNewRun("red", "BOSS_CH")
        st.currentBlindKind = "boss"
        st.currentBossId = "crimson_heart"
        st.jokers = { stateMod.makeJoker(st, "joker"), stateMod.makeJoker(st, "bull") }
        stateMod.selectBlind(st)
        T.assert(st.crimsonDisabledJokerId ~= nil)
    end)

    T.test("key Tarots & Spectrals", function()
        local st = stateMod.createNewRun("red", "CONS_TEST")
        stateMod.selectBlind(st)
        st.jokers = {
            stateMod.makeJoker(st, "joker"),
            stateMod.makeJoker(st, "bull"),
        }
        st.jokers[1].sellValue = 30
        st.jokers[2].sellValue = 30

        -- Death: left converted to right
        local cLeft, cRight = st.hand[1], st.hand[2]
        cLeft.suit, cLeft.rank, cLeft.enhancement = "clubs", 2, nil
        cRight.suit, cRight.rank, cRight.enhancement, cRight.edition, cRight.seal = "hearts", 14, "glass", "polychrome", "red"
        local death = stateMod.makeConsumable(st, "death")
        st.consumables = { death }
        T.assert(stateMod.useConsumable(st, death.id, { cRight.id, cLeft.id })) -- reversed input order still respects left-to-right hand order!
        T.eq(cLeft.suit, "hearts")
        T.eq(cLeft.rank, 14)
        T.eq(cLeft.enhancement, "glass")
        T.eq(cLeft.edition, "polychrome")
        T.eq(cLeft.seal, "red")

        -- The Fool copies last used Tarot/Planet even when tray was FULL (2/2)
        st.consumables = {
            stateMod.makeConsumable(st, "the_hermit"),
            stateMod.makeConsumable(st, "the_fool"),
        }
        st.money = 50
        T.assert(stateMod.useConsumable(st, st.consumables[1].id))
        T.eq(st.money, 70, "Hermit caps at +$20")
        T.eq(st.lastUsedTarotOrPlanet, "the_hermit")
        -- Refill tray to 2/2 with Fool + filler, then use Fool
        st.consumables[#st.consumables + 1] = stateMod.makeConsumable(st, "the_sun")
        T.eq(#st.consumables, 2)
        T.assert(stateMod.useConsumable(st, st.consumables[1].id))
        T.eq(#st.consumables, 2)
        T.eq(st.consumables[2].defId, "the_hermit")

        -- Strength (A -> 2 wrap)
        local aceCard = st.hand[1]
        aceCard.rank = 14
        local str = stateMod.makeConsumable(st, "strength")
        st.consumables = { str }
        T.assert(stateMod.useConsumable(st, str.id, { aceCard.id }))
        T.eq(aceCard.rank, 2)

        -- Wheel of Fortune (deterministic check: runs cleanly and either hits or says Nope!)
        local wof = stateMod.makeConsumable(st, "wheel_of_fortune")
        st.consumables = { wof }
        local wOk, wMsg = stateMod.useConsumable(st, wof.id)
        T.assert(wOk and type(wMsg) == "string")

        -- Hanged Man destroys up to 2 cards
        local deckBefore = #st.fullDeck
        local hm = stateMod.makeConsumable(st, "hanged_man")
        st.consumables = { hm }
        T.assert(stateMod.useConsumable(st, hm.id, { st.hand[1].id, st.hand[2].id }))
        T.eq(#st.fullDeck, deckBefore - 2)

        -- Temperance ($50 cap)
        st.money = 0
        local temp = stateMod.makeConsumable(st, "temperance")
        st.consumables = { temp }
        T.assert(stateMod.useConsumable(st, temp.id))
        T.eq(st.money, 50)

        -- Aura, Deja Vu, Talisman, Cryptid
        local target = st.hand[1]
        local aura = stateMod.makeConsumable(st, "aura")
        st.consumables = { aura }
        T.assert(stateMod.useConsumable(st, aura.id, { target.id }))
        T.assert(target.edition ~= nil)

        local dv = stateMod.makeConsumable(st, "deja_vu")
        st.consumables = { dv }
        T.assert(stateMod.useConsumable(st, dv.id, { target.id }))
        T.eq(target.seal, "red")

        local tal = stateMod.makeConsumable(st, "talisman")
        st.consumables = { tal }
        T.assert(stateMod.useConsumable(st, tal.id, { target.id }))
        T.eq(target.seal, "gold")

        local deckPreCrypt = #st.fullDeck
        local cry = stateMod.makeConsumable(st, "cryptid")
        st.consumables = { cry }
        T.assert(stateMod.useConsumable(st, cry.id, { target.id }))
        T.eq(#st.fullDeck, deckPreCrypt + 2)

        -- Immolate destroys 5 random cards & grants $20
        local deckPreImm = #st.fullDeck
        local mPreImm = st.money
        local imm = stateMod.makeConsumable(st, "immolate")
        st.consumables = { imm }
        T.assert(stateMod.useConsumable(st, imm.id))
        T.eq(#st.fullDeck, deckPreImm - 5)
        T.eq(st.money, mPreImm + 20)

        -- Hex leaves 1 polychrome joker
        local hex = stateMod.makeConsumable(st, "hex")
        st.consumables = { hex }
        st.jokers = { stateMod.makeJoker(st, "joker"), stateMod.makeJoker(st, "bull") }
        T.assert(stateMod.useConsumable(st, hex.id))
        T.eq(#st.jokers, 1)
        T.eq(st.jokers[1].edition, "polychrome")

        -- Black Hole upgrades all 12 hands by +1
        local preLevels = {}
        for _, hType in ipairs(constants.HAND_ORDER) do preLevels[hType] = st.handLevels[hType].level end
        local bh = stateMod.makeConsumable(st, "black_hole")
        st.consumables = { bh }
        T.assert(stateMod.useConsumable(st, bh.id))
        for _, hType in ipairs(constants.HAND_ORDER) do
            T.eq(st.handLevels[hType].level, preLevels[hType] + 1)
        end
    end)

    T.test("Ante 8 Boss Victory -> continueEndless -> Ante 9 Shop, and Game Over", function()
        local st = stateMod.createNewRun("red", "WIN_RUN")
        st.ante = 8
        st.currentBlindKind = "boss"
        st.currentBossId = "violet_vessel"
        T.assert(stateMod.selectBlind(st))
        stateMod.toggleSelectCard(st, st.hand[1].id)
        T.assert(stateMod.playSelectedHand(st))
        st.pendingScoring.handScore = st.roundTarget
        local ok, out = stateMod.finishScoring(st)
        T.assert(ok and out == "cashout")
        local cOk, cOut = stateMod.collectCashout(st)
        T.assert(cOk and cOut == "victory")
        T.eq(st.phase, "victory")

        T.assert(stateMod.continueEndless(st))
        T.eq(st.endlessMode, true)
        T.eq(st.ante, 9)
        T.eq(st.phase, "shop")

        -- Game Over when out of hands
        local lo = stateMod.createNewRun("red", "LOSE_RUN")
        T.assert(stateMod.selectBlind(lo))
        while lo.phase == "playing" do
            stateMod.toggleSelectCard(lo, lo.hand[1].id)
            stateMod.playSelectedHand(lo)
            lo.pendingScoring.handScore = 1
            stateMod.finishScoring(lo)
        end
        T.eq(lo.phase, "game_over")
    end)

    T.test("save.serialize / save.deserialize roundtrip equality", function()
        local complex = {
            arr = { 1, 2, 3, "four", true, false },
            special = "line1\nline2\t\"quoted\"\\backslash",
            nested = {
                a = { b = { c = -42.5 } },
                ["non-ident key"] = 99,
                [true] = "boolkey",
            },
        }
        local ser = saveMod.serialize(complex)
        local back, err = saveMod.deserialize(ser)
        T.eq(err, nil)
        T.deepEq(back, complex)

        -- Mid-run state
        local st = stateMod.createNewRun("plasma", "SAVE_RT")
        stateMod.selectBlind(st)
        st.jokers = { stateMod.makeJoker(st, "blueprint", "polychrome") }
        local backRun, rErr = saveMod.deserialize(saveMod.serialize(st))
        T.eq(rErr, nil)
        T.deepEq(backRun, st)

        -- Mid-shop state
        stateMod.openShop(st)
        local backShop, sErr = saveMod.deserialize(saveMod.serialize(st))
        T.eq(sErr, nil)
        T.deepEq(backShop, st)

        -- Circular table terminates cleanly and malformed strings return (nil, err)
        local cyc = { name = "loop" }
        cyc.self = cyc
        local cycBack, cErr = saveMod.deserialize(saveMod.serialize(cyc))
        T.eq(cErr, nil)
        T.eq(cycBack.name, "loop")
        T.eq(cycBack.self, nil)

        local bad, bErr = saveMod.deserialize("return { unclosed = ")
        T.eq(bad, nil)
        T.assert(bErr ~= nil)

        local trail, tErr = saveMod.deserialize("return {1, 2} garbage")
        T.eq(trail, nil)
        T.assert(tErr ~= nil, "Trailing garbage should be rejected")
    end)

    T.test("regression: full-tray High Priestess/Emperor & mid-round boss debuff refresh", function()
        -- 1. High Priestess / Emperor fail cleanly when consumable slots are full in shop
        local st = stateMod.createNewRun("red", "REG_HP")
        stateMod.openShop(st)
        st.money = 20
        st.consumables = {
            stateMod.makeConsumable(st, "the_sun"),
            stateMod.makeConsumable(st, "the_moon"),
        }
        st.shop.items = {
            { id = "hp1", kind = "consumable", consumable = stateMod.makeConsumable(st, "high_priestess"), cost = 3, sold = false },
            { id = "emp1", kind = "consumable", consumable = stateMod.makeConsumable(st, "the_emperor"), cost = 3, sold = false },
        }
        local ok1 = stateMod.buyAndUseShopItem(st, "hp1")
        local ok2 = stateMod.buyAndUseShopItem(st, "emp1")
        T.eq(ok1, false)
        T.eq(ok2, false)
        T.eq(st.money, 20)
        T.eq(st.shop.items[1].sold, false)
        T.eq(st.shop.items[2].sold, false)

        -- 2. Suit conversion & selling Smeared Joker mid-round recompute boss debuffs
        local st2 = stateMod.createNewRun("red", "REG_DEBUFF")
        st2.currentBlindKind = "boss"
        st2.currentBossId = "the_club"
        local sm = stateMod.makeJoker(st2, "smeared_joker")
        st2.jokers = { sm }
        T.assert(stateMod.selectBlind(st2))
        local spadeCard, clubCard
        for _, c in ipairs(st2.hand) do
            if c.suit == "spades" then spadeCard = c end
            if c.suit == "clubs" then clubCard = c end
        end
        if not spadeCard then
            spadeCard = st2.hand[1]
            spadeCard.suit = "spades"
            spadeCard.debuffed = true
        end
        if not clubCard then
            clubCard = st2.hand[2]
            clubCard.suit = "clubs"
            clubCard.debuffed = true
        end
        T.eq(spadeCard.debuffed, true, "Spades debuffed under The Club + Smeared")
        T.assert(stateMod.sellJoker(st2, sm.id))
        T.eq(spadeCard.debuffed, false, "Selling Smeared clears Spade debuff")

        local sun = stateMod.makeConsumable(st2, "the_sun")
        st2.consumables = { sun }
        T.assert(stateMod.useConsumable(st2, sun.id, { clubCard.id }))
        T.eq(clubCard.suit, "hearts")
        T.eq(clubCard.debuffed, false, "Converting Club -> Heart clears debuff")
    end)

    T.test("multi-ante stress run completes rounds, shops, and packs without crashes", function()
        local st = stateMod.createNewRun("blue", "STRESS_99")
        st.money = 120
        for round = 1, 9 do
            if st.phase == "blind_select" then
                T.assert(stateMod.selectBlind(st))
            end
            stateMod.toggleSelectCard(st, st.hand[1].id)
            stateMod.toggleSelectCard(st, st.hand[2].id)
            T.assert(stateMod.playSelectedHand(st))
            -- Ensure blind beaten so we advance through shop/antes
            st.pendingScoring.handScore = st.roundTarget
            local ok, outcome = stateMod.finishScoring(st)
            T.assert(ok and outcome == "cashout")
            local cok, cout = stateMod.collectCashout(st)
            T.assert(cok)
            if cout == "victory" then
                stateMod.continueEndless(st)
            end
            T.eq(st.phase, "shop")
            if st.shop.packs[1] and st.money >= st.shop.packs[1].cost then
                stateMod.buyPack(st, st.shop.packs[1].id)
                if st.activePack then stateMod.skipPack(st) end
            end
            if st.shop.voucher and st.money >= st.shop.voucher.cost then
                stateMod.buyVoucher(st)
            end
            stateMod.leaveShop(st)
        end
        T.eq(st.ante, 4)
        T.eq(st.stats.blindsBeaten, 9)
    end)
end
