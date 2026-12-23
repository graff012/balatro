-- Game data: Hand levels, Decks, Boss Blinds, Consumables, Vouchers, Tags, Booster Packs
local data = {}

-- Authentic Balatro base hand values
local HAND_BASE_SPECS = {
    high_card       = { name = "High Card",       baseChips = 5,   baseMult = 1,  chipsPerLevel = 10, multPerLevel = 1, secret = false },
    pair            = { name = "Pair",            baseChips = 10,  baseMult = 2,  chipsPerLevel = 15, multPerLevel = 1, secret = false },
    two_pair        = { name = "Two Pair",        baseChips = 20,  baseMult = 2,  chipsPerLevel = 20, multPerLevel = 1, secret = false },
    three_of_a_kind = { name = "Three of a Kind", baseChips = 30,  baseMult = 3,  chipsPerLevel = 20, multPerLevel = 2, secret = false },
    straight        = { name = "Straight",        baseChips = 30,  baseMult = 4,  chipsPerLevel = 30, multPerLevel = 3, secret = false },
    flush           = { name = "Flush",           baseChips = 35,  baseMult = 4,  chipsPerLevel = 15, multPerLevel = 2, secret = false },
    full_house      = { name = "Full House",      baseChips = 40,  baseMult = 4,  chipsPerLevel = 25, multPerLevel = 2, secret = false },
    four_of_a_kind  = { name = "Four of a Kind",  baseChips = 60,  baseMult = 7,  chipsPerLevel = 30, multPerLevel = 3, secret = false },
    straight_flush  = { name = "Straight Flush",  baseChips = 100, baseMult = 8,  chipsPerLevel = 40, multPerLevel = 4, secret = false },
    five_of_a_kind  = { name = "Five of a Kind",  baseChips = 120, baseMult = 12, chipsPerLevel = 35, multPerLevel = 3, secret = true  },
    flush_house     = { name = "Flush House",     baseChips = 140, baseMult = 14, chipsPerLevel = 40, multPerLevel = 4, secret = true  },
    flush_five      = { name = "Flush Five",      baseChips = 160, baseMult = 16, chipsPerLevel = 50, multPerLevel = 3, secret = true  },
}

function data.createInitialHandLevels()
    local levels = {}
    for handType, spec in pairs(HAND_BASE_SPECS) do
        levels[handType] = {
            type = handType,
            name = spec.name,
            level = 1,
            baseChips = spec.baseChips,
            baseMult = spec.baseMult,
            chipsPerLevel = spec.chipsPerLevel,
            multPerLevel = spec.multPerLevel,
            playedCount = 0,
            secret = spec.secret,
        }
    end
    return levels
end

function data.getHandChipsAndMult(hl)
    if not hl then
        return 5, 1
    end
    local extraLevels = math.max(0, (hl.level or 1) - 1)
    local chips = hl.baseChips + extraLevels * hl.chipsPerLevel
    local mult = hl.baseMult + extraLevels * hl.multPerLevel
    return chips, mult
end

-- 7 Starter Decks
data.DECK_ORDER = { "red", "blue", "yellow", "green", "checkered", "abandoned", "plasma" }

data.DECKS = {
    red = {
        id = "red",
        name = "Red Deck",
        description = "+1 discard every round",
        color = { 0.86, 0.24, 0.22 },
        secondary = { 0.52, 0.10, 0.12 },
    },
    blue = {
        id = "blue",
        name = "Blue Deck",
        description = "+1 hand every round",
        color = { 0.18, 0.46, 0.88 },
        secondary = { 0.08, 0.22, 0.52 },
    },
    yellow = {
        id = "yellow",
        name = "Yellow Deck",
        description = "Start with an extra $10",
        color = { 0.94, 0.72, 0.16 },
        secondary = { 0.62, 0.42, 0.06 },
    },
    green = {
        id = "green",
        name = "Green Deck",
        description = "$2 per remaining Hand and $1 per Discard; no interest",
        color = { 0.22, 0.68, 0.40 },
        secondary = { 0.08, 0.36, 0.20 },
    },
    checkered = {
        id = "checkered",
        name = "Checkered Deck",
        description = "Start with 26 Spades and 26 Hearts in deck",
        color = { 0.22, 0.22, 0.28 },
        secondary = { 0.86, 0.24, 0.28 },
    },
    abandoned = {
        id = "abandoned",
        name = "Abandoned Deck",
        description = "Start with no Face Cards in your deck",
        color = { 0.52, 0.40, 0.28 },
        secondary = { 0.26, 0.20, 0.14 },
    },
    plasma = {
        id = "plasma",
        name = "Plasma Deck",
        description = "Balance Chips and Mult when scoring; 2X base Blind size",
        color = { 0.58, 0.28, 0.92 },
        secondary = { 0.28, 0.74, 0.98 },
    },
}

