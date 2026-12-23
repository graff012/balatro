-- 61 Iconic Balatro Jokers definitions and helpers
local constants = require("src.engine.constants")

local jokers = {}

local function fmtMult(v)
    if v == math.floor(v) then
        return tostring(math.floor(v))
    end
    return string.format("%.2f", v):gsub("0+$", ""):gsub("%.$", "")
end

local function makeSuitJoker(id, name, suit, color, secondary)
    local suitLabel = constants.SUIT_LABELS[suit]
    return {
        id = id,
        name = name,
        rarity = "common",
        cost = 5,
        color = color,
        secondary = secondary,
        motif = suit,
        description = function()
            return "Played cards with " .. suitLabel .. " suit give +3 Mult when scored"
        end,
    }
end

jokers.JOKER_DEFS = {
    -- ===================== COMMON (36) =====================
    joker = {
        id = "joker", name = "Joker", rarity = "common", cost = 2,
        color = { 0.86, 0.24, 0.28 }, secondary = { 0.22, 0.44, 0.86 }, motif = "classic",
        description = function() return "+4 Mult" end,
    },
    greedy_joker = makeSuitJoker("greedy_joker", "Greedy Joker", "diamonds", { 0.94, 0.56, 0.18 }, { 0.48, 0.24, 0.08 }),
    lusty_joker = makeSuitJoker("lusty_joker", "Lusty Joker", "hearts", { 0.90, 0.24, 0.28 }, { 0.48, 0.10, 0.14 }),
    wrathful_joker = makeSuitJoker("wrathful_joker", "Wrathful Joker", "spades", { 0.24, 0.28, 0.42 }, { 0.12, 0.14, 0.22 }),
    gluttonous_joker = makeSuitJoker("gluttonous_joker", "Gluttonous Joker", "clubs", { 0.18, 0.48, 0.44 }, { 0.08, 0.24, 0.22 }),

    jolly_joker = {
        id = "jolly_joker", name = "Jolly Joker", rarity = "common", cost = 3,
        color = { 0.92, 0.36, 0.34 }, secondary = { 0.96, 0.82, 0.28 }, motif = "pair",
        description = function() return "+8 Mult if played hand contains a Pair" end,
    },
    zany_joker = {
        id = "zany_joker", name = "Zany Joker", rarity = "common", cost = 4,
        color = { 0.88, 0.28, 0.52 }, secondary = { 0.36, 0.78, 0.92 }, motif = "three",
        description = function() return "+12 Mult if played hand contains a Three of a Kind" end,
    },
    crazy_joker = {
        id = "crazy_joker", name = "Crazy Joker", rarity = "common", cost = 4,
        color = { 0.94, 0.54, 0.20 }, secondary = { 0.32, 0.22, 0.58 }, motif = "straight",
        description = function() return "+12 Mult if played hand contains a Straight" end,
    },
    droll_joker = {
        id = "droll_joker", name = "Droll Joker", rarity = "common", cost = 4,
        color = { 0.54, 0.32, 0.82 }, secondary = { 0.92, 0.38, 0.44 }, motif = "flush",
        description = function() return "+10 Mult if played hand contains a Flush" end,
    },
    sly_joker = {
        id = "sly_joker", name = "Sly Joker", rarity = "common", cost = 3,
        color = { 0.22, 0.56, 0.92 }, secondary = { 0.96, 0.78, 0.28 }, motif = "pair",
        description = function() return "+50 Chips if played hand contains a Pair" end,
    },
    wily_joker = {
        id = "wily_joker", name = "Wily Joker", rarity = "common", cost = 4,
        color = { 0.18, 0.68, 0.88 }, secondary = { 0.28, 0.26, 0.52 }, motif = "three",
        description = function() return "+100 Chips if played hand contains a Three of a Kind" end,
    },
    devious_joker = {
        id = "devious_joker", name = "Devious Joker", rarity = "common", cost = 4,
        color = { 0.28, 0.46, 0.88 }, secondary = { 0.86, 0.36, 0.32 }, motif = "straight",
        description = function() return "+100 Chips if played hand contains a Straight" end,
    },
    crafty_joker = {
        id = "crafty_joker", name = "Crafty Joker", rarity = "common", cost = 4,
        color = { 0.20, 0.62, 0.74 }, secondary = { 0.94, 0.64, 0.22 }, motif = "flush",
        description = function() return "+80 Chips if played hand contains a Flush" end,
    },

    half_joker = {
        id = "half_joker", name = "Half Joker", rarity = "common", cost = 5,
        color = { 0.92, 0.32, 0.28 }, secondary = { 0.92, 0.88, 0.82 }, motif = "half",
        description = function() return "+20 Mult if played hand contains 3 or fewer cards" end,
    },
    banner = {
        id = "banner", name = "Banner", rarity = "common", cost = 5,
        color = { 0.24, 0.54, 0.82 }, secondary = { 0.92, 0.74, 0.26 }, motif = "banner",
        description = function(_, state)
            local d = state and state.discardsLeft or 0
            return "+30 Chips for each remaining discard (Currently +" .. tostring(d * 30) .. ")"
        end,
    },
    mystic_summit = {
        id = "mystic_summit", name = "Mystic Summit", rarity = "common", cost = 5,
        color = { 0.42, 0.34, 0.66 }, secondary = { 0.92, 0.58, 0.24 }, motif = "mountain",
        description = function() return "+15 Mult when 0 discards remaining" end,
    },
    misprint = {
        id = "misprint", name = "Misprint", rarity = "common", cost = 4,
        color = { 0.78, 0.28, 0.34 }, secondary = { 0.28, 0.72, 0.42 }, motif = "glitch",
        description = function() return "+0 to +23 Mult" end,
    },
    scary_face = {
        id = "scary_face", name = "Scary Face", rarity = "common", cost = 4,
        color = { 0.20, 0.22, 0.28 }, secondary = { 0.86, 0.22, 0.22 }, motif = "mask",
        description = function() return "Played face cards give +30 Chips when scored" end,
    },
    smiley_face = {
        id = "smiley_face", name = "Smiley Face", rarity = "common", cost = 4,
        color = { 0.96, 0.82, 0.22 }, secondary = { 0.22, 0.22, 0.26 }, motif = "smile",
        description = function() return "Played face cards give +5 Mult when scored" end,
    },
    even_steven = {
        id = "even_steven", name = "Even Steven", rarity = "common", cost = 4,
        color = { 0.84, 0.28, 0.36 }, secondary = { 0.94, 0.82, 0.36 }, motif = "even",
        description = function() return "Played cards with even rank (10, 8, 6, 4, 2) give +4 Mult" end,
    },
    odd_todd = {
        id = "odd_todd", name = "Odd Todd", rarity = "common", cost = 4,
        color = { 0.22, 0.56, 0.88 }, secondary = { 0.92, 0.88, 0.78 }, motif = "odd",
        description = function() return "Played cards with odd rank (A, 9, 7, 5, 3) give +31 Chips" end,
    },
    scholar = {
        id = "scholar", name = "Scholar", rarity = "common", cost = 4,
        color = { 0.34, 0.42, 0.72 }, secondary = { 0.92, 0.78, 0.36 }, motif = "ace",
        description = function() return "Played Aces give +20 Chips and +4 Mult when scored" end,
    },
    abstract_joker = {
        id = "abstract_joker", name = "Abstract Joker", rarity = "common", cost = 4,
        color = { 0.88, 0.34, 0.42 }, secondary = { 0.24, 0.62, 0.84 }, motif = "abstract",
        description = function(_, state)
            local count = (state and state.jokers) and #state.jokers or 0
            return "+3 Mult for each Joker card (Currently +" .. tostring(count * 3) .. ")"
        end,
    },
    gros_michel = {
        id = "gros_michel", name = "Gros Michel", rarity = "common", cost = 5,
        color = { 0.96, 0.86, 0.28 }, secondary = { 0.56, 0.40, 0.14 }, motif = "banana",
        description = function() return "+15 Mult; 1 in 6 chance destroyed at end of round" end,
    },
    cavendish = {
        id = "cavendish", name = "Cavendish", rarity = "common", cost = 4,
        requiresExtinctGrosMichel = true,
        color = { 0.98, 0.84, 0.18 }, secondary = { 0.38, 0.68, 0.22 }, motif = "banana",
        description = function() return "X3 Mult; 1 in 1000 chance destroyed at end of round" end,
    },
    green_joker = {
        id = "green_joker", name = "Green Joker", rarity = "common", cost = 4,
        color = { 0.22, 0.72, 0.38 }, secondary = { 0.10, 0.36, 0.18 }, motif = "classic",
        description = function(inst)
            local m = (inst and inst.state and inst.state.mult) or 0
            return "+1 Mult per hand played, -1 Mult per discard (Currently +" .. tostring(m) .. ")"
        end,
    },
    runner = {
        id = "runner", name = "Runner", rarity = "common", cost = 5,
        color = { 0.28, 0.64, 0.92 }, secondary = { 0.94, 0.56, 0.22 }, motif = "runner",
        description = function(inst)
            local c = (inst and inst.state and inst.state.chips) or 0
            return "Gains +15 Chips if played hand contains a Straight (Currently +" .. tostring(c) .. ")"
        end,
    },
    ice_cream = {
        id = "ice_cream", name = "Ice Cream", rarity = "common", cost = 5,
        color = { 0.98, 0.74, 0.80 }, secondary = { 0.52, 0.78, 0.96 }, motif = "cone",
        description = function(inst)
            local c = (inst and inst.state and inst.state.chips) or 100
            return "+" .. tostring(c) .. " Chips; -5 Chips for every hand played"
        end,
    },
    blue_joker = {
        id = "blue_joker", name = "Blue Joker", rarity = "common", cost = 5,
        color = { 0.18, 0.48, 0.90 }, secondary = { 0.78, 0.88, 0.98 }, motif = "deck",
        description = function(_, state)
            local n = (state and state.drawPile) and #state.drawPile or 0
            return "+2 Chips for each remaining card in deck (Currently +" .. tostring(n * 2) .. ")"
        end,
    },
    splash = {
        id = "splash", name = "Splash", rarity = "common", cost = 3,
        splash = true,
        color = { 0.24, 0.68, 0.96 }, secondary = { 0.88, 0.96, 1.00 }, motif = "wave",
        description = function() return "Every played card counts in scoring" end,
    },
    golden_joker = {
        id = "golden_joker", name = "Golden Joker", rarity = "common", cost = 6,
        color = { 0.96, 0.76, 0.16 }, secondary = { 0.66, 0.44, 0.06 }, motif = "coin",
        description = function() return "Earn $4 at end of round" end,
    },
    egg = {
        id = "egg", name = "Egg", rarity = "common", cost = 4,
        color = { 0.96, 0.94, 0.86 }, secondary = { 0.82, 0.72, 0.52 }, motif = "egg",
        description = function(inst)
            local sv = (inst and inst.sellValue) or 2
            return "Gains $3 of sell value at end of round (Sell: $" .. tostring(sv) .. ")"
        end,
    },
    swashbuckler = {
        id = "swashbuckler", name = "Swashbuckler", rarity = "common", cost = 4,
        color = { 0.76, 0.24, 0.24 }, secondary = { 0.94, 0.76, 0.26 }, motif = "sword",
        description = function(inst, state)
            local total = 0
            if state and state.jokers then
                for _, j in ipairs(state.jokers) do
                    if not inst or j.id ~= inst.id then
                        total = total + (j.sellValue or 0)
                    end
                end
            end
            return "Adds the sell value of all other owned Jokers to Mult (Currently +" .. tostring(total) .. ")"
        end,
    },
    photograph = {
        id = "photograph", name = "Photograph", rarity = "common", cost = 5,
        color = { 0.92, 0.86, 0.76 }, secondary = { 0.34, 0.28, 0.26 }, motif = "photo",
        description = function() return "First played face card gives X2 Mult when scored" end,
    },
    hanging_chad = {
        id = "hanging_chad", name = "Hanging Chad", rarity = "common", cost = 4,
        color = { 0.88, 0.84, 0.72 }, secondary = { 0.36, 0.42, 0.56 }, motif = "ticket",
        description = function() return "Retrigger first played card used in scoring 2 additional times" end,
    },
    raised_fist = {
        id = "raised_fist", name = "Raised Fist", rarity = "common", cost = 5,
        color = { 0.86, 0.34, 0.28 }, secondary = { 0.96, 0.82, 0.66 }, motif = "fist",
        description = function() return "Adds double the rank of lowest ranked card held in hand to Mult" end,
    },

    -- ===================== UNCOMMON (15) =====================
    fibonacci = {
        id = "fibonacci", name = "Fibonacci", rarity = "uncommon", cost = 8,
        color = { 0.88, 0.64, 0.24 }, secondary = { 0.22, 0.46, 0.62 }, motif = "spiral",
        description = function() return "Each played Ace, 2, 3, 5, or 8 gives +8 Mult when scored" end,
    },
    bull = {
        id = "bull", name = "Bull", rarity = "uncommon", cost = 6,
        color = { 0.42, 0.28, 0.22 }, secondary = { 0.92, 0.72, 0.24 }, motif = "bull",
        description = function(_, state)
            local m = math.max(0, state and state.money or 0)
            return "+2 Chips for each $1 you have (Currently +" .. tostring(m * 2) .. ")"
        end,
    },
    bootstraps = {
        id = "bootstraps", name = "Bootstraps", rarity = "uncommon", cost = 7,
        color = { 0.58, 0.34, 0.22 }, secondary = { 0.94, 0.76, 0.22 }, motif = "boot",
        description = function(_, state)
            local m = math.max(0, state and state.money or 0)
            local bonus = math.floor(m / 5) * 2
            return "+2 Mult for every $5 you have (Currently +" .. tostring(bonus) .. ")"
        end,
    },
    constellation = {
        id = "constellation", name = "Constellation", rarity = "uncommon", cost = 6,
        color = { 0.16, 0.22, 0.44 }, secondary = { 0.94, 0.86, 0.44 }, motif = "stars",
        description = function(inst)
            local xm = (inst and inst.state and inst.state.xmult) or 1
            return "Gains X0.1 Mult every time a Planet card is used (Currently X" .. fmtMult(xm) .. ")"
        end,
    },
    card_sharp = {
        id = "card_sharp", name = "Card Sharp", rarity = "uncommon", cost = 6,
        color = { 0.26, 0.28, 0.34 }, secondary = { 0.92, 0.26, 0.32 }, motif = "sharp",
        description = function() return "X3 Mult if played poker hand has already been played this round" end,
    },
    acrobat = {
        id = "acrobat", name = "Acrobat", rarity = "uncommon", cost = 6,
        color = { 0.68, 0.26, 0.56 }, secondary = { 0.96, 0.74, 0.28 }, motif = "star",
        description = function() return "X3 Mult on final hand of round" end,
    },
    blackboard = {
        id = "blackboard", name = "Blackboard", rarity = "uncommon", cost = 6,
        color = { 0.16, 0.20, 0.22 }, secondary = { 0.86, 0.88, 0.90 }, motif = "board",
        description = function() return "X3 Mult if all cards held in hand are Spades or Clubs" end,
    },
    sock_and_buskin = {
        id = "sock_and_buskin", name = "Sock and Buskin", rarity = "uncommon", cost = 6,
        color = { 0.22, 0.22, 0.26 }, secondary = { 0.94, 0.92, 0.86 }, motif = "mask",
        description = function() return "Retrigger all played face cards" end,
    },
    mime = {
        id = "mime", name = "Mime", rarity = "uncommon", cost = 5,
        color = { 0.90, 0.90, 0.92 }, secondary = { 0.20, 0.22, 0.28 }, motif = "mime",
        description = function() return "Retrigger all card held in hand abilities" end,
    },
    four_fingers = {
        id = "four_fingers", name = "Four Fingers", rarity = "uncommon", cost = 7,
        fourFingers = true,
        color = { 0.88, 0.62, 0.44 }, secondary = { 0.34, 0.28, 0.46 }, motif = "hand",
        description = function() return "All Flushes and Straights can be made with 4 cards" end,
    },
    shortcut = {
        id = "shortcut", name = "Shortcut", rarity = "uncommon", cost = 7,
        shortcut = true,
        color = { 0.34, 0.72, 0.56 }, secondary = { 0.94, 0.72, 0.28 }, motif = "road",
        description = function() return "Allows Straights to be made with gaps of 1 rank" end,
    },
    smeared_joker = {
        id = "smeared_joker", name = "Smeared Joker", rarity = "uncommon", cost = 7,
        smeared = true,
        color = { 0.88, 0.28, 0.32 }, secondary = { 0.22, 0.30, 0.42 }, motif = "smear",
        description = function() return "Hearts & Diamonds count as same suit; Spades & Clubs too" end,
    },
    pareidolia = {
        id = "pareidolia", name = "Pareidolia", rarity = "uncommon", cost = 5,
        pareidolia = true,
        color = { 0.36, 0.38, 0.44 }, secondary = { 0.92, 0.78, 0.36 }, motif = "face",
        description = function() return "All cards are considered face cards" end,
    },
    steel_joker = {
        id = "steel_joker", name = "Steel Joker", rarity = "uncommon", cost = 7,
        color = { 0.56, 0.64, 0.74 }, secondary = { 0.28, 0.34, 0.42 }, motif = "steel",
        description = function(_, state)
            local count = 0
            if state and state.fullDeck then
                for _, c in ipairs(state.fullDeck) do
                    if c.enhancement == "steel" then count = count + 1 end
                end
            end
            return "Gives X0.2 Mult for each Steel Card in deck (Currently X" .. fmtMult(1 + count * 0.2) .. ")"
        end,
    },
    hologram = {
        id = "hologram", name = "Hologram", rarity = "uncommon", cost = 7,
        color = { 0.28, 0.84, 0.98 }, secondary = { 0.24, 0.34, 0.88 }, motif = "holo",
        description = function(inst)
            local xm = (inst and inst.state and inst.state.xmult) or 1
            return "Gains X0.25 Mult per card added to deck (Currently X" .. fmtMult(xm) .. ")"
        end,
    },

    -- ===================== RARE (9) =====================
    baron = {
        id = "baron", name = "Baron", rarity = "rare", cost = 8,
        color = { 0.76, 0.22, 0.28 }, secondary = { 0.96, 0.78, 0.22 }, motif = "crown",
        description = function() return "Each King held in hand gives X1.5 Mult" end,
    },
    the_duo = {
        id = "the_duo", name = "The Duo", rarity = "rare", cost = 8,
        color = { 0.92, 0.38, 0.34 }, secondary = { 0.32, 0.68, 0.96 }, motif = "pair",
        description = function() return "X2 Mult if played hand contains a Pair" end,
    },
    the_trio = {
        id = "the_trio", name = "The Trio", rarity = "rare", cost = 8,
        color = { 0.94, 0.56, 0.22 }, secondary = { 0.88, 0.28, 0.52 }, motif = "three",
        description = function() return "X3 Mult if played hand contains a Three of a Kind" end,
    },
    the_family = {
        id = "the_family", name = "The Family", rarity = "rare", cost = 8,
        color = { 0.86, 0.24, 0.32 }, secondary = { 0.94, 0.82, 0.36 }, motif = "four",
        description = function() return "X4 Mult if played hand contains a Four of a Kind" end,
    },
    the_tribe = {
        id = "the_tribe", name = "The Tribe", rarity = "rare", cost = 8,
        color = { 0.26, 0.52, 0.88 }, secondary = { 0.92, 0.36, 0.32 }, motif = "flush",
        description = function() return "X2 Mult if played hand contains a Flush" end,
    },
    baseball_card = {
        id = "baseball_card", name = "Baseball Card", rarity = "rare", cost = 8,
        color = { 0.84, 0.26, 0.24 }, secondary = { 0.94, 0.90, 0.82 }, motif = "card",
        description = function() return "Uncommon Jokers each give X1.5 Mult" end,
    },
    blueprint = {
        id = "blueprint", name = "Blueprint", rarity = "rare", cost = 10,
        color = { 0.14, 0.44, 0.88 }, secondary = { 0.88, 0.94, 1.00 }, motif = "blueprint",
        description = function() return "Copies ability of Joker to the right" end,
    },
    brainstorm = {
        id = "brainstorm", name = "Brainstorm", rarity = "rare", cost = 10,
        color = { 0.92, 0.88, 0.80 }, secondary = { 0.84, 0.28, 0.28 }, motif = "brain",
        description = function() return "Copies ability of leftmost Joker" end,
    },
    dna = {
        id = "dna", name = "DNA", rarity = "rare", cost = 8,
        color = { 0.24, 0.78, 0.72 }, secondary = { 0.88, 0.36, 0.62 }, motif = "dna",
        description = function() return "If first hand has 1 card, add a copy to deck and draw it" end,
    },

    -- ===================== LEGENDARY (1) =====================
    triboulet = {
        id = "triboulet", name = "Triboulet", rarity = "legendary", cost = 20,
        color = { 0.56, 0.22, 0.88 }, secondary = { 0.98, 0.80, 0.24 }, motif = "crown",
        description = function() return "Played Kings and Queens each give X2 Mult when scored" end,
    },
}

