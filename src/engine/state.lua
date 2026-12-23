-- Pure game state management for the Balatro-inspired engine
local rng = require("src.engine.rng")
local constants = require("src.engine.constants")
local data = require("src.engine.data")
local jokersMod = require("src.engine.jokers")
local poker = require("src.engine.poker")
local scoring = require("src.engine.scoring")

local stateMod = {}

local function shallowCopy(t)
    local out = {}
    for k, v in pairs(t) do
        out[k] = v
    end
    return out
end

local function nextId(state, prefix)
    state.nextId = (state.nextId or 0) + 1
    return prefix .. "_" .. tostring(state.nextId)
end

local function notify(state, msg)
    state.lastMessage = msg
    return msg
end

local function indexOfCard(list, cardId)
    for i, c in ipairs(list) do
        if c.id == cardId then
            return i
        end
    end
    return nil
end

local function removeCardById(list, cardId)
    local idx = indexOfCard(list, cardId)
    if idx then
        return table.remove(list, idx)
    end
    return nil
end

local function bumpHolograms(state)
    for _, j in ipairs(state.jokers or {}) do
        if j.defId == "hologram" then
            j.state = j.state or { xmult = 1 }
            j.state.xmult = (j.state.xmult or 1) + 0.25
        end
    end
end

local function bumpConstellations(state)
    for _, j in ipairs(state.jokers or {}) do
        if j.defId == "constellation" then
            j.state = j.state or { xmult = 1 }
            j.state.xmult = math.floor(((j.state.xmult or 1) + 0.1) * 100 + 0.5) / 100
        end
    end
end

function stateMod.getMaxHands(state)
    local h = 4
    if state.deckId == "blue" then h = h + 1 end
    if state.ownedVouchers and state.ownedVouchers.grabber then h = h + 1 end
    return h
end

function stateMod.getMaxDiscards(state)
    local d = 3
    if state.deckId == "red" then d = d + 1 end
    if state.ownedVouchers and state.ownedVouchers.wasteful then d = d + 1 end
    return d
end

function stateMod.getEffectiveHandSize(state)
    local s = state.baseHandSize or 8
    if state.ownedVouchers and state.ownedVouchers.paint_brush then
        s = s + 1
    end
    if state.phase ~= "shop" and state.currentBlindKind == "boss" and state.currentBossId == "the_manacle" then
        s = math.max(1, s - 1)
    end
    return s
end

function stateMod.isBossActive(state, bossId)
    return state.currentBlindKind == "boss" and state.currentBossId == bossId
end

function stateMod.makeCard(state, suit, rank, opts)
    opts = opts or {}
    return {
        id = nextId(state, "c"),
        suit = suit,
        rank = rank,
        enhancement = opts.enhancement,
        edition = opts.edition,
        seal = opts.seal,
        bonusChips = opts.bonusChips or 0,
        debuffed = false,
        faceDown = false,
    }
end

local function cloneCardWithNewId(state, card)
    local c = shallowCopy(card)
    c.id = nextId(state, "c")
    c.debuffed = false
    c.faceDown = false
    return c
end

local function editionSellBonus(edition)
    if edition == "foil" then return 1
    elseif edition == "holographic" then return 2
    elseif edition == "polychrome" then return 2
    end
    return 0
end

local function editionCostBonus(edition)
    if edition == "foil" then return 2
    elseif edition == "holographic" then return 3
    elseif edition == "polychrome" then return 5
    end
    return 0
end

function stateMod.makeJoker(state, defId, edition)
    local def = jokersMod.JOKER_DEFS[defId] or jokersMod.JOKER_DEFS.joker
    local cost = def.cost + editionCostBonus(edition)
    return {
        id = nextId(state, "j"),
        defId = def.id,
        name = def.name,
        rarity = def.rarity,
        edition = edition,
        cost = cost,
        sellValue = math.max(1, math.floor(def.cost / 2)) + editionSellBonus(edition),
        state = jokersMod.createInitialState(def.id),
    }
end

function stateMod.makeConsumable(state, defId)
    local def = data.getConsumableDef(defId)
    if not def then return nil end
    return {
        id = nextId(state, "k"),
        defId = def.id,
        kind = def.kind,
        name = def.name,
        cost = def.cost or 3,
        sellValue = math.max(1, math.floor((def.cost or 3) / 2)),
    }
end

local function rollEdition(state, allowPoly)
    local mult = (state.ownedVouchers and state.ownedVouchers.hone) and 2 or 1
    local f
    f, state.rngState = rng.nextFloat(state.rngState)
    if allowPoly ~= false and f < 0.01 * mult then
        return "polychrome"
    elseif f < 0.04 * mult then
        return "holographic"
    elseif f < 0.08 * mult then
        return "foil"
    end
    return nil
end