-- 16 Boss Blinds (14 regular + 2 Ante-8 finishers)
data.BOSS_BLIND_IDS = {
    "the_hook", "the_wall", "the_psychic", "the_club", "the_goad",
    "the_head", "the_window", "the_water", "the_needle", "the_manacle",
    "the_flint", "the_eye", "the_mouth", "the_mark",
    "violet_vessel", "crimson_heart",
}

data.BOSS_BLINDS = {
    the_hook = {
        id = "the_hook",
        name = "The Hook",
        description = "Discards 2 random cards per hand played",
        minAnte = 1,
        finisher = false,
        scoreMult = 2,
        reward = 5,
        color = { 0.66, 0.26, 0.18 },
    },
    the_wall = {
        id = "the_wall",
        name = "The Wall",
        description = "Extra large blind",
        minAnte = 2,
        finisher = false,
        scoreMult = 4,
        reward = 5,
        color = { 0.54, 0.34, 0.56 },
    },
    the_psychic = {
        id = "the_psychic",
        name = "The Psychic",
        description = "Must play 5 cards",
        minAnte = 1,
        finisher = false,
        scoreMult = 2,
        reward = 5,
        color = { 0.88, 0.72, 0.24 },
    },
    the_club = {
        id = "the_club",
        name = "The Club",
        description = "All Club cards are debuffed",
        minAnte = 1,
        finisher = false,
        scoreMult = 2,
        reward = 5,
        color = { 0.22, 0.44, 0.40 },
    },
    the_goad = {
        id = "the_goad",
        name = "The Goad",
        description = "All Spade cards are debuffed",
        minAnte = 1,
        finisher = false,
        scoreMult = 2,
        reward = 5,
        color = { 0.42, 0.34, 0.52 },
    },
    the_head = {
        id = "the_head",
        name = "The Head",
        description = "All Heart cards are debuffed",
        minAnte = 1,
        finisher = false,
        scoreMult = 2,
        reward = 5,
        color = { 0.66, 0.48, 0.54 },
    },
    the_window = {
        id = "the_window",
        name = "The Window",
        description = "All Diamond cards are debuffed",
        minAnte = 1,
        finisher = false,
        scoreMult = 2,
        reward = 5,
        color = { 0.64, 0.58, 0.46 },
    },
    the_water = {
        id = "the_water",
        name = "The Water",
        description = "Start with 0 discards",
        minAnte = 2,
        finisher = false,
        scoreMult = 2,
        reward = 5,
        color = { 0.74, 0.82, 0.88 },
    },
    the_needle = {
        id = "the_needle",
        name = "The Needle",
        description = "Play only 1 hand",
        minAnte = 2,
        finisher = false,
        scoreMult = 1,
        reward = 5,
        color = { 0.36, 0.46, 0.24 },
    },
    the_manacle = {
        id = "the_manacle",
        name = "The Manacle",
        description = "-1 hand size",
        minAnte = 1,
        finisher = false,
        scoreMult = 2,
        reward = 5,
        color = { 0.34, 0.36, 0.38 },
    },
    the_flint = {
        id = "the_flint",
        name = "The Flint",
        description = "Base Chips and Mult are halved",
        minAnte = 2,
        finisher = false,
        scoreMult = 2,
        reward = 5,
        color = { 0.86, 0.44, 0.20 },
    },
    the_eye = {
        id = "the_eye",
        name = "The Eye",
        description = "No repeat hand types this round",
        minAnte = 3,
        finisher = false,
        scoreMult = 2,
        reward = 5,
        color = { 0.28, 0.42, 0.72 },
    },
    the_mouth = {
        id = "the_mouth",
        name = "The Mouth",
        description = "Play only 1 hand type this round",
        minAnte = 2,
        finisher = false,
        scoreMult = 2,
        reward = 5,
        color = { 0.68, 0.44, 0.56 },
    },
    the_mark = {
        id = "the_mark",
        name = "The Mark",
        description = "All face cards are drawn face down",
        minAnte = 2,
        finisher = false,
        scoreMult = 2,
        reward = 5,
        color = { 0.42, 0.20, 0.24 },
    },
    violet_vessel = {
        id = "violet_vessel",
        name = "Violet Vessel",
        description = "Very large blind",
        minAnte = 8,
        finisher = true,
        scoreMult = 6,
        reward = 8,
        color = { 0.54, 0.36, 0.84 },
    },
    crimson_heart = {
        id = "crimson_heart",
        name = "Crimson Heart",
        description = "One random Joker disabled every hand",
        minAnte = 8,
        finisher = true,
        scoreMult = 2,
        reward = 8,
        color = { 0.68, 0.16, 0.20 },
    },
}

