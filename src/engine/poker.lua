-- Pure poker hand evaluation logic with Balatro modifiers
local constants = require("src.engine.constants")

local poker = {}

function poker.cardMatchesSuit(card, targetSuit, smeared)
    if not card or card.enhancement == "stone" then
        return false
    end
    if card.enhancement == "wild" and not card.debuffed then
        return true
    end
    if card.suit == targetSuit then
        return true
    end
    if smeared then
        local targetRed = (targetSuit == "hearts" or targetSuit == "diamonds")
        local cardRed = (card.suit == "hearts" or card.suit == "diamonds")
        return targetRed == cardRed
    end
    return false
end

function poker.isFaceCard(card, pareidolia)
    if not card or card.enhancement == "stone" then
        return false
    end
    if pareidolia then
        return true
    end
    return card.rank == 11 or card.rank == 12 or card.rank == 13
end

function poker.getCardBaseChips(card)
    if not card then
        return 0
    end
    if card.enhancement == "stone" then
        return 50
    end
    if card.rank == 14 then
        return 11
    end
    if card.rank >= 10 then
        return 10
    end
    return card.rank
end

local HAND_DISPLAY_NAMES = {
    flush_five      = "Flush Five",
    flush_house     = "Flush House",
    five_of_a_kind  = "Five of a Kind",
    straight_flush  = "Straight Flush",
    four_of_a_kind  = "Four of a Kind",
    full_house      = "Full House",
    flush           = "Flush",
    straight        = "Straight",
    three_of_a_kind = "Three of a Kind",
    two_pair        = "Two Pair",
    pair            = "Pair",
    high_card       = "High Card",
}

