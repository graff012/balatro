-- Full faithful Balatro hand scoring pipeline
local rng = require("src.engine.rng")
local poker = require("src.engine.poker")
local data = require("src.engine.data")
local jokersMod = require("src.engine.jokers")

local scoring = {}

local function shallowCopy(t)
    local out = {}
    for k, v in pairs(t) do
        out[k] = v
    end
    return out
end

local function cloneJoker(j)
    local c = shallowCopy(j)
    if j.state then
        c.state = shallowCopy(j.state)
    end
    return c
end

local function resolveJoker(jokerList, index, disabledId)
    local visited = {}
    local idx = index
    while idx and jokerList[idx] do
        local j = jokerList[idx]
        if j.id == disabledId then
            return nil, nil
        end
        if visited[j.id] then
            return nil, nil
        end
        visited[j.id] = true
        if j.defId == "blueprint" then
            idx = idx + 1
        elseif j.defId == "brainstorm" then
            idx = 1
        else
            return j.defId, j
        end
    end
    return nil, nil
end

function scoring.getActivePokerOptions(state)
    local opts = {
        fourFingers = false,
        shortcut = false,
        smeared = false,
        splash = false,
        pareidolia = false,
    }
    if not state or not state.jokers then
        return opts
    end
    local disabledId = state.crimsonDisabledJokerId
    for _, j in ipairs(state.jokers) do
        if j.id ~= disabledId then
            local def = jokersMod.JOKER_DEFS[j.defId]
            if def then
                if def.fourFingers then opts.fourFingers = true end
                if def.shortcut then opts.shortcut = true end
                if def.smeared then opts.smeared = true end
                if def.splash then opts.splash = true end
                if def.pareidolia then opts.pareidolia = true end
            end
        end
    end
    return opts
end

local FIBONACCI_RANKS = { [2] = true, [3] = true, [5] = true, [8] = true, [14] = true }