-- 12 Planet Cards
data.PLANET_IDS = {
    "pluto", "mercury", "uranus", "venus", "saturn", "jupiter",
    "earth", "mars", "neptune", "planet_x", "ceres", "eris",
}

data.PLANETS = {
    pluto = {
        id = "pluto", kind = "planet", name = "Pluto", handType = "high_card", cost = 3,
        description = "Level up High Card (+10 Chips, +1 Mult)",
        color = { 0.38, 0.66, 0.84 }, secret = false,
    },
    mercury = {
        id = "mercury", kind = "planet", name = "Mercury", handType = "pair", cost = 3,
        description = "Level up Pair (+15 Chips, +1 Mult)",
        color = { 0.46, 0.72, 0.88 }, secret = false,
    },
    uranus = {
        id = "uranus", kind = "planet", name = "Uranus", handType = "two_pair", cost = 3,
        description = "Level up Two Pair (+20 Chips, +1 Mult)",
        color = { 0.44, 0.84, 0.90 }, secret = false,
    },
    venus = {
        id = "venus", kind = "planet", name = "Venus", handType = "three_of_a_kind", cost = 3,
        description = "Level up Three of a Kind (+20 Chips, +2 Mult)",
        color = { 0.88, 0.68, 0.46 }, secret = false,
    },
    saturn = {
        id = "saturn", kind = "planet", name = "Saturn", handType = "straight", cost = 3,
        description = "Level up Straight (+30 Chips, +3 Mult)",
        color = { 0.86, 0.76, 0.50 }, secret = false,
    },
    jupiter = {
        id = "jupiter", kind = "planet", name = "Jupiter", handType = "flush", cost = 3,
        description = "Level up Flush (+15 Chips, +2 Mult)",
        color = { 0.84, 0.52, 0.34 }, secret = false,
    },
    earth = {
        id = "earth", kind = "planet", name = "Earth", handType = "full_house", cost = 3,
        description = "Level up Full House (+25 Chips, +2 Mult)",
        color = { 0.32, 0.64, 0.88 }, secret = false,
    },
    mars = {
        id = "mars", kind = "planet", name = "Mars", handType = "four_of_a_kind", cost = 3,
        description = "Level up Four of a Kind (+30 Chips, +3 Mult)",
        color = { 0.86, 0.36, 0.28 }, secret = false,
    },
    neptune = {
        id = "neptune", kind = "planet", name = "Neptune", handType = "straight_flush", cost = 3,
        description = "Level up Straight Flush (+40 Chips, +4 Mult)",
        color = { 0.26, 0.44, 0.92 }, secret = false,
    },
    planet_x = {
        id = "planet_x", kind = "planet", name = "Planet X", handType = "five_of_a_kind", cost = 3,
        description = "Level up Five of a Kind (+35 Chips, +3 Mult)",
        color = { 0.42, 0.76, 0.96 }, secret = true,
    },
    ceres = {
        id = "ceres", kind = "planet", name = "Ceres", handType = "flush_house", cost = 3,
        description = "Level up Flush House (+40 Chips, +4 Mult)",
        color = { 0.64, 0.60, 0.56 }, secret = true,
    },
    eris = {
        id = "eris", kind = "planet", name = "Eris", handType = "flush_five", cost = 3,
        description = "Level up Flush Five (+50 Chips, +3 Mult)",
        color = { 0.82, 0.56, 0.68 }, secret = true,
    },
}

