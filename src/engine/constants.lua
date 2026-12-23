-- Shared constants, tables, and visual metadata (RGB floats 0..1)
local constants = {}

constants.SUITS = { "spades", "hearts", "clubs", "diamonds" }

constants.SUIT_ORDER = {
    spades = 1,
    hearts = 2,
    clubs = 3,
    diamonds = 4,
}

constants.SUIT_LABELS = {
    spades = "Spades",
    hearts = "Hearts",
    clubs = "Clubs",
    diamonds = "Diamonds",
}

constants.SUIT_COLORS = {
    spades   = { 0.22, 0.26, 0.35 },
    hearts   = { 0.90, 0.25, 0.28 },
    clubs    = { 0.16, 0.44, 0.46 },
    diamonds = { 0.94, 0.56, 0.18 },
}

constants.RANKS = { 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14 }

constants.RANK_LABELS = {
    [2] = "2",
    [3] = "3",
    [4] = "4",
    [5] = "5",
    [6] = "6",
    [7] = "7",
    [8] = "8",
    [9] = "9",
    [10] = "10",
    [11] = "J",
    [12] = "Q",
    [13] = "K",
    [14] = "A",
}

-- Strongest to weakest
constants.HAND_ORDER = {
    "flush_five",
    "flush_house",
    "five_of_a_kind",
    "straight_flush",
    "four_of_a_kind",
    "full_house",
    "flush",
    "straight",
    "three_of_a_kind",
    "two_pair",
    "pair",
    "high_card",
}

constants.ANTE_BASE_CHIPS = {
    [1] = 300,
    [2] = 800,
    [3] = 2000,
    [4] = 5000,
    [5] = 11000,
    [6] = 20000,
    [7] = 35000,
    [8] = 50000,
    [9] = 110000,
    [10] = 560000,
    [11] = 7200000,
    [12] = 300000000,
    [13] = 47000000000,
}

function constants.getAnteBaseChips(ante)
    local a = math.max(1, math.floor(ante or 1))
    if constants.ANTE_BASE_CHIPS[a] then
        return constants.ANTE_BASE_CHIPS[a]
    end
    -- Exponential endless scaling beyond Ante 13
    local base = constants.ANTE_BASE_CHIPS[13]
    local steps = a - 13
    local value = base
    for i = 1, steps do
        value = value * (250 * (1.8 ^ (i - 1)))
    end
    return math.floor(value)
end

constants.RARITY_COLORS = {
    common    = { 0.00, 0.62, 1.00 },
    uncommon  = { 0.28, 0.78, 0.54 },
    rare      = { 0.96, 0.30, 0.27 },
    legendary = { 0.68, 0.32, 0.96 },
}

constants.ENHANCEMENTS = {
    bonus = {
        id = "bonus",
        name = "Bonus Card",
        desc = "+30 extra Chips when scored",
        color = { 0.22, 0.58, 0.96 },
    },
    mult = {
        id = "mult",
        name = "Mult Card",
        desc = "+4 Mult when scored",
        color = { 0.94, 0.28, 0.26 },
    },
    wild = {
        id = "wild",
        name = "Wild Card",
        desc = "Can be used as any suit",
        color = { 0.92, 0.72, 0.22 },
    },
    glass = {
        id = "glass",
        name = "Glass Card",
        desc = "X2 Mult; 1 in 4 chance to destroy",
        color = { 0.70, 0.92, 0.98 },
    },
    steel = {
        id = "steel",
        name = "Steel Card",
        desc = "X1.5 Mult while held in hand",
        color = { 0.64, 0.70, 0.78 },
    },
    stone = {
        id = "stone",
        name = "Stone Card",
        desc = "+50 Chips; no rank or suit",
        color = { 0.56, 0.56, 0.58 },
    },
    gold = {
        id = "gold",
        name = "Gold Card",
        desc = "$3 if held in hand at end of round",
        color = { 0.98, 0.78, 0.18 },
    },
    lucky = {
        id = "lucky",
        name = "Lucky Card",
        desc = "1 in 5: +20 Mult; 1 in 15: +$20",
        color = { 0.28, 0.80, 0.44 },
    },
}

constants.EDITIONS = {
    foil = {
        id = "foil",
        name = "Foil",
        desc = "+50 Chips",
        color = { 0.32, 0.68, 1.00 },
    },
    holographic = {
        id = "holographic",
        name = "Holographic",
        desc = "+10 Mult",
        color = { 0.96, 0.38, 0.56 },
    },
    polychrome = {
        id = "polychrome",
        name = "Polychrome",
        desc = "X1.5 Mult",
        color = { 0.96, 0.68, 0.24 },
    },
}

constants.SEALS = {
    gold = {
        id = "gold",
        name = "Gold Seal",
        desc = "Earn $3 when played and scored",
        color = { 0.98, 0.78, 0.16 },
    },
    red = {
        id = "red",
        name = "Red Seal",
        desc = "Retrigger this card 1 time",
        color = { 0.94, 0.24, 0.24 },
    },
    blue = {
        id = "blue",
        name = "Blue Seal",
        desc = "Creates Planet of final hand if held",
        color = { 0.22, 0.58, 0.98 },
    },
    purple = {
        id = "purple",
        name = "Purple Seal",
        desc = "Creates a Tarot card when discarded",
        color = { 0.68, 0.34, 0.92 },
    },
}

return constants