function scoring.evaluateHandScoring(state, playedCards, heldCards)
    local rngState = state.rngState or 1
    local disabledId = state.crimsonDisabledJokerId
    local activeOpts = scoring.getActivePokerOptions(state)

    -- Clone jokers and played cards so caller decides when to commit
    local updatedJokers = {}
    for i, j in ipairs(state.jokers or {}) do
        updatedJokers[i] = cloneJoker(j)
    end
    local updatedPlayedCards = {}
    for i, c in ipairs(playedCards or {}) do
        updatedPlayedCards[i] = shallowCopy(c)
    end
    heldCards = heldCards or {}

    local eval = poker.evaluateHand(updatedPlayedCards, activeOpts)
    local handType = eval.type
    local handLevel = state.handLevels and state.handLevels[handType]
    local baseChips, baseMult = data.getHandChipsAndMult(handLevel)

    local bossId = (state.currentBlindKind == "boss") and state.currentBossId or nil
    if bossId == "the_flint" then
        baseChips = math.max(1, math.floor(baseChips / 2))
        baseMult = math.max(1, math.floor(baseMult / 2))
    end

    local chips = baseChips
    local mult = baseMult
    local moneyEarned = 0
    local shatteredCardIds = {}
    local dnaClonedCard = nil
    local events = {}
    local eventId = 0

    local function pushEvent(sourceType, sourceId, label, kind, value)
        eventId = eventId + 1
        events[#events + 1] = {
            id = eventId,
            sourceType = sourceType,
            sourceId = sourceId,
            label = label,
            kind = kind,
            value = value,
            chipsAfter = chips,
            multAfter = mult,
        }
    end

    local function addChips(sourceType, sourceId, label, v)
        chips = chips + v
        pushEvent(sourceType, sourceId, label, "chips", v)
    end

    local function addMult(sourceType, sourceId, label, v)
        mult = mult + v
        pushEvent(sourceType, sourceId, label, "mult", v)
    end

    local function mulMult(sourceType, sourceId, label, v)
        mult = mult * v
        pushEvent(sourceType, sourceId, label, "xmult", v)
    end

    local function addMoney(sourceType, sourceId, label, v)
        moneyEarned = moneyEarned + v
        pushEvent(sourceType, sourceId, label, "money", v)
    end

    -- 1. Base hand event
    pushEvent("base", handType, eval.displayName, "info", "Lv." .. tostring(handLevel and handLevel.level or 1))
    if bossId == "the_flint" then
        pushEvent("boss", "the_flint", "The Flint", "debuff", "Base halved")
    end

    -- 2. Stateful pre-triggers (Green Joker, Runner, DNA)
    local isFirstHand = (state.handsPlayedThisRound or 0) == 0
    for i, j in ipairs(updatedJokers) do
        if j.id ~= disabledId then
            if j.defId == "green_joker" then
                j.state = j.state or { mult = 0 }
                j.state.mult = (j.state.mult or 0) + 1
                pushEvent("joker", j.id, "+1 Mult", "info", "Upgrade")
            elseif j.defId == "runner" and jokersMod.handContains(handType, "straight") then
                j.state = j.state or { chips = 0 }
                j.state.chips = (j.state.chips or 0) + 15
                pushEvent("joker", j.id, "+15 Chips", "info", "Upgrade")
            end

            -- DNA (supports Blueprint/Brainstorm copying on 1st hand with 1 card)
            local effDefId = resolveJoker(updatedJokers, i, disabledId)
            if effDefId == "dna" and isFirstHand and #updatedPlayedCards == 1 and not dnaClonedCard then
                local orig = updatedPlayedCards[1]
                local clone = shallowCopy(orig)
                clone.id = nil -- state.finishScoring assigns a fresh unique card id
                dnaClonedCard = clone
                pushEvent("joker", j.id, "Cloned card", "info", "DNA")
            end
        end
    end

    -- Pre-compute retrigger counts for scoring cards
    local firstScoringCardId = eval.scoringCardIds[1]
    local firstScoringFaceId = nil
    for _, cid in ipairs(eval.scoringCardIds) do
        for _, c in ipairs(updatedPlayedCards) do
            if c.id == cid and not c.debuffed and poker.isFaceCard(c, activeOpts.pareidolia) then
                firstScoringFaceId = c.id
                break
            end
        end
        if firstScoringFaceId then break end
    end

    local hangingChadCount = 0
    local sockCount = 0
    local mimeCount = 0
    for i = 1, #updatedJokers do
        local effDefId = resolveJoker(updatedJokers, i, disabledId)
        if effDefId == "hanging_chad" then
            hangingChadCount = hangingChadCount + 1
        elseif effDefId == "sock_and_buskin" then
            sockCount = sockCount + 1
        elseif effDefId == "mime" then
            mimeCount = mimeCount + 1
        end
    end

    -- Helper to trigger a single card's per-card jokers
    local function triggerPerCardJokers(card)
        for i, j in ipairs(updatedJokers) do
            local effDefId = resolveJoker(updatedJokers, i, disabledId)
            if effDefId then
                local suitTarget = jokersMod.suitForJoker(effDefId)
                if suitTarget and poker.cardMatchesSuit(card, suitTarget, activeOpts.smeared) then
                    local def = jokersMod.JOKER_DEFS[effDefId]
                    addMult("joker", j.id, def.name, 3)
                elseif effDefId == "fibonacci" and card.enhancement ~= "stone" and FIBONACCI_RANKS[card.rank] then
                    addMult("joker", j.id, "Fibonacci", 8)
                elseif effDefId == "scary_face" and poker.isFaceCard(card, activeOpts.pareidolia) then
                    addChips("joker", j.id, "Scary Face", 30)
                elseif effDefId == "smiley_face" and poker.isFaceCard(card, activeOpts.pareidolia) then
                    addMult("joker", j.id, "Smiley Face", 5)
                elseif effDefId == "even_steven" and card.enhancement ~= "stone" and card.rank <= 10 and card.rank % 2 == 0 then
                    addMult("joker", j.id, "Even Steven", 4)
                elseif effDefId == "odd_todd" and card.enhancement ~= "stone" and (card.rank == 14 or (card.rank <= 9 and card.rank % 2 == 1)) then
                    addChips("joker", j.id, "Odd Todd", 31)
                elseif effDefId == "scholar" and card.enhancement ~= "stone" and card.rank == 14 then
                    addChips("joker", j.id, "Scholar", 20)
                    addMult("joker", j.id, "Scholar", 4)
                elseif effDefId == "photograph" and card.id == firstScoringFaceId then
                    mulMult("joker", j.id, "Photograph", 2)
                elseif effDefId == "triboulet" and card.enhancement ~= "stone" and (card.rank == 12 or card.rank == 13) then
                    mulMult("joker", j.id, "Triboulet", 2)
                end
            end
        end
    end

    -- 3. Scoring played cards left-to-right with retriggers
    for _, card in ipairs(updatedPlayedCards) do
        if eval.scoringMap[card.id] then
            if card.debuffed then
                pushEvent("card", card.id, "Debuffed", "debuff", 0)
            else
                local triggers = 1
                if card.seal == "red" then
                    triggers = triggers + 1
                end
                if card.id == firstScoringCardId and hangingChadCount > 0 then
                    triggers = triggers + 2 * hangingChadCount
                end
                if poker.isFaceCard(card, activeOpts.pareidolia) and sockCount > 0 then
                    triggers = triggers + sockCount
                end

                for t = 1, triggers do
                    if t > 1 then
                        pushEvent("card", card.id, "Again!", "retrigger", t - 1)
                    end
                    local cChips = poker.getCardBaseChips(card) + (card.bonusChips or 0)
                    if cChips > 0 then
                        addChips("card", card.id, "Card", cChips)
                    end

                    -- Enhancement
                    if card.enhancement == "bonus" then
                        addChips("card", card.id, "Bonus", 30)
                    elseif card.enhancement == "mult" then
                        addMult("card", card.id, "Mult", 4)
                    elseif card.enhancement == "glass" then
                        mulMult("card", card.id, "Glass", 2)
                    elseif card.enhancement == "lucky" then
                        local r1
                        r1, rngState = rng.randomInt(rngState, 1, 5)
                        if r1 == 1 then
                            addMult("card", card.id, "Lucky!", 20)
                        end
                        local r2
                        r2, rngState = rng.randomInt(rngState, 1, 15)
                        if r2 == 1 then
                            addMoney("card", card.id, "Lucky!", 20)
                        end
                    end

                    -- Card Edition
                    if card.edition == "foil" then
                        addChips("card", card.id, "Foil", 50)
                    elseif card.edition == "holographic" then
                        addMult("card", card.id, "Holo", 10)
                    elseif card.edition == "polychrome" then
                        mulMult("card", card.id, "Poly", 1.5)
                    end

                    -- Gold Seal
                    if card.seal == "gold" then
                        addMoney("card", card.id, "Gold Seal", 3)
                    end

                    -- Per-card Jokers
                    triggerPerCardJokers(card)
                end

                -- Glass shatter check (once per scored Glass card after all retriggers)
                if card.enhancement == "glass" then
                    local roll
                    roll, rngState = rng.randomInt(rngState, 1, 4)
                    if roll == 1 then
                        shatteredCardIds[#shatteredCardIds + 1] = card.id
                        pushEvent("card", card.id, "Shattered!", "shatter", 1)
                    end
                end
            end
        end
    end

    -- 4. Held-in-hand card triggers (Steel, Baron, Raised Fist) with Red Seal & Mime retriggers
    -- Find lowest rank non-stone card in hand for Raised Fist (rightmost wins ties)
    local lowestHeldCard = nil
    for _, hc in ipairs(heldCards) do
        if hc.enhancement ~= "stone" then
            if not lowestHeldCard or hc.rank <= lowestHeldCard.rank then
                lowestHeldCard = hc
            end
        end
    end

    local baronCount = 0
    local raisedFistCount = 0
    for i = 1, #updatedJokers do
        local effDefId = resolveJoker(updatedJokers, i, disabledId)
        if effDefId == "baron" then
            baronCount = baronCount + 1
        elseif effDefId == "raised_fist" then
            raisedFistCount = raisedFistCount + 1
        end
    end

    for _, hc in ipairs(heldCards) do
        local hasHeldEffect = (not hc.debuffed) and (
            hc.enhancement == "steel"
            or (baronCount > 0 and hc.enhancement ~= "stone" and hc.rank == 13)
            or (raisedFistCount > 0 and lowestHeldCard and hc.id == lowestHeldCard.id)
        )
        if hasHeldEffect then
            local triggers = 1
            if hc.seal == "red" then triggers = triggers + 1 end
            if mimeCount > 0 then triggers = triggers + mimeCount end

            for t = 1, triggers do
                if t > 1 then
                    pushEvent("held_card", hc.id, "Again!", "retrigger", t - 1)
                end
                if hc.enhancement == "steel" then
                    mulMult("held_card", hc.id, "Steel", 1.5)
                end
                if hc.enhancement ~= "stone" and hc.rank == 13 then
                    for i, j in ipairs(updatedJokers) do
                        if resolveJoker(updatedJokers, i, disabledId) == "baron" then
                            mulMult("joker", j.id, "Baron", 1.5)
                        end
                    end
                end
                if lowestHeldCard and hc.id == lowestHeldCard.id then
                    local rfVal = poker.getCardBaseChips(hc) * 2
                    for i, j in ipairs(updatedJokers) do
                        if resolveJoker(updatedJokers, i, disabledId) == "raised_fist" then
                            addMult("joker", j.id, "Raised Fist", rfVal)
                        end
                    end
                end
            end
        end
    end

    -- Precompute deck-wide stats for independent jokers
    local steelCardCount = 0
    for _, c in ipairs(state.fullDeck or {}) do
        if c.enhancement == "steel" then
            steelCardCount = steelCardCount + 1
        end
    end

    local allHeldBlack = true
    for _, hc in ipairs(heldCards) do
        if hc.enhancement == "stone" or hc.debuffed then
            allHeldBlack = false
            break
        end
        local isSpade = poker.cardMatchesSuit(hc, "spades", activeOpts.smeared)
        local isClub = poker.cardMatchesSuit(hc, "clubs", activeOpts.smeared)
        if not (isSpade or isClub) then
            allHeldBlack = false
            break
        end
    end

    local isFinalHand = (state.handsLeft or 1) == 1
    local alreadyPlayedType = (state.playedHandTypesThisRound and state.playedHandTypesThisRound[handType]) == true
    local moneyNow = state.money or 0
    local discardsLeft = state.discardsLeft or 0
    local drawRemaining = (state.drawPile and #state.drawPile) or 0

    -- 5. Independent Jokers left-to-right (with editions & Blueprint/Brainstorm)
    for i, j in ipairs(updatedJokers) do
        if j.id == disabledId then
            pushEvent("joker", j.id, "Disabled", "debuff", 0)
        else
            -- Foil / Holographic edition triggers before joker ability
            if j.edition == "foil" then
                addChips("joker", j.id, "Foil", 50)
            elseif j.edition == "holographic" then
                addMult("joker", j.id, "Holo", 10)
            end

            local effDefId, effJoker = resolveJoker(updatedJokers, i, disabledId)
            if effDefId and effJoker then
                if effDefId == "joker" then
                    addMult("joker", j.id, "Joker", 4)
                elseif effDefId == "jolly_joker" and jokersMod.handContains(handType, "pair") then
                    addMult("joker", j.id, "Jolly Joker", 8)
                elseif effDefId == "zany_joker" and jokersMod.handContains(handType, "three_of_a_kind") then
                    addMult("joker", j.id, "Zany Joker", 12)
                elseif effDefId == "crazy_joker" and jokersMod.handContains(handType, "straight") then
                    addMult("joker", j.id, "Crazy Joker", 12)
                elseif effDefId == "droll_joker" and jokersMod.handContains(handType, "flush") then
                    addMult("joker", j.id, "Droll Joker", 10)
                elseif effDefId == "sly_joker" and jokersMod.handContains(handType, "pair") then
                    addChips("joker", j.id, "Sly Joker", 50)
                elseif effDefId == "wily_joker" and jokersMod.handContains(handType, "three_of_a_kind") then
                    addChips("joker", j.id, "Wily Joker", 100)
                elseif effDefId == "devious_joker" and jokersMod.handContains(handType, "straight") then
                    addChips("joker", j.id, "Devious Joker", 100)
                elseif effDefId == "crafty_joker" and jokersMod.handContains(handType, "flush") then
                    addChips("joker", j.id, "Crafty Joker", 80)
                elseif effDefId == "half_joker" and #updatedPlayedCards <= 3 then
                    addMult("joker", j.id, "Half Joker", 20)
                elseif effDefId == "banner" and discardsLeft > 0 then
                    addChips("joker", j.id, "Banner", discardsLeft * 30)
                elseif effDefId == "mystic_summit" and discardsLeft == 0 then
                    addMult("joker", j.id, "Mystic Summit", 15)
                elseif effDefId == "misprint" then
                    local roll
                    roll, rngState = rng.randomInt(rngState, 0, 23)
                    addMult("joker", j.id, "Misprint", roll)
                elseif effDefId == "abstract_joker" then
                    addMult("joker", j.id, "Abstract", #updatedJokers * 3)
                elseif effDefId == "gros_michel" then
                    addMult("joker", j.id, "Gros Michel", 15)
                elseif effDefId == "cavendish" then
                    mulMult("joker", j.id, "Cavendish", 3)
                elseif effDefId == "green_joker" then
                    local gm = (effJoker.state and effJoker.state.mult) or 0
                    if gm > 0 then
                        addMult("joker", j.id, "Green Joker", gm)
                    end
                elseif effDefId == "runner" then
                    local rc = (effJoker.state and effJoker.state.chips) or 0
                    if rc > 0 then
                        addChips("joker", j.id, "Runner", rc)
                    end
                elseif effDefId == "ice_cream" then
                    local ic = (effJoker.state and effJoker.state.chips) or 0
                    if ic > 0 then
                        addChips("joker", j.id, "Ice Cream", ic)
                    end
                elseif effDefId == "blue_joker" and drawRemaining > 0 then
                    addChips("joker", j.id, "Blue Joker", drawRemaining * 2)
                elseif effDefId == "swashbuckler" then
                    local totalSell = 0
                    for _, other in ipairs(updatedJokers) do
                        if other.id ~= effJoker.id then
                            totalSell = totalSell + (other.sellValue or 0)
                        end
                    end
                    if totalSell > 0 then
                        addMult("joker", j.id, "Swashbuckler", totalSell)
                    end
                elseif effDefId == "bull" and moneyNow > 0 then
                    addChips("joker", j.id, "Bull", moneyNow * 2)
                elseif effDefId == "bootstraps" and moneyNow >= 5 then
                    addMult("joker", j.id, "Bootstraps", math.floor(moneyNow / 5) * 2)
                elseif effDefId == "constellation" then
                    local xm = (effJoker.state and effJoker.state.xmult) or 1
                    if xm > 1 then
                        mulMult("joker", j.id, "Constellation", xm)
                    end
                elseif effDefId == "card_sharp" and alreadyPlayedType then
                    mulMult("joker", j.id, "Card Sharp", 3)
                elseif effDefId == "acrobat" and isFinalHand then
                    mulMult("joker", j.id, "Acrobat", 3)
                elseif effDefId == "blackboard" and allHeldBlack then
                    mulMult("joker", j.id, "Blackboard", 3)
                elseif effDefId == "steel_joker" and steelCardCount > 0 then
                    mulMult("joker", j.id, "Steel Joker", 1 + steelCardCount * 0.2)
                elseif effDefId == "hologram" then
                    local xm = (effJoker.state and effJoker.state.xmult) or 1
                    if xm > 1 then
                        mulMult("joker", j.id, "Hologram", xm)
                    end
                elseif effDefId == "the_duo" and jokersMod.handContains(handType, "pair") then
                    mulMult("joker", j.id, "The Duo", 2)
                elseif effDefId == "the_trio" and jokersMod.handContains(handType, "three_of_a_kind") then
                    mulMult("joker", j.id, "The Trio", 3)
                elseif effDefId == "the_family" and jokersMod.handContains(handType, "four_of_a_kind") then
                    mulMult("joker", j.id, "The Family", 4)
                elseif effDefId == "the_tribe" and jokersMod.handContains(handType, "flush") then
                    mulMult("joker", j.id, "The Tribe", 2)
                elseif effDefId == "baseball_card" then
                    for _, other in ipairs(updatedJokers) do
                        local oDef = jokersMod.JOKER_DEFS[other.defId]
                        if oDef and oDef.rarity == "uncommon" and other.id ~= disabledId then
                            mulMult("joker", j.id, "Baseball Card", 1.5)
                        end
                    end
                end
            end

            -- Polychrome edition triggers after joker ability
            if j.edition == "polychrome" then
                mulMult("joker", j.id, "Poly", 1.5)
            end
        end
    end

    -- 6. Ice Cream melts (-5 Chips, disappears at <= 0)
    local keptJokers = {}
    for _, j in ipairs(updatedJokers) do
        if j.defId == "ice_cream" and j.id ~= disabledId then
            j.state = j.state or { chips = 100 }
            j.state.chips = (j.state.chips or 0) - 5
            if j.state.chips <= 0 then
                pushEvent("joker", j.id, "Eaten!", "info", "Melted")
            else
                pushEvent("joker", j.id, "-5 Chips", "info", "Melting")
                keptJokers[#keptJokers + 1] = j
            end
        else
            keptJokers[#keptJokers + 1] = j
        end
    end
    updatedJokers = keptJokers

    -- 7. Plasma Deck balances Chips and Mult
    if state.deckId == "plasma" then
        local avg = math.floor((chips + mult) / 2)
        chips = avg
        mult = avg
        pushEvent("deck", "plasma", "Plasma Balance", "balance", avg)
    end

    local handScore = math.floor(chips * mult)

    local result = {
        handType = handType,
        displayName = eval.displayName,
        level = handLevel and handLevel.level or 1,
        scoringCardIds = eval.scoringCardIds,
        playedCards = updatedPlayedCards,
        events = events,
        finalChips = chips,
        finalMult = mult,
        handScore = handScore,
        moneyEarned = moneyEarned,
        shatteredCardIds = shatteredCardIds,
        updatedJokers = updatedJokers,
        updatedPlayedCards = updatedPlayedCards,
        dnaClonedCard = dnaClonedCard,
    }

    return result, rngState
end

return scoring