data.HAND_TO_PLANET = {
    high_card       = "pluto",
    pair            = "mercury",
    two_pair        = "uranus",
    three_of_a_kind = "venus",
    straight        = "saturn",
    flush           = "jupiter",
    full_house      = "earth",
    four_of_a_kind  = "mars",
    straight_flush  = "neptune",
    five_of_a_kind  = "planet_x",
    flush_house     = "ceres",
    flush_five      = "eris",
}

-- 21 Tarot Cards
data.TAROT_IDS = {
    "the_fool", "the_magician", "high_priestess", "the_empress", "the_emperor",
    "the_hierophant", "the_lovers", "the_chariot", "justice", "the_hermit",
    "wheel_of_fortune", "strength", "hanged_man", "death", "temperance",
    "the_devil", "the_tower", "the_star", "the_moon", "the_sun", "the_world",
}

data.TAROTS = {
    the_fool = {
        id = "the_fool", kind = "tarot", name = "The Fool", cost = 3, minTargets = 0, maxTargets = 0,
        description = "Creates the last Tarot or Planet card used",
        color = { 0.72, 0.52, 0.88 },
    },
    the_magician = {
        id = "the_magician", kind = "tarot", name = "The Magician", cost = 3, minTargets = 1, maxTargets = 2,
        description = "Enhances up to 2 selected cards to Lucky Cards",
        color = { 0.52, 0.44, 0.84 },
    },
    high_priestess = {
        id = "high_priestess", kind = "tarot", name = "The High Priestess", cost = 3, minTargets = 0, maxTargets = 0,
        description = "Creates up to 2 random Planet cards",
        color = { 0.42, 0.56, 0.90 },
    },
    the_empress = {
        id = "the_empress", kind = "tarot", name = "The Empress", cost = 3, minTargets = 1, maxTargets = 2,
        description = "Enhances up to 2 selected cards to Mult Cards",
        color = { 0.86, 0.36, 0.42 },
    },
    the_emperor = {
        id = "the_emperor", kind = "tarot", name = "The Emperor", cost = 3, minTargets = 0, maxTargets = 0,
        description = "Creates up to 2 random Tarot cards",
        color = { 0.82, 0.44, 0.28 },
    },
    the_hierophant = {
        id = "the_hierophant", kind = "tarot", name = "The Hierophant", cost = 3, minTargets = 1, maxTargets = 2,
        description = "Enhances up to 2 selected cards to Bonus Cards",
        color = { 0.34, 0.62, 0.92 },
    },
    the_lovers = {
        id = "the_lovers", kind = "tarot", name = "The Lovers", cost = 3, minTargets = 1, maxTargets = 1,
        description = "Enhances 1 selected card into a Wild Card",
        color = { 0.90, 0.64, 0.32 },
    },
    the_chariot = {
        id = "the_chariot", kind = "tarot", name = "The Chariot", cost = 3, minTargets = 1, maxTargets = 1,
        description = "Enhances 1 selected card into a Steel Card",
        color = { 0.60, 0.66, 0.78 },
    },
    justice = {
        id = "justice", kind = "tarot", name = "Justice", cost = 3, minTargets = 1, maxTargets = 1,
        description = "Enhances 1 selected card into a Glass Card",
        color = { 0.62, 0.88, 0.96 },
    },
    the_hermit = {
        id = "the_hermit", kind = "tarot", name = "The Hermit", cost = 3, minTargets = 0, maxTargets = 0,
        description = "Doubles money (Max of $20)",
        color = { 0.92, 0.76, 0.26 },
    },
    wheel_of_fortune = {
        id = "wheel_of_fortune", kind = "tarot", name = "The Wheel of Fortune", cost = 3, minTargets = 0, maxTargets = 0,
        description = "1 in 4 chance to add Foil, Holo, or Poly to a random Joker",
        color = { 0.66, 0.44, 0.92 },
    },
    strength = {
        id = "strength", kind = "tarot", name = "Strength", cost = 3, minTargets = 1, maxTargets = 2,
        description = "Increases rank of up to 2 selected cards by 1",
        color = { 0.86, 0.56, 0.26 },
    },
    hanged_man = {
        id = "hanged_man", kind = "tarot", name = "The Hanged Man", cost = 3, minTargets = 1, maxTargets = 2,
        description = "Destroys up to 2 selected cards",
        color = { 0.58, 0.34, 0.52 },
    },
    death = {
        id = "death", kind = "tarot", name = "Death", cost = 3, minTargets = 2, maxTargets = 2,
        description = "Select 2 cards: convert the left card into the right card",
        color = { 0.38, 0.32, 0.44 },
    },
    temperance = {
        id = "temperance", kind = "tarot", name = "Temperance", cost = 3, minTargets = 0, maxTargets = 0,
        description = "Gives total sell value of all Jokers (Max $50)",
        color = { 0.92, 0.74, 0.32 },
    },
    the_devil = {
        id = "the_devil", kind = "tarot", name = "The Devil", cost = 3, minTargets = 1, maxTargets = 1,
        description = "Enhances 1 selected card into a Gold Card",
        color = { 0.96, 0.76, 0.18 },
    },
    the_tower = {
        id = "the_tower", kind = "tarot", name = "The Tower", cost = 3, minTargets = 1, maxTargets = 1,
        description = "Enhances 1 selected card into a Stone Card",
        color = { 0.56, 0.54, 0.56 },
    },
    the_star = {
        id = "the_star", kind = "tarot", name = "The Star", cost = 3, minTargets = 1, maxTargets = 3,
        description = "Converts up to 3 selected cards to Diamonds",
        color = { 0.94, 0.56, 0.22 },
    },
    the_moon = {
        id = "the_moon", kind = "tarot", name = "The Moon", cost = 3, minTargets = 1, maxTargets = 3,
        description = "Converts up to 3 selected cards to Clubs",
        color = { 0.22, 0.52, 0.50 },
    },
    the_sun = {
        id = "the_sun", kind = "tarot", name = "The Sun", cost = 3, minTargets = 1, maxTargets = 3,
        description = "Converts up to 3 selected cards to Hearts",
        color = { 0.90, 0.28, 0.30 },
    },
    the_world = {
        id = "the_world", kind = "tarot", name = "The World", cost = 3, minTargets = 1, maxTargets = 3,
        description = "Converts up to 3 selected cards to Spades",
        color = { 0.32, 0.36, 0.50 },
    },
}