local function findFlushCards(activeCards, reqLen, smeared)
    local best = nil
    local bestSum = -1
    for _, suit in ipairs(constants.SUITS) do
        local matched = {}
        local sum = 0
        for _, card in ipairs(activeCards) do
            if poker.cardMatchesSuit(card, suit, smeared) then
                matched[#matched + 1] = card
                sum = sum + (card.rank or 0)
            end
        end
        if #matched >= reqLen then
            if not best or #matched > #best or (#matched == #best and sum > bestSum) then
                best = matched
                bestSum = sum
            end
        end
    end
    return best
end

-- Returns (straightCards, isRoyal) or (nil, false)
local function findStraightCards(activeCards, reqLen, shortcut)
    if #activeCards < reqLen then
        return nil, false
    end
    local maxGap = shortcut and 2 or 1
    local rankSet = {}
    local uniqueRanks = {}
    for _, card in ipairs(activeCards) do
        local r = card.rank
        if not rankSet[r] then
            rankSet[r] = true
            uniqueRanks[#uniqueRanks + 1] = r
        end
        if r == 14 and not rankSet[1] then
            rankSet[1] = true
            uniqueRanks[#uniqueRanks + 1] = 1
        end
    end
    table.sort(uniqueRanks, function(a, b) return a > b end)

    -- Search from highest starting rank downward for a sequence of at least reqLen
    local bestSeq = nil
    for i = 1, #uniqueRanks do
        local seq = { uniqueRanks[i] }
        local prev = uniqueRanks[i]
        for j = i + 1, #uniqueRanks do
            local curr = uniqueRanks[j]
            local diff = prev - curr
            if diff >= 1 and diff <= maxGap then
                -- Prevent using Ace as both 14 and 1 in the same straight
                if not (curr == 1 and seq[1] == 14) then
                    seq[#seq + 1] = curr
                    prev = curr
                end
            else
                break
            end
        end
        if #seq >= reqLen then
            if not bestSeq or #seq > #bestSeq or (#seq == #bestSeq and seq[1] > bestSeq[1]) then
                bestSeq = seq
            end
        end
    end

    if not bestSeq then
        return nil, false
    end

    local inStraight = {}
    for _, r in ipairs(bestSeq) do
        if r == 1 then
            inStraight[14] = true
        else
            inStraight[r] = true
        end
    end

    local matched = {}
    local pickedRank = {}
    for _, card in ipairs(activeCards) do
        if inStraight[card.rank] and not pickedRank[card.rank] then
            pickedRank[card.rank] = true
            matched[#matched + 1] = card
        end
    end

    -- Royal flush check: A-K-Q-J-10 (or with Four Fingers, all cards in 10..14 including A)
    local isRoyal = false
    if bestSeq[1] == 14 and bestSeq[#bestSeq] >= 10 then
        local hasAllStandard = rankSet[10] and rankSet[11] and rankSet[12] and rankSet[13] and rankSet[14]
        if #bestSeq >= 5 and hasAllStandard then
            isRoyal = true
        elseif reqLen == 4 and #bestSeq >= 4 then
            isRoyal = true
        end
    end

    return matched, isRoyal
end

local function makeResult(handType, displayName, cards, scoringMap)
    local scoringCardIds = {}
    local allPlayedIds = {}
    for _, card in ipairs(cards) do
        allPlayedIds[#allPlayedIds + 1] = card.id
        if scoringMap[card.id] then
            scoringCardIds[#scoringCardIds + 1] = card.id
        end
    end
    return {
        type = handType,
        displayName = displayName or HAND_DISPLAY_NAMES[handType] or handType,
        scoringCardIds = scoringCardIds,
        scoringMap = scoringMap,
        allPlayedIds = allPlayedIds,
    }
end

function poker.evaluateHand(cards, opts)
    opts = opts or {}
    cards = cards or {}
    local scoringMap = {}

    if #cards == 0 then
        return makeResult("high_card", HAND_DISPLAY_NAMES.high_card, cards, scoringMap)
    end

    local activeCards = {}
    local stoneCards = {}
    for _, card in ipairs(cards) do
        if card.enhancement == "stone" then
            stoneCards[#stoneCards + 1] = card
            scoringMap[card.id] = true
        else
            activeCards[#activeCards + 1] = card
        end
        if opts.splash then
            scoringMap[card.id] = true
        end
    end

    -- All stone cards -> High Card where every stone card scores
    if #activeCards == 0 then
        return makeResult("high_card", HAND_DISPLAY_NAMES.high_card, cards, scoringMap)
    end

    -- Group active cards by rank
    local rankGroups = {}
    for _, card in ipairs(activeCards) do
        local g = rankGroups[card.rank]
        if not g then
            g = { rank = card.rank, cards = {} }
            rankGroups[card.rank] = g
        end
        g.cards[#g.cards + 1] = card
    end

    local groups = {}
    for _, g in pairs(rankGroups) do
        groups[#groups + 1] = g
    end
    table.sort(groups, function(a, b)
        if #a.cards ~= #b.cards then
            return #a.cards > #b.cards
        end
        return a.rank > b.rank
    end)

    local reqLen = opts.fourFingers and 4 or 5
    local flushCards = findFlushCards(activeCards, reqLen, opts.smeared)
    local straightCards, isRoyal = findStraightCards(activeCards, reqLen, opts.shortcut)

    local isFlush = (flushCards ~= nil)
    local isStraight = (straightCards ~= nil)
    local topCount = #groups[1].cards
    local secondCount = (#groups >= 2) and #groups[2].cards or 0

    local handType = "high_card"
    local displayName = HAND_DISPLAY_NAMES.high_card

    if topCount >= 5 and isFlush then
        handType = "flush_five"
        displayName = HAND_DISPLAY_NAMES.flush_five
        for _, c in ipairs(groups[1].cards) do scoringMap[c.id] = true end
        for _, c in ipairs(flushCards) do scoringMap[c.id] = true end
    elseif topCount >= 3 and secondCount >= 2 and isFlush then
        handType = "flush_house"
        displayName = HAND_DISPLAY_NAMES.flush_house
        for _, c in ipairs(groups[1].cards) do scoringMap[c.id] = true end
        for _, c in ipairs(groups[2].cards) do scoringMap[c.id] = true end
        for _, c in ipairs(flushCards) do scoringMap[c.id] = true end
    elseif topCount >= 5 then
        handType = "five_of_a_kind"
        displayName = HAND_DISPLAY_NAMES.five_of_a_kind
        for _, c in ipairs(groups[1].cards) do scoringMap[c.id] = true end
    elseif isFlush and isStraight then
        handType = "straight_flush"
        displayName = isRoyal and "Royal Flush" or HAND_DISPLAY_NAMES.straight_flush
        for _, c in ipairs(flushCards) do scoringMap[c.id] = true end
        for _, c in ipairs(straightCards) do scoringMap[c.id] = true end
    elseif topCount >= 4 then
        handType = "four_of_a_kind"
        displayName = HAND_DISPLAY_NAMES.four_of_a_kind
        for _, c in ipairs(groups[1].cards) do scoringMap[c.id] = true end
    elseif topCount >= 3 and secondCount >= 2 then
        handType = "full_house"
        displayName = HAND_DISPLAY_NAMES.full_house
        for _, c in ipairs(groups[1].cards) do scoringMap[c.id] = true end
        for _, c in ipairs(groups[2].cards) do scoringMap[c.id] = true end
    elseif isFlush then
        handType = "flush"
        displayName = HAND_DISPLAY_NAMES.flush
        for _, c in ipairs(flushCards) do scoringMap[c.id] = true end
    elseif isStraight then
        handType = "straight"
        displayName = HAND_DISPLAY_NAMES.straight
        for _, c in ipairs(straightCards) do scoringMap[c.id] = true end
    elseif topCount >= 3 then
        handType = "three_of_a_kind"
        displayName = HAND_DISPLAY_NAMES.three_of_a_kind
        for _, c in ipairs(groups[1].cards) do scoringMap[c.id] = true end
    elseif topCount >= 2 and secondCount >= 2 then
        handType = "two_pair"
        displayName = HAND_DISPLAY_NAMES.two_pair
        for _, c in ipairs(groups[1].cards) do scoringMap[c.id] = true end
        for _, c in ipairs(groups[2].cards) do scoringMap[c.id] = true end
    elseif topCount >= 2 then
        handType = "pair"
        displayName = HAND_DISPLAY_NAMES.pair
        for _, c in ipairs(groups[1].cards) do scoringMap[c.id] = true end
    else
        handType = "high_card"
        displayName = HAND_DISPLAY_NAMES.high_card
        scoringMap[groups[1].cards[1].id] = true
    end

    -- Ensure stone cards remain flagged (already done above)
    for _, c in ipairs(stoneCards) do
        scoringMap[c.id] = true
    end

    return makeResult(handType, displayName, cards, scoringMap)
end

return poker