local function pickRandomJokerDefId(state, excludeMap)
    excludeMap = excludeMap or {}
    local owned = {}
    for _, j in ipairs(state.jokers or {}) do
        owned[j.defId] = true
    end

    local f
    f, state.rngState = rng.nextFloat(state.rngState)
    local desiredRarity
    if f < 0.70 then
        desiredRarity = "common"
    elseif f < 0.95 then
        desiredRarity = "uncommon"
    else
        desiredRarity = "rare"
    end

    local function buildPool(rarity)
        local pool = {}
        for _, id in ipairs(jokersMod.JOKER_IDS) do
            local def = jokersMod.JOKER_DEFS[id]
            if def and def.rarity ~= "legendary" then
                if (not rarity or def.rarity == rarity)
                    and not owned[id]
                    and not excludeMap[id]
                    and (not def.requiresExtinctGrosMichel or state.grosMichelExtinct)
                then
                    pool[#pool + 1] = id
                end
            end
        end
        return pool
    end

    local pool = buildPool(desiredRarity)
    if #pool == 0 then pool = buildPool(nil) end
    if #pool == 0 then
        -- Fallback allowing owned duplicates except legendary/locked cavendish
        for _, id in ipairs(jokersMod.JOKER_IDS) do
            local def = jokersMod.JOKER_DEFS[id]
            if def and def.rarity ~= "legendary"
                and (not def.requiresExtinctGrosMichel or state.grosMichelExtinct)
            then
                pool[#pool + 1] = id
            end
        end
    end

    local picked
    picked, state.rngState = rng.pickRandom(state.rngState, pool)
    return picked or "joker"
end

local function pickRandomPlanetId(state, includeSecret)
    local pool = {}
    for _, id in ipairs(data.PLANET_IDS) do
        local def = data.PLANETS[id]
        local unlocked = not def.secret
            or includeSecret
            or (state.handLevels[def.handType] and (state.handLevels[def.handType].playedCount or 0) > 0)
        if unlocked then
            pool[#pool + 1] = id
        end
    end
    local picked
    picked, state.rngState = rng.pickRandom(state.rngState, pool)
    return picked or "pluto"
end

local function pickRandomTarotId(state, excludeMap)
    excludeMap = excludeMap or {}
    local pool = {}
    for _, id in ipairs(data.TAROT_IDS) do
        if not excludeMap[id] then
            pool[#pool + 1] = id
        end
    end
    if #pool == 0 then pool = data.TAROT_IDS end
    local picked
    picked, state.rngState = rng.pickRandom(state.rngState, pool)
    return picked or "the_fool"
end

local function pickRandomSpectralId(state, excludeMap)
    excludeMap = excludeMap or {}
    local pool = {}
    for _, id in ipairs(data.SPECTRAL_IDS) do
        if not excludeMap[id] then
            pool[#pool + 1] = id
        end
    end
    if #pool == 0 then pool = data.SPECTRAL_IDS end
    local picked
    picked, state.rngState = rng.pickRandom(state.rngState, pool)
    return picked or "aura"
end

local function pickBossForAnte(state, ante)
    local isFinisherAnte = (ante > 0 and ante % 8 == 0)
    local pool = {}
    local fallback = {}
    for _, id in ipairs(data.BOSS_BLIND_IDS) do
        local def = data.BOSS_BLINDS[id]
        local eligible = isFinisherAnte and def.finisher or (not def.finisher and def.minAnte <= ante)
        if eligible then
            fallback[#fallback + 1] = id
            if not (state.seenBosses and state.seenBosses[id]) then
                pool[#pool + 1] = id
            end
        end
    end
    if #pool == 0 then pool = fallback end
    local picked
    picked, state.rngState = rng.pickRandom(state.rngState, pool)
    picked = picked or (isFinisherAnte and "violet_vessel" or "the_hook")
    state.seenBosses = state.seenBosses or {}
    state.seenBosses[picked] = true
    return picked
end

local function generateAnteBlinds(state, ante)
    local tag1, tag2
    tag1, state.rngState = rng.pickRandom(state.rngState, data.TAG_IDS)
    local otherTags = {}
    for _, tid in ipairs(data.TAG_IDS) do
        if tid ~= tag1 then otherTags[#otherTags + 1] = tid end
    end
    tag2, state.rngState = rng.pickRandom(state.rngState, otherTags)
    state.smallSkipTag = tag1 or "economy"
    state.bigSkipTag = tag2 or "coupon"
    state.currentBossId = pickBossForAnte(state, ante)
    state.blindProgress = { small = "available", big = "locked", boss = "locked" }
    state.currentBlindKind = "small"
end

local function buildStartingDeck(state, deckId)
    local deck = {}
    if deckId == "checkered" then
        for _ = 1, 2 do
            for _, suit in ipairs({ "spades", "hearts" }) do
                for _, rank in ipairs(constants.RANKS) do
                    deck[#deck + 1] = stateMod.makeCard(state, suit, rank)
                end
            end
        end
    elseif deckId == "abandoned" then
        for _, suit in ipairs(constants.SUITS) do
            for _, rank in ipairs(constants.RANKS) do
                if rank ~= 11 and rank ~= 12 and rank ~= 13 then
                    deck[#deck + 1] = stateMod.makeCard(state, suit, rank)
                end
            end
        end
    else
        for _, suit in ipairs(constants.SUITS) do
            for _, rank in ipairs(constants.RANKS) do
                deck[#deck + 1] = stateMod.makeCard(state, suit, rank)
            end
        end
    end
    return deck
end

function stateMod.createNewRun(deckId, seed)
    deckId = (deckId and data.DECKS[deckId]) and deckId or "red"
    local runSeed = (seed and seed ~= "") and tostring(seed):upper() or rng.generateRandomSeed()
    local st = {
        seed = runSeed,
        rngState = rng.hashSeed(runSeed),
        nextId = 0,
        deckId = deckId,
        phase = "blind_select",
        ante = 1,
        round = 0,
        endlessMode = false,

        money = (deckId == "yellow") and 14 or 4,
        baseHandSize = 8,
        maxJokers = 5,
        maxConsumables = 2,
        sortMode = "rank",

        handsLeft = 4,
        discardsLeft = 3,
        handsPlayedThisRound = 0,
        roundScore = 0,
        roundTarget = 0,
        playedHandTypesThisRound = {},
        mouthLockedHandType = nil,
        crimsonDisabledJokerId = nil,

        fullDeck = {},
        drawPile = {},
        hand = {},
        discardPile = {},
        selectedCardIds = {},
        lastPlayedCards = {},

        jokers = {},
        consumables = {},
        ownedVouchers = {},
        handLevels = data.createInitialHandLevels(),
        seenBosses = {},
        grosMichelExtinct = false,
        lastUsedTarotOrPlanet = nil,

        -- Tags & shop modifiers
        investmentTags = 0,
        pendingShopEdition = nil,
        couponActive = false,
        freeRerollsNextShop = false,
        anteVoucherId = nil,

        shop = nil,
        activePack = nil,
        tempHandActive = false,
        pendingScoring = nil,
        cashout = nil,
        lastMessage = nil,

        stats = {
            handsPlayed = 0,
            cardsDiscarded = 0,
            bestHandScore = 0,
            moneyEarned = 0,
            blindsBeaten = 0,
            blindsSkipped = 0,
        },
    }

    st.fullDeck = buildStartingDeck(st, deckId)
    st.handsLeft = stateMod.getMaxHands(st)
    st.discardsLeft = stateMod.getMaxDiscards(st)
    generateAnteBlinds(st, 1)
    return st
end

function stateMod.getBlindTarget(state, blindKind)
    blindKind = blindKind or state.currentBlindKind or "small"
    local base = constants.getAnteBaseChips(state.ante)
    local mult = 1
    if blindKind == "big" then
        mult = 1.5
    elseif blindKind == "boss" then
        local boss = data.BOSS_BLINDS[state.currentBossId]
        mult = boss and boss.scoreMult or 2
    end
    if state.deckId == "plasma" then
        mult = mult * 2
    end
    return math.floor(base * mult)
end

local function applyBossDebuffsToDeck(state, preserveFaceDown)
    local opts = scoring.getActivePokerOptions(state)
    local bossSuitMap = {
        the_club = "clubs",
        the_goad = "spades",
        the_head = "hearts",
        the_window = "diamonds",
    }
    local debuffSuit = (state.currentBlindKind == "boss") and bossSuitMap[state.currentBossId] or nil
    for _, card in ipairs(state.fullDeck) do
        card.debuffed = false
        if not preserveFaceDown then
            card.faceDown = false
        end
        if debuffSuit and card.enhancement ~= "stone" then
            if poker.cardMatchesSuit(card, debuffSuit, opts.smeared) then
                card.debuffed = true
            end
        end
    end
end

local function pickCrimsonHeartTarget(state)
    if stateMod.isBossActive(state, "crimson_heart") and #state.jokers > 0 then
        local j
        j, state.rngState = rng.pickRandom(state.rngState, state.jokers)
        state.crimsonDisabledJokerId = j and j.id or nil
    else
        state.crimsonDisabledJokerId = nil
    end
end

local function drawCardsToHandSize(state, targetSize)
    local want = targetSize or stateMod.getEffectiveHandSize(state)
    local opts = scoring.getActivePokerOptions(state)
    local isMark = stateMod.isBossActive(state, "the_mark")
    while #state.hand < want and #state.drawPile > 0 do
        local card = table.remove(state.drawPile, 1)
        if isMark and poker.isFaceCard(card, opts.pareidolia) then
            card.faceDown = true
        else
            card.faceDown = false
        end
        state.hand[#state.hand + 1] = card
    end
end

function stateMod.sortHand(state, mode)
    if mode then
        state.sortMode = mode
    end
    local m = state.sortMode or "rank"
    table.sort(state.hand, function(a, b)
        local aStone = (a.enhancement == "stone")
        local bStone = (b.enhancement == "stone")
        if aStone ~= bStone then
            return not aStone
        end
        if m == "suit" then
            local sa = constants.SUIT_ORDER[a.suit] or 9
            local sb = constants.SUIT_ORDER[b.suit] or 9
            if sa ~= sb then return sa < sb end
            if a.rank ~= b.rank then return a.rank > b.rank end
            return a.id < b.id
        else
            if a.rank ~= b.rank then return a.rank > b.rank end
            local sa = constants.SUIT_ORDER[a.suit] or 9
            local sb = constants.SUIT_ORDER[b.suit] or 9
            if sa ~= sb then return sa < sb end
            return a.id < b.id
        end
    end)
end

function stateMod.selectBlind(state)
    if state.phase ~= "blind_select" then
        return false, "Not in blind select"
    end
    state.round = (state.round or 0) + 1
    state.phase = "playing"
    state.roundScore = 0
    state.roundTarget = stateMod.getBlindTarget(state, state.currentBlindKind)
    state.handsLeft = stateMod.getMaxHands(state)
    state.discardsLeft = stateMod.getMaxDiscards(state)
    state.handsPlayedThisRound = 0
    state.playedHandTypesThisRound = {}
    state.mouthLockedHandType = nil
    state.selectedCardIds = {}
    state.lastPlayedCards = {}
    state.pendingScoring = nil
    state.tempHandActive = false

    -- Boss setup
    if stateMod.isBossActive(state, "the_water") then
        state.discardsLeft = 0
    elseif stateMod.isBossActive(state, "the_needle") then
        state.handsLeft = 1
    end

    applyBossDebuffsToDeck(state)
    pickCrimsonHeartTarget(state)

    state.hand = {}
    state.discardPile = {}
    state.drawPile, state.rngState = rng.shuffle(state.rngState, state.fullDeck)
    drawCardsToHandSize(state)
    stateMod.sortHand(state)
    notify(state, "Round " .. tostring(state.round) .. " started")
    return true
end

local function advanceBlindSlot(state)
    if state.currentBlindKind == "small" then
        state.currentBlindKind = "big"
        state.blindProgress.big = "available"
    elseif state.currentBlindKind == "big" then
        state.currentBlindKind = "boss"
        state.blindProgress.boss = "available"
    else
        state.ante = (state.ante or 1) + 1
        state.anteVoucherId = nil
        generateAnteBlinds(state, state.ante)
    end
end

function stateMod.skipBlind(state)
    if state.phase ~= "blind_select" then
        return false, "Not in blind select"
    end
    if state.currentBlindKind == "boss" then
        return false, "Cannot skip Boss Blind"
    end

    local tagId = (state.currentBlindKind == "small") and state.smallSkipTag or state.bigSkipTag
    local tagDef = data.TAGS[tagId]
    local msg = "Skipped! "

    if tagId == "investment" then
        state.investmentTags = (state.investmentTags or 0) + 1
        msg = msg .. "Investment Tag (+$25 on Boss)"
    elseif tagId == "economy" then
        local gain = math.min(40, math.max(0, state.money or 0))
        state.money = (state.money or 0) + gain
        state.stats.moneyEarned = (state.stats.moneyEarned or 0) + gain
        msg = msg .. "Economy Tag (+$" .. tostring(gain) .. ")"
    elseif tagId == "foil" or tagId == "holographic" or tagId == "polychrome" then
        state.pendingShopEdition = tagId
        msg = msg .. (tagDef and tagDef.name or tagId)
    elseif tagId == "coupon" then
        state.couponActive = true
        msg = msg .. "Coupon Tag (Next shop free)"
    elseif tagId == "d6" then
        state.freeRerollsNextShop = true
        msg = msg .. "D6 Tag ($0 rerolls next shop)"
    elseif tagId == "orbital" then
        local hType
        hType, state.rngState = rng.pickRandom(state.rngState, constants.HAND_ORDER)
        if hType and state.handLevels[hType] then
            state.handLevels[hType].level = state.handLevels[hType].level + 3
            msg = msg .. "Orbital: " .. state.handLevels[hType].name .. " +3 Lv"
        end
    elseif tagId == "buffoon" then
        if #state.jokers < state.maxJokers then
            local jDefId = pickRandomJokerDefId(state)
            local newJ = stateMod.makeJoker(state, jDefId, rollEdition(state, true))
            state.jokers[#state.jokers + 1] = newJ
            msg = msg .. "Buffoon: Got " .. newJ.name
        else
            msg = msg .. "Buffoon: No Joker room"
        end
    end

    state.blindProgress[state.currentBlindKind] = "skipped"
    state.stats.blindsSkipped = (state.stats.blindsSkipped or 0) + 1
    advanceBlindSlot(state)
    notify(state, msg)
    return true, tagId
end

function stateMod.toggleSelectCard(state, cardId)
    if state.phase ~= "playing" and not (state.phase == "shop" and state.activePack and state.tempHandActive) then
        return false
    end
    for i, id in ipairs(state.selectedCardIds) do
        if id == cardId then
            table.remove(state.selectedCardIds, i)
            return true, false
        end
    end
    if #state.selectedCardIds >= 5 then
        return false
    end
    if not indexOfCard(state.hand, cardId) then
        return false
    end
    state.selectedCardIds[#state.selectedCardIds + 1] = cardId
    return true, true
end

function stateMod.getSelectedCards(state)
    local selMap = {}
    for _, id in ipairs(state.selectedCardIds or {}) do
        selMap[id] = true
    end
    -- Preserve left-to-right order in hand
    local out = {}
    for _, card in ipairs(state.hand or {}) do
        if selMap[card.id] then
            out[#out + 1] = card
        end
    end
    return out
end

local function reorderArray(arr, fromIdx, toIdx)
    if not arr or fromIdx < 1 or fromIdx > #arr or toIdx < 1 or toIdx > #arr or fromIdx == toIdx then
        return false
    end
    local item = table.remove(arr, fromIdx)
    table.insert(arr, toIdx, item)
    return true
end

function stateMod.reorderHand(state, fromIdx, toIdx)
    return reorderArray(state.hand, fromIdx, toIdx)
end

function stateMod.reorderJoker(state, fromIdx, toIdx)
    return reorderArray(state.jokers, fromIdx, toIdx)
end

function stateMod.canPlayHand(state)
    if state.phase ~= "playing" then
        return false, "Not playing"
    end
    if (state.handsLeft or 0) <= 0 then
        return false, "No hands left"
    end
    local sel = stateMod.getSelectedCards(state)
    if #sel < 1 then
        return false, "Select 1 to 5 cards"
    end
    if #sel > 5 then
        return false, "Maximum 5 cards"
    end
    if stateMod.isBossActive(state, "the_psychic") and #sel ~= 5 then
        return false, "The Psychic: Must play 5 cards"
    end
    local opts = scoring.getActivePokerOptions(state)
    local eval = poker.evaluateHand(sel, opts)
    if stateMod.isBossActive(state, "the_eye") and state.playedHandTypesThisRound[eval.type] then
        return false, "The Eye: No repeat hand types"
    end
    if stateMod.isBossActive(state, "the_mouth") and state.mouthLockedHandType and state.mouthLockedHandType ~= eval.type then
        local lockedName = state.handLevels[state.mouthLockedHandType] and state.handLevels[state.mouthLockedHandType].name or state.mouthLockedHandType
        return false, "The Mouth: Must play " .. lockedName
    end
    return true, nil
end

function stateMod.playSelectedHand(state)
    local ok, reason = stateMod.canPlayHand(state)
    if not ok then
        return false, reason
    end
    local played = stateMod.getSelectedCards(state)
    local playedMap = {}
    for _, c in ipairs(played) do
        playedMap[c.id] = true
    end
    local held = {}
    for _, c in ipairs(state.hand) do
        if not playedMap[c.id] then
            held[#held + 1] = c
        end
    end

    local result, nextRng = scoring.evaluateHandScoring(state, played, held)
    state.rngState = nextRng

    -- Update hand statistics
    local hl = state.handLevels[result.handType]
    if hl then
        hl.playedCount = (hl.playedCount or 0) + 1
    end
    state.playedHandTypesThisRound[result.handType] = true
    if stateMod.isBossActive(state, "the_mouth") and not state.mouthLockedHandType then
        state.mouthLockedHandType = result.handType
    end
    state.handsPlayedThisRound = (state.handsPlayedThisRound or 0) + 1
    state.handsLeft = math.max(0, (state.handsLeft or 1) - 1)
    state.stats.handsPlayed = (state.stats.handsPlayed or 0) + 1
    if result.handScore > (state.stats.bestHandScore or 0) then
        state.stats.bestHandScore = result.handScore
    end

    -- Move played cards out of hand immediately for scoring display
    for _, c in ipairs(played) do
        removeCardById(state.hand, c.id)
    end
    state.selectedCardIds = {}
    state.lastPlayedCards = played
    state.pendingScoring = result
    state.phase = "scoring"
    return true, result
end

local function triggerPurpleSeal(state)
    if #state.consumables < state.maxConsumables then
        local tid = pickRandomTarotId(state)
        state.consumables[#state.consumables + 1] = stateMod.makeConsumable(state, tid)
    end
end

local function computeEndOfRoundAndCashout(state, winningHandType)
    local endMoney = 0
    local notes = {}

    -- Gold cards held in hand
    local goldCount = 0
    for _, hc in ipairs(state.hand) do
        if not hc.debuffed and hc.enhancement == "gold" then
            goldCount = goldCount + 1
            endMoney = endMoney + 3
        end
    end
    if goldCount > 0 then
        notes[#notes + 1] = "Gold Cards +$" .. tostring(goldCount * 3)
    end

    -- Blue Seal creates Planet of final winning hand
    for _, hc in ipairs(state.hand) do
        if not hc.debuffed and hc.seal == "blue" and #state.consumables < state.maxConsumables then
            local planetId = data.HAND_TO_PLANET[winningHandType]
            if planetId then
                local cons = stateMod.makeConsumable(state, planetId)
                if cons then
                    state.consumables[#state.consumables + 1] = cons
                    notes[#notes + 1] = "Blue Seal: " .. cons.name
                end
            end
        end
    end

    -- End-of-round Joker triggers
    local survivingJokers = {}
    for _, j in ipairs(state.jokers) do
        local destroyed = false
        if j.defId == "golden_joker" then
            endMoney = endMoney + 4
            notes[#notes + 1] = "Golden Joker +$4"
        elseif j.defId == "egg" then
            j.sellValue = (j.sellValue or 2) + 3
            notes[#notes + 1] = "Egg +$3 sell value"
        elseif j.defId == "gros_michel" then
            local roll
            roll, state.rngState = rng.randomInt(state.rngState, 1, 6)
            if roll == 1 then
                destroyed = true
                state.grosMichelExtinct = true
                notes[#notes + 1] = "Gros Michel: Extinct!"
            else
                notes[#notes + 1] = "Gros Michel: Safe!"
            end
        elseif j.defId == "cavendish" then
            local roll
            roll, state.rngState = rng.randomInt(state.rngState, 1, 1000)
            if roll == 1 then
                destroyed = true
                notes[#notes + 1] = "Cavendish: Extinct!"
            end
        end
        if not destroyed then
            survivingJokers[#survivingJokers + 1] = j
        end
    end
    state.jokers = survivingJokers

    -- Clear faceDown / debuff flags for next round
    for _, c in ipairs(state.fullDeck) do
        c.debuffed = false
        c.faceDown = false
    end

    local reward = 3
    if state.currentBlindKind == "big" then
        reward = 4
    elseif state.currentBlindKind == "boss" then
        local b = data.BOSS_BLINDS[state.currentBossId]
        reward = b and b.reward or 5
    end

    local isGreen = (state.deckId == "green")
    local handsBonus = state.handsLeft * (isGreen and 2 or 1)
    local discardsBonus = isGreen and (state.discardsLeft * 1) or 0
    local interest = 0
    if not isGreen then
        local cap = (state.ownedVouchers and state.ownedVouchers.seed_money) and 10 or 5
        interest = math.min(cap, math.floor(math.max(0, state.money or 0) / 5))
    end
    local investmentBonus = 0
    if state.currentBlindKind == "boss" and (state.investmentTags or 0) > 0 then
        investmentBonus = state.investmentTags * 25
        state.investmentTags = 0
        notes[#notes + 1] = "Investment Tag +$" .. tostring(investmentBonus)
    end

    local total = reward + handsBonus + discardsBonus + interest + investmentBonus + endMoney
    state.cashout = {
        blindKind = state.currentBlindKind,
        bossId = state.currentBossId,
        reward = reward,
        handsLeft = state.handsLeft,
        handsBonus = handsBonus,
        discardsLeft = state.discardsLeft,
        discardsBonus = discardsBonus,
        interest = interest,
        investmentBonus = investmentBonus,
        endOfRoundMoney = endMoney,
        total = total,
        notes = notes,
    }
    state.blindProgress[state.currentBlindKind] = "defeated"
    state.stats.blindsBeaten = (state.stats.blindsBeaten or 0) + 1
    state.phase = "cashout"
    if #notes > 0 then
        notify(state, notes[1])
    end
end

function stateMod.finishScoring(state)
    if state.phase ~= "scoring" or not state.pendingScoring then
        return false, "No pending scoring"
    end
    local res = state.pendingScoring
    state.pendingScoring = nil

    state.roundScore = (state.roundScore or 0) + (res.handScore or 0)
    if (res.moneyEarned or 0) > 0 then
        state.money = (state.money or 0) + res.moneyEarned
        state.stats.moneyEarned = (state.stats.moneyEarned or 0) + res.moneyEarned
    end

    -- Commit joker updates (Green Joker, Runner, Ice Cream melting)
    if res.updatedJokers then
        state.jokers = res.updatedJokers
    end

    -- Remove shattered glass cards from fullDeck & played cards
    local shatteredMap = {}
    for _, id in ipairs(res.shatteredCardIds or {}) do
        shatteredMap[id] = true
        removeCardById(state.fullDeck, id)
    end

    -- Move non-shattered played cards to discard pile
    for _, card in ipairs(state.lastPlayedCards or {}) do
        if not shatteredMap[card.id] then
            state.discardPile[#state.discardPile + 1] = card
        end
    end
    state.lastPlayedCards = {}

    -- DNA cloned card added permanently to deck & drawn into hand
    if res.dnaClonedCard then
        local clone = cloneCardWithNewId(state, res.dnaClonedCard)
        state.fullDeck[#state.fullDeck + 1] = clone
        state.hand[#state.hand + 1] = clone
        bumpHolograms(state)
        notify(state, "DNA cloned card!")
    end

    -- Check blind beaten
    if state.roundScore >= state.roundTarget then
        computeEndOfRoundAndCashout(state, res.handType)
        return true, "cashout"
    end

    -- The Hook: discards 2 random cards from hand per hand played (if blind not beaten)
    if stateMod.isBossActive(state, "the_hook") and #state.hand > 0 then
        local toDiscard = math.min(2, #state.hand)
        for _ = 1, toDiscard do
            local idx
            idx, state.rngState = rng.randomInt(state.rngState, 1, #state.hand)
            local card = table.remove(state.hand, idx)
            if card then
                if not card.debuffed and card.seal == "purple" then
                    triggerPurpleSeal(state)
                end
                state.discardPile[#state.discardPile + 1] = card
            end
        end
        notify(state, "The Hook discarded " .. tostring(toDiscard))
    end

    -- Check game over
    if (state.handsLeft or 0) <= 0 then
        state.phase = "game_over"
        return true, "game_over"
    end

    -- Next hand in round
    drawCardsToHandSize(state)
    stateMod.sortHand(state)
    pickCrimsonHeartTarget(state)
    state.phase = "playing"
    return true, "playing"
end

function stateMod.discardSelected(state)
    if state.phase ~= "playing" then
        return false, "Not playing"
    end
    if (state.discardsLeft or 0) <= 0 then
        return false, "No discards left"
    end
    local sel = stateMod.getSelectedCards(state)
    if #sel < 1 or #sel > 5 then
        return false, "Select 1 to 5 cards to discard"
    end

    state.discardsLeft = state.discardsLeft - 1
    state.stats.cardsDiscarded = (state.stats.cardsDiscarded or 0) + #sel

    -- Green Joker loses 1 Mult (min 0) per discard
    for _, j in ipairs(state.jokers) do
        if j.defId == "green_joker" and j.id ~= state.crimsonDisabledJokerId then
            j.state = j.state or { mult = 0 }
            j.state.mult = math.max(0, (j.state.mult or 0) - 1)
        end
    end

    for _, card in ipairs(sel) do
        if not card.debuffed and card.seal == "purple" then
            triggerPurpleSeal(state)
        end
        removeCardById(state.hand, card.id)
        state.discardPile[#state.discardPile + 1] = card
    end

    state.selectedCardIds = {}
    drawCardsToHandSize(state)
    stateMod.sortHand(state)
    return true
end

local function applyDiscount(state, cost)
    if state.ownedVouchers and state.ownedVouchers.clearance_sale then
        return math.max(1, math.floor(cost * 0.75))
    end
    return cost
end

local function generateShopItems(state, isInitialOpen)
    local count = (state.ownedVouchers and state.ownedVouchers.overstock) and 3 or 2
    local items = {}
    local usedJokers = {}
    local usedCons = {}
    local usedEditionTag = false

    for _ = 1, count do
        local roll
        roll, state.rngState = rng.nextFloat(state.rngState)
        if roll < 0.70 then
            local jDefId = pickRandomJokerDefId(state, usedJokers)
            usedJokers[jDefId] = true
            local edition = rollEdition(state, true)
            local isTagFree = false
            if not edition and state.pendingShopEdition and not usedEditionTag then
                edition = state.pendingShopEdition
                state.pendingShopEdition = nil
                usedEditionTag = true
                isTagFree = true
            end
            local jokerInst = stateMod.makeJoker(state, jDefId, edition)
            local cost = (isTagFree or (isInitialOpen and state.couponActive)) and 0 or applyDiscount(state, jokerInst.cost)
            items[#items + 1] = {
                id = nextId(state, "si"),
                kind = "joker",
                joker = jokerInst,
                cost = cost,
                sold = false,
            }
        elseif roll < 0.85 then
            local tId = pickRandomTarotId(state, usedCons)
            usedCons[tId] = true
            local cons = stateMod.makeConsumable(state, tId)
            local cost = (isInitialOpen and state.couponActive) and 0 or applyDiscount(state, cons.cost)
            items[#items + 1] = {
                id = nextId(state, "si"),
                kind = "consumable",
                consumable = cons,
                cost = cost,
                sold = false,
            }
        else
            local pId = pickRandomPlanetId(state, false)
            local cons = stateMod.makeConsumable(state, pId)
            local cost = (isInitialOpen and state.couponActive) and 0 or applyDiscount(state, cons.cost)
            items[#items + 1] = {
                id = nextId(state, "si"),
                kind = "consumable",
                consumable = cons,
                cost = cost,
                sold = false,
            }
        end
    end

    return items
end

local function pickWeightedPackId(state)
    local total = 0
    for _, id in ipairs(data.PACK_IDS) do
        total = total + (data.PACK_TEMPLATES[id].weight or 1)
    end
    local r
    r, state.rngState = rng.nextFloat(state.rngState)
    local cursor = r * total
    for _, id in ipairs(data.PACK_IDS) do
        cursor = cursor - (data.PACK_TEMPLATES[id].weight or 1)
        if cursor <= 0 then
            return id
        end
    end
    return data.PACK_IDS[1]
end

local function ensureAnteVoucher(state)
    if state.anteVoucherId and not state.ownedVouchers[state.anteVoucherId] then
        return state.anteVoucherId
    end
    local pool = {}
    for _, vid in ipairs(data.VOUCHER_IDS) do
        if not state.ownedVouchers[vid] then
            pool[#pool + 1] = vid
        end
    end
    if #pool == 0 then return nil end
    local picked
    picked, state.rngState = rng.pickRandom(state.rngState, pool)
    state.anteVoucherId = picked
    return picked
end

function stateMod.openShop(state)
    state.phase = "shop"
    state.activePack = nil
    state.tempHandActive = false
    state.hand = {}
    state.selectedCardIds = {}

    local items = generateShopItems(state, true)
    local packs = {}
    for _ = 1, 2 do
        local pid = pickWeightedPackId(state)
        local tpl = data.PACK_TEMPLATES[pid]
        local cost = state.couponActive and 0 or applyDiscount(state, tpl.cost)
        packs[#packs + 1] = {
            id = nextId(state, "pk"),
            defId = pid,
            name = tpl.name,
            kind = tpl.kind,
            choices = tpl.choices,
            picks = tpl.picks,
            cost = cost,
            sold = false,
        }
    end
    state.couponActive = false

    local voucherId = ensureAnteVoucher(state)
    local voucher = nil
    if voucherId then
        local vDef = data.VOUCHERS[voucherId]
        voucher = {
            id = voucherId,
            name = vDef.name,
            description = vDef.description,
            cost = applyDiscount(state, vDef.cost),
            sold = false,
        }
    end

    local rerollBase = (state.ownedVouchers and state.ownedVouchers.reroll_surplus) and 3 or 5
    local rerollCost = state.freeRerollsNextShop and 0 or rerollBase
    state.freeRerollsNextShop = false

    state.shop = {
        items = items,
        packs = packs,
        voucher = voucher,
        rerollCost = rerollCost,
        rerollBase = rerollBase,
    }
    return true
end

function stateMod.collectCashout(state)
    if state.phase ~= "cashout" or not state.cashout then
        return false, "Not in cashout"
    end
    local total = state.cashout.total or 0
    state.money = (state.money or 0) + total
    state.stats.moneyEarned = (state.stats.moneyEarned or 0) + total
    local beatenKind = state.cashout.blindKind
    state.cashout = nil

    if beatenKind == "boss" and state.ante == 8 and not state.endlessMode then
        state.phase = "victory"
        return true, "victory"
    end

    advanceBlindSlot(state)
    stateMod.openShop(state)
    return true, "shop"
end

function stateMod.continueEndless(state)
    if state.phase ~= "victory" then
        return false, "Not at victory screen"
    end
    state.endlessMode = true
    advanceBlindSlot(state)
    stateMod.openShop(state)
    return true
end

function stateMod.buyShopItem(state, itemId)
    if state.phase ~= "shop" or not state.shop then
        return false, "Not in shop"
    end
    for _, item in ipairs(state.shop.items) do
        if item.id == itemId and not item.sold then
            if state.money < item.cost then
                return false, "Not enough money"
            end
            if item.kind == "joker" then
                if #state.jokers >= state.maxJokers then
                    return false, "No Joker slots"
                end
                state.money = state.money - item.cost
                state.jokers[#state.jokers + 1] = item.joker
                item.sold = true
                notify(state, "Bought " .. item.joker.name)
                return true, item.joker
            elseif item.kind == "consumable" then
                if #state.consumables >= state.maxConsumables then
                    return false, "No Consumable slots"
                end
                state.money = state.money - item.cost
                state.consumables[#state.consumables + 1] = item.consumable
                item.sold = true
                notify(state, "Bought " .. item.consumable.name)
                return true, item.consumable
            end
        end
    end
    return false, "Item not found"
end

local executeConsumableDef

function stateMod.buyAndUseShopItem(state, itemId, targetCardIds)
    if state.phase ~= "shop" or not state.shop then
        return false, "Not in shop"
    end
    if state.activePack then
        return false, "Finish pack first"
    end
    for _, item in ipairs(state.shop.items) do
        if item.id == itemId and not item.sold then
            if item.kind ~= "consumable" or not item.consumable then
                return false, "Item cannot be used immediately"
            end
            if state.money < item.cost then
                return false, "Not enough money"
            end
            local def = data.getConsumableDef(item.consumable.defId)
            if not def then
                return false, "Invalid consumable"
            end
            if (def.minTargets or 0) > 0 then
                return false, "Needs card targets"
            end
            local ok, msg = executeConsumableDef(state, def, targetCardIds)
            if not ok then
                return false, msg
            end
            state.money = state.money - item.cost
            item.sold = true
            return true, msg, def.kind
        end
    end
    return false, "Item not found"
end

function stateMod.buyVoucher(state)
    if state.phase ~= "shop" or not state.shop or not state.shop.voucher or state.shop.voucher.sold then
        return false, "No voucher available"
    end
    local v = state.shop.voucher
    if state.money < v.cost then
        return false, "Not enough money"
    end
    state.money = state.money - v.cost
    state.ownedVouchers[v.id] = true
    v.sold = true

    if v.id == "crystal_ball" then
        state.maxConsumables = (state.maxConsumables or 2) + 1
    elseif v.id == "reroll_surplus" then
        state.shop.rerollBase = 3
        state.shop.rerollCost = math.min(state.shop.rerollCost, 3)
    elseif v.id == "clearance_sale" then
        for _, item in ipairs(state.shop.items) do
            if not item.sold then item.cost = applyDiscount(state, item.cost) end
        end
        for _, pk in ipairs(state.shop.packs) do
            if not pk.sold then pk.cost = applyDiscount(state, pk.cost) end
        end
    end

    notify(state, "Redeemed " .. v.name)
    return true, v.id
end

local function buildPackOptions(state, tpl)
    local options = {}
    local used = {}

    if tpl.kind == "arcana" then
        for _ = 1, tpl.choices do
            local tid = pickRandomTarotId(state, used)
            used[tid] = true
            local cons = stateMod.makeConsumable(state, tid)
            options[#options + 1] = { id = nextId(state, "po"), kind = "consumable", consumable = cons }
        end
    elseif tpl.kind == "celestial" then
        local guaranteed = nil
        if state.ownedVouchers and state.ownedVouchers.telescope then
            local bestType, bestCount = nil, -1
            for _, hType in ipairs(constants.HAND_ORDER) do
                local hl = state.handLevels[hType]
                if hl and (hl.playedCount or 0) > bestCount then
                    bestCount = hl.playedCount or 0
                    bestType = hType
                end
            end
            if bestType and bestCount > 0 then
                guaranteed = data.HAND_TO_PLANET[bestType]
            end
        end
        for i = 1, tpl.choices do
            local pid
            if i == 1 and guaranteed then
                pid = guaranteed
                used[pid] = true
            else
                local tries = 0
                repeat
                    pid = pickRandomPlanetId(state, false)
                    tries = tries + 1
                until not used[pid] or tries > 20
                used[pid] = true
            end
            local cons = stateMod.makeConsumable(state, pid)
            options[#options + 1] = { id = nextId(state, "po"), kind = "consumable", consumable = cons }
        end
    elseif tpl.kind == "buffoon" then
        for _ = 1, tpl.choices do
            local jid = pickRandomJokerDefId(state, used)
            used[jid] = true
            local j = stateMod.makeJoker(state, jid, rollEdition(state, true))
            options[#options + 1] = { id = nextId(state, "po"), kind = "joker", joker = j }
        end
    elseif tpl.kind == "spectral" then
        for _ = 1, tpl.choices do
            local sid = pickRandomSpectralId(state, used)
            used[sid] = true
            local cons = stateMod.makeConsumable(state, sid)
            options[#options + 1] = { id = nextId(state, "po"), kind = "consumable", consumable = cons }
        end
    elseif tpl.kind == "standard" then
        local enhPool = { "bonus", "mult", "wild", "glass", "steel", "stone", "gold", "lucky" }
        local sealPool = { "gold", "red", "blue", "purple" }
        for _ = 1, tpl.choices do
            local suit, rank
            suit, state.rngState = rng.pickRandom(state.rngState, constants.SUITS)
            rank, state.rngState = rng.pickRandom(state.rngState, constants.RANKS)
            local opts = {}
            local r1
            r1, state.rngState = rng.nextFloat(state.rngState)
            if r1 < 0.45 then
                opts.enhancement, state.rngState = rng.pickRandom(state.rngState, enhPool)
            end
            opts.edition = rollEdition(state, true)
            local r2
            r2, state.rngState = rng.nextFloat(state.rngState)
            if r2 < 0.25 then
                opts.seal, state.rngState = rng.pickRandom(state.rngState, sealPool)
            end
            local card = stateMod.makeCard(state, suit, rank, opts)
            options[#options + 1] = { id = nextId(state, "po"), kind = "card", card = card }
        end
    end

    return options
end

function stateMod.buyPack(state, packId)
    if state.phase ~= "shop" or not state.shop then
        return false, "Not in shop"
    end
    if state.activePack then
        return false, "Already opening a pack"
    end
    for _, pk in ipairs(state.shop.packs) do
        if pk.id == packId and not pk.sold then
            if state.money < pk.cost then
                return false, "Not enough money"
            end
            local tpl = data.PACK_TEMPLATES[pk.defId]
            state.money = state.money - pk.cost
            pk.sold = true

            local options = buildPackOptions(state, tpl)
            state.activePack = {
                id = pk.id,
                defId = pk.defId,
                kind = tpl.kind,
                name = tpl.name,
                picksLeft = tpl.picks,
                options = options,
            }

            -- Draw a temporary hand for Arcana/Spectral packs so targeted cards work in the shop
            if (tpl.kind == "arcana" or tpl.kind == "spectral") and #state.hand == 0 then
                state.tempHandActive = true
                state.selectedCardIds = {}
                state.drawPile, state.rngState = rng.shuffle(state.rngState, state.fullDeck)
                drawCardsToHandSize(state, stateMod.getEffectiveHandSize(state))
                stateMod.sortHand(state)
            end
            notify(state, "Opened " .. tpl.name)
            return true, state.activePack
        end
    end
    return false, "Pack not found"
end

function stateMod.rerollShop(state)
    if state.phase ~= "shop" or not state.shop then
        return false, "Not in shop"
    end
    if state.activePack then
        return false, "Finish pack first"
    end
    local cost = state.shop.rerollCost or 5
    if state.money < cost then
        return false, "Not enough money"
    end
    state.money = state.money - cost
    state.shop.items = generateShopItems(state, false)
    if cost == 0 then
        state.shop.rerollCost = state.shop.rerollBase or 5
    else
        state.shop.rerollCost = cost + 1
    end
    notify(state, "Rerolled shop")
    return true
end

function stateMod.sellJoker(state, jokerId)
    for i, j in ipairs(state.jokers) do
        if j.id == jokerId then
            local val = j.sellValue or 1
            table.remove(state.jokers, i)
            state.money = (state.money or 0) + val
            state.stats.moneyEarned = (state.stats.moneyEarned or 0) + val
            if state.crimsonDisabledJokerId == jokerId then
                state.crimsonDisabledJokerId = nil
            end
            if state.phase == "playing" then
                applyBossDebuffsToDeck(state, true)
            end
            notify(state, "Sold " .. j.name .. " (+$" .. tostring(val) .. ")")
            return true, val
        end
    end
    return false, "Joker not found"
end

function stateMod.sellConsumable(state, consId)
    for i, c in ipairs(state.consumables) do
        if c.id == consId then
            local val = c.sellValue or 1
            table.remove(state.consumables, i)
            state.money = (state.money or 0) + val
            state.stats.moneyEarned = (state.stats.moneyEarned or 0) + val
            notify(state, "Sold " .. c.name .. " (+$" .. tostring(val) .. ")")
            return true, val
        end
    end
    return false, "Consumable not found"
end

local function findTargetCardsInOrder(state, targetCardIds)
    local ids = (targetCardIds and #targetCardIds > 0) and targetCardIds or state.selectedCardIds or {}
    local idMap = {}
    for _, id in ipairs(ids) do idMap[id] = true end
    local cards = {}
    -- Preserve hand left-to-right order (crucial for Death!)
    for _, c in ipairs(state.hand) do
        if idMap[c.id] then
            cards[#cards + 1] = c
        end
    end
    return cards
end

local function pickRandomEdition(state)
    local r
    r, state.rngState = rng.nextFloat(state.rngState)
    if r < 0.50 then return "foil"
    elseif r < 0.85 then return "holographic"
    else return "polychrome" end
end

executeConsumableDef = function(state, def, targetCardIds)
    if not def then return false, "Unknown consumable" end

    -- PLANET
    if def.kind == "planet" then
        local hl = state.handLevels[def.handType]
        if not hl then return false, "Unknown hand type" end
        hl.level = hl.level + 1
        bumpConstellations(state)
        state.lastUsedTarotOrPlanet = def.id
        local msg = hl.name .. " leveled up to Lv." .. tostring(hl.level) .. "!"
        notify(state, msg)
        return true, msg
    end

    -- Check target requirements for Tarot & Spectral
    local minT = def.minTargets or 0
    local maxT = def.maxTargets or 0
    local targets = {}
    if maxT > 0 then
        targets = findTargetCardsInOrder(state, targetCardIds)
        if #targets < minT then
            return false, "Select at least " .. tostring(minT) .. " card(s)"
        end
        if #targets > maxT then
            return false, "Select at most " .. tostring(maxT) .. " card(s)"
        end
    end

    local id = def.id
    local msg = def.name .. " used!"

    -- TAROTS
    if id == "the_fool" then
        local lastId = state.lastUsedTarotOrPlanet
        if not lastId or lastId == "the_fool" then
            return false, "No previous Tarot or Planet to copy"
        end
        if #state.consumables >= state.maxConsumables then
            return false, "No Consumable slots"
        end
        local copy = stateMod.makeConsumable(state, lastId)
        if copy then
            state.consumables[#state.consumables + 1] = copy
            msg = "Created " .. copy.name
        end
    elseif id == "the_magician" then
        for _, c in ipairs(targets) do c.enhancement = "lucky" end
        msg = "Enhanced to Lucky"
    elseif id == "high_priestess" then
        if #state.consumables >= state.maxConsumables then
            return false, "No Consumable slots"
        end
        local created = 0
        while created < 2 and #state.consumables < state.maxConsumables do
            local pid = pickRandomPlanetId(state, false)
            state.consumables[#state.consumables + 1] = stateMod.makeConsumable(state, pid)
            created = created + 1
        end
        msg = "Created " .. tostring(created) .. " Planet(s)"
    elseif id == "the_empress" then
        for _, c in ipairs(targets) do c.enhancement = "mult" end
        msg = "Enhanced to Mult"
    elseif id == "the_emperor" then
        if #state.consumables >= state.maxConsumables then
            return false, "No Consumable slots"
        end
        local created = 0
        while created < 2 and #state.consumables < state.maxConsumables do
            local tid = pickRandomTarotId(state)
            state.consumables[#state.consumables + 1] = stateMod.makeConsumable(state, tid)
            created = created + 1
        end
        msg = "Created " .. tostring(created) .. " Tarot(s)"
    elseif id == "the_hierophant" then
        for _, c in ipairs(targets) do c.enhancement = "bonus" end
        msg = "Enhanced to Bonus"
    elseif id == "the_lovers" then
        targets[1].enhancement = "wild"
        msg = "Enhanced to Wild"
    elseif id == "the_chariot" then
        targets[1].enhancement = "steel"
        msg = "Enhanced to Steel"
    elseif id == "justice" then
        targets[1].enhancement = "glass"
        msg = "Enhanced to Glass"
    elseif id == "the_hermit" then
        local gain = math.min(20, math.max(0, state.money or 0))
        state.money = (state.money or 0) + gain
        state.stats.moneyEarned = (state.stats.moneyEarned or 0) + gain
        msg = "Hermit +$" .. tostring(gain)
    elseif id == "wheel_of_fortune" then
        local candidates = {}
        for _, j in ipairs(state.jokers) do
            if not j.edition then candidates[#candidates + 1] = j end
        end
        if #candidates == 0 then
            msg = "Nope!"
        else
            local roll
            roll, state.rngState = rng.randomInt(state.rngState, 1, 4)
            if roll == 1 then
                local chosen
                chosen, state.rngState = rng.pickRandom(state.rngState, candidates)
                local ed = pickRandomEdition(state)
                chosen.edition = ed
                chosen.sellValue = (chosen.sellValue or 1) + editionSellBonus(ed)
                msg = chosen.name .. " became " .. constants.EDITIONS[ed].name .. "!"
            else
                msg = "Nope!"
            end
        end
    elseif id == "strength" then
        for _, c in ipairs(targets) do
            if c.rank == 14 then c.rank = 2 else c.rank = c.rank + 1 end
        end
        msg = "Rank increased!"
    elseif id == "hanged_man" then
        for _, c in ipairs(targets) do
            removeCardById(state.hand, c.id)
            removeCardById(state.fullDeck, c.id)
        end
        state.selectedCardIds = {}
        msg = "Destroyed " .. tostring(#targets) .. " card(s)"
    elseif id == "death" then
        local leftCard = targets[1]
        local rightCard = targets[2]
        leftCard.suit = rightCard.suit
        leftCard.rank = rightCard.rank
        leftCard.enhancement = rightCard.enhancement
        leftCard.edition = rightCard.edition
        leftCard.seal = rightCard.seal
        leftCard.bonusChips = rightCard.bonusChips or 0
        msg = "Converted left card into right card"
    elseif id == "temperance" then
        local totalSell = 0
        for _, j in ipairs(state.jokers) do
            totalSell = totalSell + (j.sellValue or 0)
        end
        local gain = math.min(50, totalSell)
        state.money = (state.money or 0) + gain
        state.stats.moneyEarned = (state.stats.moneyEarned or 0) + gain
        msg = "Temperance +$" .. tostring(gain)
    elseif id == "the_devil" then
        targets[1].enhancement = "gold"
        msg = "Enhanced to Gold"
    elseif id == "the_tower" then
        targets[1].enhancement = "stone"
        msg = "Enhanced to Stone"
    elseif id == "the_star" then
        for _, c in ipairs(targets) do c.suit = "diamonds" end
        msg = "Converted to Diamonds"
    elseif id == "the_moon" then
        for _, c in ipairs(targets) do c.suit = "clubs" end
        msg = "Converted to Clubs"
    elseif id == "the_sun" then
        for _, c in ipairs(targets) do c.suit = "hearts" end
        msg = "Converted to Hearts"
    elseif id == "the_world" then
        for _, c in ipairs(targets) do c.suit = "spades" end
        msg = "Converted to Spades"

    -- SPECTRALS
    elseif id == "aura" then
        local ed = pickRandomEdition(state)
        targets[1].edition = ed
        msg = "Added " .. constants.EDITIONS[ed].name
    elseif id == "deja_vu" then
        targets[1].seal = "red"
        msg = "Added Red Seal"
    elseif id == "talisman" then
        targets[1].seal = "gold"
        msg = "Added Gold Seal"
    elseif id == "cryptid" then
        local orig = targets[1]
        for _ = 1, 2 do
            local copy = cloneCardWithNewId(state, orig)
            state.fullDeck[#state.fullDeck + 1] = copy
            state.hand[#state.hand + 1] = copy
            bumpHolograms(state)
        end
        msg = "Created 2 copies!"
    elseif id == "immolate" then
        local n = math.min(5, #state.hand)
        for _ = 1, n do
            local idx
            idx, state.rngState = rng.randomInt(state.rngState, 1, #state.hand)
            local removed = table.remove(state.hand, idx)
            if removed then removeCardById(state.fullDeck, removed.id) end
        end
        state.selectedCardIds = {}
        state.money = (state.money or 0) + 20
        state.stats.moneyEarned = (state.stats.moneyEarned or 0) + 20
        msg = "Immolate: Destroyed " .. tostring(n) .. ", +$20"
    elseif id == "hex" then
        if #state.jokers == 0 then
            return false, "No Jokers to Hex"
        end
        local chosen
        chosen, state.rngState = rng.pickRandom(state.rngState, state.jokers)
        if not chosen.edition then
            chosen.edition = "polychrome"
            chosen.sellValue = (chosen.sellValue or 1) + editionSellBonus("polychrome")
        end
        state.jokers = { chosen }
        if state.crimsonDisabledJokerId and state.crimsonDisabledJokerId ~= chosen.id then
            state.crimsonDisabledJokerId = nil
        end
        msg = "Hexed " .. chosen.name .. "!"
    elseif id == "black_hole" then
        for _, hl in pairs(state.handLevels) do
            hl.level = hl.level + 1
        end
        msg = "All hands leveled up!"
    else
        return false, "Unhandled consumable: " .. tostring(id)
    end

    -- Recompute boss debuffs if cards or jokers changed mid-round
    if state.phase == "playing" then
        applyBossDebuffsToDeck(state, true)
    end

    -- Track last Tarot or Planet for The Fool
    if def.kind == "tarot" or def.kind == "planet" then
        if id ~= "the_fool" then
            state.lastUsedTarotOrPlanet = id
        end
    end

    notify(state, msg)
    return true, msg
end

function stateMod.useConsumable(state, consId, targetCardIds)
    local idx = nil
    local cons = nil
    for i, c in ipairs(state.consumables) do
        if c.id == consId then
            idx = i
            cons = c
            break
        end
    end
    if not cons then
        return false, "Consumable not found"
    end
    local def = data.getConsumableDef(cons.defId)
    if not def then
        return false, "Invalid consumable"
    end
    -- Remove BEFORE executing so Fool / Emperor / High Priestess can use the freed slot!
    table.remove(state.consumables, idx)
    local ok, msg = executeConsumableDef(state, def, targetCardIds)
    if not ok then
        -- Restore consumable on failure
        table.insert(state.consumables, idx, cons)
        return false, msg
    end
    if state.phase == "playing" or state.tempHandActive then
        state.selectedCardIds = {}
    end
    return true, msg
end

local function closeActivePack(state)
    state.activePack = nil
    if state.tempHandActive then
        state.tempHandActive = false
        state.hand = {}
        state.drawPile = {}
        state.selectedCardIds = {}
    end
end

function stateMod.pickPackOption(state, optionId, targetCardIds)
    if not state.activePack then
        return false, "No active pack"
    end
    local pack = state.activePack
    local optIdx = nil
    local opt = nil
    for i, o in ipairs(pack.options) do
        if o.id == optionId then
            optIdx = i
            opt = o
            break
        end
    end
    if not opt then
        return false, "Option not found"
    end

    if opt.kind == "joker" then
        if #state.jokers >= state.maxJokers then
            return false, "No Joker slots"
        end
        state.jokers[#state.jokers + 1] = opt.joker
        notify(state, "Added " .. opt.joker.name)
    elseif opt.kind == "card" then
        state.fullDeck[#state.fullDeck + 1] = opt.card
        bumpHolograms(state)
        notify(state, "Added card to deck")
    elseif opt.kind == "consumable" then
        local def = data.getConsumableDef(opt.consumable.defId)
        local ok, msg = executeConsumableDef(state, def, targetCardIds)
        if not ok then
            return false, msg
        end
        state.selectedCardIds = {}
    end

    table.remove(pack.options, optIdx)
    pack.picksLeft = pack.picksLeft - 1
    if pack.picksLeft <= 0 or #pack.options == 0 then
        closeActivePack(state)
    end
    return true
end

function stateMod.skipPack(state)
    if not state.activePack then
        return false, "No active pack"
    end
    closeActivePack(state)
    notify(state, "Skipped pack")
    return true
end

function stateMod.leaveShop(state)
    if state.phase ~= "shop" then
        return false, "Not in shop"
    end
    if state.activePack then
        closeActivePack(state)
    end
    state.shop = nil
    state.phase = "blind_select"
    return true
end

return stateMod