-- 7 Spectral Cards
data.SPECTRAL_IDS = {
    "aura", "deja_vu", "talisman", "cryptid", "immolate", "hex", "black_hole",
}

data.SPECTRALS = {
    aura = {
        id = "aura", kind = "spectral", name = "Aura", cost = 4, minTargets = 1, maxTargets = 1,
        description = "Add Foil, Holographic, or Polychrome to 1 selected card",
        color = { 0.44, 0.82, 0.98 },
    },
    deja_vu = {
        id = "deja_vu", kind = "spectral", name = "Deja Vu", cost = 4, minTargets = 1, maxTargets = 1,
        description = "Add a Red Seal to 1 selected card in your hand",
        color = { 0.92, 0.28, 0.32 },
    },
    talisman = {
        id = "talisman", kind = "spectral", name = "Talisman", cost = 4, minTargets = 1, maxTargets = 1,
        description = "Add a Gold Seal to 1 selected card in your hand",
        color = { 0.98, 0.78, 0.20 },
    },
    cryptid = {
        id = "cryptid", kind = "spectral", name = "Cryptid", cost = 4, minTargets = 1, maxTargets = 1,
        description = "Create 2 copies of 1 selected card in your hand",
        color = { 0.36, 0.52, 0.96 },
    },
    immolate = {
        id = "immolate", kind = "spectral", name = "Immolate", cost = 4, minTargets = 0, maxTargets = 0,
        description = "Destroys 5 random cards in hand, gain $20",
        color = { 0.96, 0.42, 0.16 },
    },
    hex = {
        id = "hex", kind = "spectral", name = "Hex", cost = 4, minTargets = 0, maxTargets = 0,
        description = "Add Polychrome to a random Joker, destroy all other Jokers",
        color = { 0.72, 0.28, 0.96 },
    },
    black_hole = {
        id = "black_hole", kind = "spectral", name = "Black Hole", cost = 4, minTargets = 0, maxTargets = 0,
        description = "Upgrade every poker hand by 1 level",
        color = { 0.20, 0.18, 0.32 },
    },
}