jokers.JOKER_IDS = {
    -- Common
    "joker", "greedy_joker", "lusty_joker", "wrathful_joker", "gluttonous_joker",
    "jolly_joker", "zany_joker", "crazy_joker", "droll_joker",
    "sly_joker", "wily_joker", "devious_joker", "crafty_joker",
    "half_joker", "banner", "mystic_summit", "misprint",
    "scary_face", "smiley_face", "even_steven", "odd_todd", "scholar",
    "abstract_joker", "gros_michel", "cavendish", "green_joker", "runner",
    "ice_cream", "blue_joker", "splash", "golden_joker", "egg",
    "swashbuckler", "photograph", "hanging_chad", "raised_fist",
    -- Uncommon
    "fibonacci", "bull", "bootstraps", "constellation", "card_sharp",
    "acrobat", "blackboard", "sock_and_buskin", "mime", "four_fingers",
    "shortcut", "smeared_joker", "pareidolia", "steel_joker", "hologram",
    -- Rare
    "baron", "the_duo", "the_trio", "the_family", "the_tribe",
    "baseball_card", "blueprint", "brainstorm", "dna",
    -- Legendary
    "triboulet",
}

function jokers.createInitialState(defId)
    if defId == "green_joker" then
        return { mult = 0 }
    elseif defId == "runner" then
        return { chips = 0 }
    elseif defId == "ice_cream" then
        return { chips = 100 }
    elseif defId == "constellation" then
        return { xmult = 1 }
    elseif defId == "hologram" then
        return { xmult = 1 }
    end
    return {}
end

local HAND_CONTAINS = {
    pair = {
        pair = true, two_pair = true, three_of_a_kind = true,
        full_house = true, four_of_a_kind = true, five_of_a_kind = true,
        flush_house = true, flush_five = true,
    },
    two_pair = {
        two_pair = true, full_house = true, flush_house = true,
    },
    three_of_a_kind = {
        three_of_a_kind = true, full_house = true, four_of_a_kind = true,
        five_of_a_kind = true, flush_house = true, flush_five = true,
    },
    four_of_a_kind = {
        four_of_a_kind = true, five_of_a_kind = true, flush_five = true,
    },
    straight = {
        straight = true, straight_flush = true,
    },
    flush = {
        flush = true, straight_flush = true, flush_house = true, flush_five = true,
    },
}

function jokers.handContains(handType, kind)
    if handType == kind then
        return true
    end
    local tbl = HAND_CONTAINS[kind]
    return tbl ~= nil and tbl[handType] == true
end

local SUIT_FOR_JOKER = {
    greedy_joker     = "diamonds",
    lusty_joker      = "hearts",
    wrathful_joker   = "spades",
    gluttonous_joker = "clubs",
}

function jokers.suitForJoker(defId)
    return SUIT_FOR_JOKER[defId]
end

return jokers