function data.getConsumableDef(defId)
    if not defId then return nil end
    return data.PLANETS[defId] or data.TAROTS[defId] or data.SPECTRALS[defId]
end

-- 10 Vouchers
data.VOUCHER_IDS = {
    "overstock", "clearance_sale", "hone", "reroll_surplus", "crystal_ball",
    "grabber", "wasteful", "seed_money", "paint_brush", "telescope",
}

data.VOUCHERS = {
    overstock = {
        id = "overstock", name = "Overstock", cost = 10,
        description = "+1 card slot available in shop",
        color = { 0.82, 0.34, 0.28 },
    },
    clearance_sale = {
        id = "clearance_sale", name = "Clearance Sale", cost = 10,
        description = "All cards and packs in shop are 25% off",
        color = { 0.28, 0.72, 0.44 },
    },
    hone = {
        id = "hone", name = "Hone", cost = 10,
        description = "Foil, Holo, and Polychrome appear 2X more often",
        color = { 0.68, 0.36, 0.92 },
    },
    reroll_surplus = {
        id = "reroll_surplus", name = "Reroll Surplus", cost = 10,
        description = "Rerolls cost $2 less",
        color = { 0.26, 0.62, 0.88 },
    },
    crystal_ball = {
        id = "crystal_ball", name = "Crystal Ball", cost = 10,
        description = "+1 consumable slot",
        color = { 0.56, 0.42, 0.88 },
    },
    grabber = {
        id = "grabber", name = "Grabber", cost = 10,
        description = "Permanently gain +1 hand per round",
        color = { 0.22, 0.54, 0.94 },
    },
    wasteful = {
        id = "wasteful", name = "Wasteful", cost = 10,
        description = "Permanently gain +1 discard each round",
        color = { 0.88, 0.30, 0.26 },
    },
    seed_money = {
        id = "seed_money", name = "Seed Money", cost = 10,
        description = "Raise the cap on interest earned per round to $10",
        color = { 0.94, 0.74, 0.18 },
    },
    paint_brush = {
        id = "paint_brush", name = "Paint Brush", cost = 10,
        description = "+1 hand size",
        color = { 0.86, 0.44, 0.58 },
    },
    telescope = {
        id = "telescope", name = "Telescope", cost = 10,
        description = "Celestial Packs always contain the Planet for your most played hand",
        color = { 0.24, 0.66, 0.78 },
    },
}

-- 9 Skip Tags
data.TAG_IDS = {
    "investment", "economy", "foil", "holographic", "polychrome",
    "coupon", "d6", "orbital", "buffoon",
}

data.TAGS = {
    investment = {
        id = "investment", name = "Investment Tag",
        description = "After defeating the Boss Blind, gain $25",
        color = { 0.94, 0.74, 0.18 },
    },
    economy = {
        id = "economy", name = "Economy Tag",
        description = "Doubles your money (Max of $40)",
        color = { 0.96, 0.68, 0.14 },
    },
    foil = {
        id = "foil", name = "Foil Tag",
        description = "Next base edition shop Joker is free and Foil",
        color = { 0.32, 0.68, 1.00 },
    },
    holographic = {
        id = "holographic", name = "Holographic Tag",
        description = "Next base edition shop Joker is free and Holographic",
        color = { 0.96, 0.38, 0.56 },
    },
    polychrome = {
        id = "polychrome", name = "Polychrome Tag",
        description = "Next base edition shop Joker is free and Polychrome",
        color = { 0.96, 0.68, 0.24 },
    },
    coupon = {
        id = "coupon", name = "Coupon Tag",
        description = "Initial cards and booster packs in next shop are free",
        color = { 0.28, 0.78, 0.54 },
    },
    d6 = {
        id = "d6", name = "D6 Tag",
        description = "Rerolls in next shop start at $0",
        color = { 0.88, 0.36, 0.32 },
    },
    orbital = {
        id = "orbital", name = "Orbital Tag",
        description = "Upgrade a random poker hand by 3 levels",
        color = { 0.32, 0.58, 0.96 },
    },
    buffoon = {
        id = "buffoon", name = "Buffoon Tag",
        description = "Immediately gain a random Joker (if room)",
        color = { 0.68, 0.34, 0.92 },
    },
}

-- 8 Booster Pack Templates
data.PACK_TEMPLATES = {
    arcana_normal = {
        id = "arcana_normal", kind = "arcana", name = "Arcana Pack",
        description = "Choose 1 of up to 3 Tarot cards to be used immediately",
        cost = 4, choices = 3, picks = 1, weight = 4,
        color = { 0.58, 0.30, 0.78 },
    },
    arcana_jumbo = {
        id = "arcana_jumbo", kind = "arcana", name = "Jumbo Arcana Pack",
        description = "Choose 1 of up to 5 Tarot cards to be used immediately",
        cost = 6, choices = 5, picks = 1, weight = 2,
        color = { 0.66, 0.36, 0.88 },
    },
    celestial_normal = {
        id = "celestial_normal", kind = "celestial", name = "Celestial Pack",
        description = "Choose 1 of up to 3 Planet cards to be used immediately",
        cost = 4, choices = 3, picks = 1, weight = 4,
        color = { 0.20, 0.56, 0.86 },
    },
    celestial_mega = {
        id = "celestial_mega", kind = "celestial", name = "Mega Celestial Pack",
        description = "Choose 2 of up to 5 Planet cards to be used immediately",
        cost = 8, choices = 5, picks = 2, weight = 1.2,
        color = { 0.26, 0.66, 0.96 },
    },
    buffoon_normal = {
        id = "buffoon_normal", kind = "buffoon", name = "Buffoon Pack",
        description = "Choose 1 of up to 2 Joker cards",
        cost = 4, choices = 2, picks = 1, weight = 2.4,
        color = { 0.88, 0.36, 0.24 },
    },
    buffoon_mega = {
        id = "buffoon_mega", kind = "buffoon", name = "Mega Buffoon Pack",
        description = "Choose 2 of up to 4 Joker cards",
        cost = 8, choices = 4, picks = 2, weight = 0.8,
        color = { 0.96, 0.44, 0.28 },
    },
    standard_normal = {
        id = "standard_normal", kind = "standard", name = "Standard Pack",
        description = "Choose 1 of up to 3 Playing cards to add to your deck",
        cost = 4, choices = 3, picks = 1, weight = 3,
        color = { 0.82, 0.28, 0.32 },
    },
    spectral_normal = {
        id = "spectral_normal", kind = "spectral", name = "Spectral Pack",
        description = "Choose 1 of up to 2 Spectral cards to be used immediately",
        cost = 4, choices = 2, picks = 1, weight = 1.0,
        color = { 0.24, 0.72, 0.82 },
    },
}

data.PACK_IDS = {
    "arcana_normal", "arcana_jumbo", "celestial_normal", "celestial_mega",
    "buffoon_normal", "buffoon_mega", "standard_normal", "spectral_normal",
}

return data
