-- Interactive Mythic Trials Learning Path & Procedural Vector Mentors
local CardRenderer = require("src.gfx.card_renderer")
local UI = require("src.gfx.ui_widgets")
local Synth = require("src.audio.synth")
local stateMod = require("src.engine.state")
local jokersMod = require("src.engine.jokers")

local Tutorial = {}

local VW = 1280
local VH = 720

local math_sin = math.sin
local math_cos = math.cos
local math_pi = math.pi
local math_min = math.min
local math_max = math.max
local math_floor = math.floor

-- ===================== CREATURE METADATA =====================
Tutorial.CREATURES = {
    imp = {
        name = "Jimbo",
        fullName = "Jimbo the Trickster Imp",
        color = { 0.94, 0.25, 0.28, 1 },
        accent = { 0.98, 0.80, 0.16, 1 },
        tip = "Chips × Mult",
        phase = 0.0,
    },
    kitsune = {
        name = "Sora",
        fullName = "Sora the Kitsune",
        color = { 0.98, 0.56, 0.16, 1 },
        accent = { 0.28, 0.92, 0.96, 1 },
        tip = "Discard to Hunt Combos",
        phase = 1.3,
    },
    dragon = {
        name = "Bramble",
        fullName = "Bramble the Hoard Wyrm",
        color = { 0.22, 0.78, 0.48, 1 },
        accent = { 0.98, 0.80, 0.14, 1 },
        tip = "Save $25 for +$5 Interest",
        phase = 2.4,
    },
    owl = {
        name = "Vesper",
        fullName = "Vesper the Astral Owl",
        color = { 0.34, 0.36, 0.86, 1 },
        accent = { 0.98, 0.84, 0.26, 1 },
        tip = "Drag +Mult Left of ×Mult",
        phase = 3.7,
    },
    sphinx = {
        name = "Kronos",
        fullName = "Kronos the Sphinx",
        color = { 0.62, 0.34, 0.88, 1 },
        accent = { 0.24, 0.90, 0.98, 1 },
        tip = "Skip Tags & Boss Rules",
        phase = 5.0,
    },
}

Tutorial.CREATURE_ORDER = { "imp", "kitsune", "dragon", "owl", "sphinx" }

-- ===================== 11-STEP INTERACTIVE QUEST =====================
Tutorial.STEPS = {
    -- Trial 1: Jimbo the Imp — Blinds & Scoring
    {
        id = "welcome_blind",
        trial = 1,
        creature = "imp",
        mentorName = "Jimbo the Imp",
        title = "Trial 1: The Goal (8 Stages)",
        text = "Welcome! Balatro is a solo score-building game across 8 stages (Antes). Each stage has 3 Blinds (Small, Big, Boss) — beat the target score before running out of Hands!",
        formula = "Goal: Beat 300 pts in 4 Hands (Clear 8 Antes to win!)",
        objective = "Click SELECT on the Small Blind",
        spotlight = { x = 326, y = 234, w = 254, h = 62 },
        bubblePos = "bottom",
        waitFor = "blind_select",
        pitch = 1.15,
    },
    {
        id = "explain_select",
        trial = 1,
        creature = "imp",
        mentorName = "Jimbo the Imp",
        title = "Trial 1: Build a Poker Hand",
        text = "Pick 1-5 cards that match: a Pair (2 same rank like K+K), Two Pair, Straight (5 in a row), or Flush (5 same suit). Only scoring cards add chips! Press Tab anytime for pictures.",
        formula = "Card Chips: 2-10 = number  |  J/Q/K = 10  |  Ace = 11",
        objective = "Select 2 to 5 cards from your hand",
        spotlight = { x = 340, y = 414, w = 770, h = 180 },
        bubblePos = "top",
        waitFor = "select_cards",
        pitch = 1.24,
    },
    {
        id = "explain_score",
        trial = 1,
        creature = "imp",
        mentorName = "Jimbo the Imp",
        title = "Trial 1: Blue CHIPS × Red MULT",
        text = "Every hand scores CHIPS (blue) × MULT (red)! Example: Pair of Kings = 10 base + 10 + 10 = 30 Chips × 2 Mult = 60 pts. A 5-card Flush can hit 280+ in one play!",
        formula = "Pair of Kings: (10 + 10 + 10) × 2 = 60 pts",
        objective = "Click Play Hand (or press Space)",
        spotlight = { x = 360, y = 612, w = 232, h = 80 },
        extraSpotlight = { x = 22, y = 264, w = 244, h = 148 },
        bubblePos = "top",
        waitFor = "play_hand",
        pitch = 1.32,
    },

    -- Trial 2: Sora the Kitsune — Sorting & Discarding
    {
        id = "kitsune_discard",
        trial = 2,
        creature = "kitsune",
        mentorName = "Sora the Kitsune",
        title = "Trial 2: Hunt Flushes with Discard",
        text = "Beginner Secret: Go for Flushes early! Click Suit (S) to group suits. If you have 3-4 cards of one suit, select the other cards and click Discard (D) to draw fresh ones!",
        formula = "5 Same Suit = Flush (35 Chips × 4 Mult + card values!)",
        objective = "Select 1-5 cards and click Discard",
        spotlight = { x = 598, y = 612, w = 456, h = 80 },
        bubblePos = "top",
        waitFor = "discard",
        pitch = 1.08,
    },
    {
        id = "kitsune_finish",
        trial = 2,
        creature = "kitsune",
        mentorName = "Sora the Kitsune",
        title = "Trial 2: Beat the Target",
        text = "Swift as foxfire! Keep playing Pairs, Two Pairs, Straights, or Flushes until your Round Score reaches 300 before your Hands hit 0.",
        formula = "Tip: Press Tab -> Mythic Guide to see all poker hands",
        objective = "Beat the Small Blind target score",
        spotlight = { x = 22, y = 172, w = 244, h = 88 },
        bubblePos = "top",
        waitFor = "cashout",
        pitch = 1.16,
    },

    -- Trial 3: Bramble the Hoard Wyrm — Gold & Interest
    {
        id = "dragon_cashout",
        trial = 3,
        creature = "dragon",
        mentorName = "Bramble the Hoard Wyrm",
        title = "Trial 3: Dragon's Hoard ($25 Rule)",
        text = "Victory! Every $5 in your pocket pays +$1 FREE interest after every round (up to +$5 at $25). Building your bankroll early lets you buy way more Jokers later!",
        formula = "Hold $25 = +$5 FREE interest after every round!",
        objective = "Click CASH OUT to claim your gold",
        spotlight = { x = 566, y = 218, w = 422, h = 76 },
        bubblePos = "bottom",
        waitFor = "cashout_collect",
        pitch = 0.86,
    },

    -- Trial 4: Vesper the Astral Owl — Shop, Jokers & Order of Power
    {
        id = "owl_shop",
        trial = 4,
        creature = "owl",
        mentorName = "Vesper the Astral Owl",
        title = "Trial 4: How You Reach 50,000+",
        text = "Normal hands score ~200, but Ante 8 needs 50,000+! Shop upgrades make scores explode: Jokers (top bar), Planets (level up hands), Tarots (upgrade deck cards).",
        formula = "Best Team: 1 +Chips  +  1-2 +Mult  +  1-2 ×Mult Jokers",
        objective = "Click BUY on a Joker in the shop",
        spotlight = { x = 534, y = 234, w = 720, h = 234 },
        bubblePos = "bottom",
        waitFor = "buy_joker",
        pitch = 0.94,
    },
    {
        id = "owl_order",
        trial = 4,
        creature = "owl",
        mentorName = "Vesper the Astral Owl",
        title = "Trial 4: Drag Jokers Left -> Right!",
        text = "Jokers trigger LEFT to RIGHT! Always drag +Mult Jokers to the LEFT and ×Mult Jokers to the RIGHT so multiplication multiplies the bigger number!",
        formula = "RIGHT: (4+15)×3 = 57   vs   WRONG: (4×3)+15 = 27",
        objective = "Check out your 2 Jokers, then click NEXT",
        spotlight = { x = 286, y = 10, w = 654, h = 152 },
        bubblePos = "bottom",
        waitFor = "next",
        pitch = 1.02,
    },
    {
        id = "owl_leave",
        trial = 4,
        creature = "owl",
        mentorName = "Vesper the Astral Owl",
        title = "Trial 4: Planets, Tarots & Packs",
        text = "Planets permanently buff a hand (Jupiter buffs Flush), Tarots change suits or add Glass (×2) / Mult (+4), and Vouchers give permanent perks. Click Next Round when ready!",
        formula = "Try dragging your 2 Jokers up top before leaving!",
        objective = "Click Next Round to continue",
        spotlight = { x = 298, y = 232, w = 226, h = 104 },
        bubblePos = "bottom",
        waitFor = "leave_shop",
        pitch = 0.98,
    },

    -- Trial 5: Kronos the Sphinx — Bosses, Tags & Graduation
    {
        id = "sphinx_mastery",
        trial = 5,
        creature = "sphinx",
        mentorName = "Kronos the Sphinx",
        title = "Trial 5: Tags & Boss Twists",
        text = "Two final secrets: Skip Small or Big Blinds to grab mythic Tags, while Boss Blinds twist the rules (like debuffing a suit or forcing 5 cards). Press Tab anytime for the Guide!",
        formula = "Tab -> Mythic Guide shows hand pictures & rules",
        objective = "Read Kronos's wisdom, then click NEXT",
        spotlight = { x = 620, y = 178, w = 636, h = 516 },
        bubblePos = "left",
        waitFor = "next",
        pitch = 0.78,
    },
    {
        id = "graduate",
        trial = 5,
        creature = "sphinx",
        mentorName = "Kronos the Sphinx",
        title = "MYTHIC INITIATE!",
        text = "You conquered all 5 Trials! Remember: hunt Flushes early, save $25 for free interest, and stack +Chips -> +Mult -> ×Mult Jokers left-to-right to crush Ante 8!",
        formula = "Keep playing this run with your starter gold & Jokers!",
        objective = "Click ONWARD! to claim your crest",
        spotlight = nil,
        bubblePos = "center",
        waitFor = "finish",
        pitch = 1.0,
    },
}

-- ===================== POKER HAND EXAMPLES FOR MYTHIC GUIDE =====================
Tutorial.HAND_EXAMPLES = {
    {
        name = "Pair",
        desc = "2 cards of same rank",
        cards = {
            { suit = "hearts", rank = 9 },
            { suit = "spades", rank = 9 },
        },
        chips = 10, mult = 2,
    },
    {
        name = "Two Pair",
        desc = "2 different pairs",
        cards = {
            { suit = "hearts",   rank = 12 },
            { suit = "clubs",    rank = 12 },
            { suit = "diamonds", rank = 6 },
            { suit = "spades",   rank = 6 },
        },
        chips = 20, mult = 2,
    },
    {
        name = "Three of a Kind",
        desc = "3 cards of same rank",
        cards = {
            { suit = "hearts",   rank = 7 },
            { suit = "diamonds", rank = 7 },
            { suit = "spades",   rank = 7 },
        },
        chips = 30, mult = 3,
    },
    {
        name = "Straight",
        desc = "5 consecutive ranks",
        cards = {
            { suit = "hearts",   rank = 5 },
            { suit = "clubs",    rank = 6 },
            { suit = "diamonds", rank = 7 },
            { suit = "spades",   rank = 8 },
            { suit = "hearts",   rank = 9 },
        },
        chips = 30, mult = 4,
    },
    {
        name = "Flush",
        desc = "5 cards of same suit",
        cards = {
            { suit = "hearts", rank = 2 },
            { suit = "hearts", rank = 5 },
            { suit = "hearts", rank = 8 },
            { suit = "hearts", rank = 11 },
            { suit = "hearts", rank = 14 },
        },
        chips = 35, mult = 4,
    },
    {
        name = "Full House",
        desc = "3 of a kind + a Pair",
        cards = {
            { suit = "spades",   rank = 13 },
            { suit = "hearts",   rank = 13 },
            { suit = "diamonds", rank = 13 },
            { suit = "clubs",    rank = 4 },
            { suit = "hearts",   rank = 4 },
        },
        chips = 40, mult = 4,
    },
    {
        name = "Four of a Kind",
        desc = "4 cards of same rank",
        cards = {
            { suit = "spades",   rank = 14 },
            { suit = "hearts",   rank = 14 },
            { suit = "diamonds", rank = 14 },
            { suit = "clubs",    rank = 14 },
        },
        chips = 60, mult = 7,
    },
}

-- ===================== HELPERS =====================
local function isBlinking(time, phase)
    local cycle = ((time or 0) + (phase or 0) * 0.73) % 3.8
    return cycle > 3.62
end

local function drawSparkle(lg, cx, cy, r, col, alpha)
    lg.setColor(col[1], col[2], col[3], alpha or 0.9)
    -- Two strictly convex thin diamonds forming a 4-point star
    lg.polygon("fill", cx, cy - r, cx + r * 0.24, cy, cx, cy + r, cx - r * 0.24, cy)
    lg.polygon("fill", cx - r, cy, cx, cy + r * 0.24, cx + r, cy, cx, cy - r * 0.24)
end

local function drawEyePair(lg, cx, eyeY, spread, eyeR, irisCol, blink, pupilDx, pupilDy)
    pupilDx = pupilDx or 0
    pupilDy = pupilDy or 0
    for side = -1, 1, 2 do
        local ex = cx + side * spread
        if blink then
            lg.setLineWidth(math_max(2, eyeR * 0.42))
            lg.setColor(0.12, 0.08, 0.14, 1)
            lg.line(ex - eyeR * 0.85, eyeY, ex + eyeR * 0.85, eyeY)
        else
            lg.setColor(0.99, 0.98, 0.95, 1)
            lg.circle("fill", ex, eyeY, eyeR)
            lg.setColor(irisCol[1], irisCol[2], irisCol[3], 1)
            lg.circle("fill", ex + pupilDx, eyeY + pupilDy, eyeR * 0.56)
            lg.setColor(0.08, 0.06, 0.12, 1)
            lg.circle("fill", ex + pupilDx, eyeY + pupilDy, eyeR * 0.30)
            lg.setColor(1, 1, 1, 0.95)
            lg.circle("fill", ex - eyeR * 0.24 + pupilDx * 0.4, eyeY - eyeR * 0.26 + pupilDy * 0.4, math_max(1.2, eyeR * 0.22))
        end
    end
end

-- ===================== 5 PROCEDURAL VECTOR MYTHIC MENTORS =====================
function Tutorial.drawCreature(creatureId, cx, cy, size, time)
    if not (love and love.graphics) then return end
    local lg = love.graphics
    local pr, pg, pb, pa = lg.getColor()
    local prevLw = lg.getLineWidth()

    local s = size or 72
    local t = time or 0
    local info = Tutorial.CREATURES[creatureId] or Tutorial.CREATURES.imp
    local bob = math_sin(t * 2.8 + info.phase) * (s * 0.045)
    local blink = isBlinking(t, info.phase)
    local r = s * 0.48

    lg.push()
    lg.translate(cx, cy + bob)

    -- Soft ambient aura halo behind creature
    lg.setColor(info.color[1], info.color[2], info.color[3], 0.18 + 0.06 * math_sin(t * 3.2))
    lg.circle("fill", 0, 0, r * 1.18)
    lg.setColor(info.accent[1], info.accent[2], info.accent[3], 0.12)
    lg.circle("fill", 0, 0, r * 0.96)

    if creatureId == "imp" then
        -- Jimbo the Trickster Imp: crimson/gold jester imp with twin curved horns & jester bells
        local hornWag = math_sin(t * 3.5) * r * 0.05
        -- Left & right jester horn hats (strictly convex quads/tris)
        lg.setColor(0.88, 0.16, 0.22, 1)
        lg.polygon("fill", -r * 0.48, -r * 0.34, -r * 0.90, -r * 0.88 + hornWag, -r * 0.10, -r * 0.56)
        lg.setColor(0.16, 0.36, 0.84, 1)
        lg.polygon("fill", r * 0.48, -r * 0.34, r * 0.90, -r * 0.88 - hornWag, r * 0.10, -r * 0.56)
        -- Tiny curved imp horn nubs
        lg.setColor(0.98, 0.82, 0.28, 1)
        lg.polygon("fill", -r * 0.32, -r * 0.54, -r * 0.46, -r * 0.94, -r * 0.18, -r * 0.62)
        lg.polygon("fill", r * 0.32, -r * 0.54, r * 0.46, -r * 0.94, r * 0.18, -r * 0.62)
        -- Jester golden bells on hat tips
        lg.setColor(0.98, 0.80, 0.14, 1)
        lg.circle("fill", -r * 0.92, -r * 0.86 + hornWag, r * 0.16)
        lg.circle("fill", r * 0.92, -r * 0.86 - hornWag, r * 0.16)
        lg.setColor(1, 0.97, 0.72, 0.9)
        lg.circle("fill", -r * 0.96, -r * 0.90 + hornWag, r * 0.05)
        lg.circle("fill", r * 0.88, -r * 0.90 - hornWag, r * 0.05)

        -- Jester collar points (3 convex triangles)
        lg.setColor(0.98, 0.80, 0.16, 1)
        lg.polygon("fill", -r * 0.62, r * 0.48, -r * 0.36, r * 0.86, -r * 0.10, r * 0.48)
        lg.polygon("fill", -r * 0.24, r * 0.50, 0, r * 0.92, r * 0.24, r * 0.50)
        lg.polygon("fill", r * 0.10, r * 0.48, r * 0.36, r * 0.86, r * 0.62, r * 0.48)

        -- Face oval
        lg.setColor(0.96, 0.90, 0.82, 1)
        lg.ellipse("fill", 0, -r * 0.02, r * 0.62, r * 0.64)
        lg.setLineWidth(2)
        lg.setColor(0.54, 0.12, 0.16, 1)
        lg.ellipse("line", 0, -r * 0.02, r * 0.62, r * 0.64)

        -- Rosy cheeks + cheeky grin
        lg.setColor(0.95, 0.30, 0.34, 0.55)
        lg.circle("fill", -r * 0.34, r * 0.14, r * 0.12)
        lg.circle("fill", r * 0.34, r * 0.14, r * 0.12)

        drawEyePair(lg, 0, -r * 0.10, r * 0.24, r * 0.17, { 0.92, 0.24, 0.26 }, blink, math_sin(t * 1.9) * r * 0.03, 0)
        -- Cheeky grin
        lg.setLineWidth(math_max(2, r * 0.09))
        lg.setColor(0.24, 0.08, 0.12, 1)
        lg.arc("line", "open", 0, r * 0.12, r * 0.30, 0.2, math_pi - 0.2)
        -- Cute red diamond nose
        lg.setColor(0.92, 0.18, 0.24, 1)
        lg.polygon("fill", 0, r * 0.02, r * 0.09, r * 0.10, 0, r * 0.18, -r * 0.09, r * 0.10)

    elseif creatureId == "kitsune" then
        -- Sora the Kitsune: amber & cream fox spirit with swishing multi-tails fan & cyan foxfire
        local swish = math_sin(t * 2.6) * 0.08
        -- 5 convex fan tails behind body
        local angles = { -1.08, -0.58, 0.0, 0.58, 1.08 }
        for i, a in ipairs(angles) do
            lg.push()
            lg.translate(0, r * 0.34)
            lg.rotate(a + swish * (i % 2 == 0 and 1 or -0.7))
            lg.setColor(0.96, 0.52, 0.14, 1)
            lg.polygon("fill", 0, 0, -r * 0.20, -r * 0.62, 0, -r * 1.04, r * 0.20, -r * 0.62)
            lg.setColor(0.99, 0.95, 0.86, 1)
            lg.polygon("fill", 0, -r * 0.72, -r * 0.13, -r * 0.82, 0, -r * 1.04, r * 0.13, -r * 0.82)
            lg.pop()
        end

        -- Fox pointed ears
        lg.setColor(0.96, 0.52, 0.14, 1)
        lg.polygon("fill", -r * 0.56, -r * 0.18, -r * 0.68, -r * 0.92, -r * 0.14, -r * 0.46)
        lg.polygon("fill", r * 0.56, -r * 0.18, r * 0.68, -r * 0.92, r * 0.14, -r * 0.46)
        lg.setColor(0.99, 0.90, 0.78, 1)
        lg.polygon("fill", -r * 0.48, -r * 0.28, -r * 0.58, -r * 0.78, -r * 0.24, -r * 0.46)
        lg.polygon("fill", r * 0.48, -r * 0.28, r * 0.58, -r * 0.78, r * 0.24, -r * 0.46)

        -- Head & cream cheek fluff
        lg.setColor(0.98, 0.58, 0.18, 1)
        lg.ellipse("fill", 0, r * 0.08, r * 0.64, r * 0.56)
        lg.setColor(0.99, 0.95, 0.86, 1)
        lg.polygon("fill", -r * 0.64, r * 0.12, 0, r * 0.72, -r * 0.04, r * 0.18)
        lg.polygon("fill", r * 0.64, r * 0.12, 0, r * 0.72, r * 0.04, r * 0.18)
        lg.circle("fill", 0, r * 0.30, r * 0.28)

        -- Mystic forehead mark
        lg.setColor(0.24, 0.90, 0.96, 1)
        lg.polygon("fill", 0, -r * 0.34, r * 0.10, -r * 0.18, 0, -r * 0.04, -r * 0.10, -r * 0.18)

        drawEyePair(lg, 0, r * 0.00, r * 0.26, r * 0.15, { 0.18, 0.82, 0.92 }, blink)
        -- Tiny dark fox nose
        lg.setColor(0.18, 0.12, 0.14, 1)
        lg.polygon("fill", -r * 0.09, r * 0.28, r * 0.09, r * 0.28, 0, r * 0.39)

        -- Orbiting cyan/gold foxfire orb
        local orbA = t * 2.2
        local ox = math_cos(orbA) * r * 0.92
        local oy = -r * 0.36 + math_sin(orbA * 1.4) * r * 0.20
        lg.setColor(0.24, 0.92, 0.98, 0.38)
        lg.circle("fill", ox, oy, r * 0.24)
        lg.setColor(0.76, 0.99, 1.0, 1)
        lg.circle("fill", ox, oy, r * 0.13)
        lg.setColor(0.99, 0.88, 0.30, 0.95)
        lg.polygon("fill", ox - r * 0.09, oy - r * 0.02, ox + r * 0.09, oy - r * 0.02, ox, oy - r * 0.28)

    elseif creatureId == "dragon" then
        -- Bramble the Hoard Wyrm: emerald & gold baby dragon with tiny wings & gold coin
        local flap = math_sin(t * 5.2) * r * 0.16
        -- Tiny bat-like emerald wings
        lg.setColor(0.14, 0.54, 0.34, 1)
        lg.polygon("fill", -r * 0.42, r * 0.10, -r * 1.02, -r * 0.40 + flap, -r * 0.84, r * 0.32 + flap * 0.4)
        lg.polygon("fill", r * 0.42, r * 0.10, r * 1.02, -r * 0.40 + flap, r * 0.84, r * 0.32 + flap * 0.4)
        lg.setColor(0.32, 0.86, 0.56, 0.7)
        lg.polygon("fill", -r * 0.44, r * 0.10, -r * 0.86, -r * 0.24 + flap, -r * 0.72, r * 0.20 + flap * 0.4)
        lg.polygon("fill", r * 0.44, r * 0.10, r * 0.86, -r * 0.24 + flap, r * 0.72, r * 0.20 + flap * 0.4)

        -- Horn nubs
        lg.setColor(0.98, 0.80, 0.24, 1)
        lg.polygon("fill", -r * 0.42, -r * 0.46, -r * 0.56, -r * 0.92, -r * 0.18, -r * 0.58)
        lg.polygon("fill", r * 0.42, -r * 0.46, r * 0.56, -r * 0.92, r * 0.18, -r * 0.58)

        -- Chubby dragon head + gold belly crest
        lg.setColor(0.18, 0.72, 0.44, 1)
        lg.circle("fill", 0, -r * 0.04, r * 0.62)
        lg.setColor(0.28, 0.84, 0.54, 1)
        lg.ellipse("fill", 0, r * 0.22, r * 0.50, r * 0.38)
        lg.setColor(0.98, 0.84, 0.32, 1)
        lg.ellipse("fill", 0, r * 0.58, r * 0.38, r * 0.24)

        -- Nostril dots
        lg.setColor(0.08, 0.30, 0.18, 1)
        lg.circle("fill", -r * 0.18, r * 0.24, r * 0.07)
        lg.circle("fill", r * 0.18, r * 0.24, r * 0.07)

        drawEyePair(lg, 0, -r * 0.14, r * 0.26, r * 0.18, { 0.98, 0.76, 0.12 }, blink)

        -- Gleaming gold coin clutched at bottom
        local coinY = r * 0.64
        lg.setColor(0.76, 0.52, 0.04, 1)
        lg.circle("fill", 0, coinY + 2, r * 0.28)
        lg.setColor(0.98, 0.80, 0.14, 1)
        lg.circle("fill", 0, coinY, r * 0.28)
        lg.setColor(1.0, 0.96, 0.66, 0.95)
        lg.setLineWidth(1.5)
        lg.circle("line", 0, coinY, r * 0.20)
        lg.circle("fill", -r * 0.09, coinY - r * 0.10, r * 0.07)

        -- Rising tiny smoke puffs
        for p = 0, 1 do
            local pt = (t * 0.85 + p * 0.5) % 1
            local px = (p == 0 and -1 or 1) * (r * 0.58 + pt * r * 0.22)
            local py = r * 0.10 - pt * r * 0.78
            lg.setColor(0.92, 0.96, 0.94, (1 - pt) * 0.55)
            lg.circle("fill", px, py, r * (0.08 + pt * 0.12))
        end

    elseif creatureId == "owl" then
        -- Vesper the Astral Owl: deep indigo owl with crescent brow tufts & starry wings
        -- Feathered wings
        lg.setColor(0.20, 0.22, 0.58, 1)
        lg.polygon("fill", -r * 0.44, -r * 0.06, -r * 0.96, r * 0.28, -r * 0.56, r * 0.78, -r * 0.26, r * 0.42)
        lg.polygon("fill", r * 0.44, -r * 0.06, r * 0.96, r * 0.28, r * 0.56, r * 0.78, r * 0.26, r * 0.42)
        -- Star dots on wings
        drawSparkle(lg, -r * 0.66, r * 0.34, r * 0.10, { 0.99, 0.90, 0.42 }, 0.9)
        drawSparkle(lg, r * 0.66, r * 0.34, r * 0.10, { 0.99, 0.90, 0.42 }, 0.9)

        -- Body
        lg.setColor(0.26, 0.28, 0.72, 1)
        lg.ellipse("fill", 0, r * 0.08, r * 0.62, r * 0.72)
        -- Starry cream belly
        lg.setColor(0.86, 0.88, 0.98, 0.92)
        lg.ellipse("fill", 0, r * 0.42, r * 0.40, r * 0.32)

        -- Crescent-moon brow tufts
        lg.setColor(0.98, 0.84, 0.26, 1)
        lg.polygon("fill", -r * 0.18, -r * 0.34, -r * 0.82, -r * 0.84, -r * 0.46, -r * 0.12)
        lg.polygon("fill", r * 0.18, -r * 0.34, r * 0.82, -r * 0.84, r * 0.46, -r * 0.12)
        -- Floating golden crescent crown
        lg.setColor(0.98, 0.86, 0.32, 0.95)
        lg.circle("fill", 0, -r * 0.72, r * 0.16)
        lg.setColor(0.20, 0.22, 0.56, 1)
        lg.circle("fill", r * 0.06, -r * 0.74, r * 0.13)

        -- Big golden blinking eyes
        lg.setColor(0.16, 0.14, 0.42, 1)
        lg.circle("fill", -r * 0.24, -r * 0.08, r * 0.26)
        lg.circle("fill", r * 0.24, -r * 0.08, r * 0.26)
        drawEyePair(lg, 0, -r * 0.08, r * 0.24, r * 0.21, { 0.98, 0.78, 0.14 }, blink)

        -- Golden beak
        lg.setColor(0.98, 0.72, 0.16, 1)
        lg.polygon("fill", -r * 0.12, r * 0.08, r * 0.12, r * 0.08, 0, r * 0.30)

    else -- "sphinx"
        -- Kronos the Sphinx: regal violet & gold sphinx with pharaoh stripes, cyan third eye & halo
        -- Radiant halo ring
        lg.setLineWidth(math_max(2, r * 0.08))
        lg.setColor(0.98, 0.82, 0.22, 0.65 + 0.25 * math_sin(t * 2.8))
        lg.circle("line", 0, -r * 0.12, r * 0.96)
        for i = 0, 7 do
            local a = (i / 8) * math_pi * 2 + t * 0.5
            local sx = math_cos(a) * r * 0.96
            local sy = -r * 0.12 + math_sin(a) * r * 0.96
            lg.setColor(0.24, 0.92, 0.98, 0.9)
            lg.circle("fill", sx, sy, r * 0.07)
        end

        -- Pharaoh nemes headdress side flaps (convex quads)
        lg.setColor(0.42, 0.20, 0.68, 1)
        lg.polygon("fill", -r * 0.50, -r * 0.58, r * 0.50, -r * 0.58, r * 0.90, r * 0.56, -r * 0.90, r * 0.56)
        -- Gold headdress stripes
        lg.setColor(0.98, 0.80, 0.20, 1)
        for sIdx = 0, 2 do
            local sy = -r * 0.26 + sIdx * r * 0.28
            lg.rectangle("fill", -r * (0.64 + sIdx * 0.08), sy, r * (1.28 + sIdx * 0.16), r * 0.09, 2, 2)
        end

        -- Regal face
        lg.setColor(0.96, 0.84, 0.66, 1)
        lg.ellipse("fill", 0, -r * 0.02, r * 0.48, r * 0.56)
        lg.setColor(0.98, 0.80, 0.20, 1)
        lg.rectangle("fill", -r * 0.50, -r * 0.48, r * 1.00, r * 0.14, 3, 3)

        -- Glowing cyan third-eye rune diamond
        local glow = 0.72 + 0.28 * math_sin(t * 4.5)
        lg.setColor(0.20, 0.92, 1.0, 0.35 * glow)
        lg.circle("fill", 0, -r * 0.26, r * 0.18)
        lg.setColor(0.32, 0.96, 1.0, 1)
        lg.polygon("fill", 0, -r * 0.40, r * 0.12, -r * 0.26, 0, -r * 0.12, -r * 0.12, -r * 0.26)

        -- Serene eyes & golden royal chin ornament
        drawEyePair(lg, 0, r * 0.02, r * 0.22, r * 0.14, { 0.20, 0.88, 0.96 }, blink)
        lg.setColor(0.98, 0.80, 0.20, 1)
        lg.polygon("fill", -r * 0.10, r * 0.50, r * 0.10, r * 0.50, r * 0.07, r * 0.88, -r * 0.07, r * 0.88)
        lg.setColor(0.98, 0.80, 0.20, 1)
        lg.arc("line", "open", 0, r * 0.24, r * 0.18, 0.35, math_pi - 0.35)
    end

    -- Floating sparkles orbiting every mythic mentor!
    for i = 1, 2 do
        local a = t * (1.2 + i * 0.3) + info.phase + i * math_pi
        local spx = math_cos(a) * r * 1.12
        local spy = math_sin(a * 1.3) * r * 0.62
        local sr = r * (0.11 + 0.05 * math_sin(t * 5 + i * 2))
        drawSparkle(lg, spx, spy, sr, info.accent, 0.78 + 0.2 * math_sin(t * 6 + i))
    end

    lg.pop()
    lg.setLineWidth(prevLw)
    lg.setColor(pr, pg, pb, pa)
end

-- ===================== SESSION & CURATION =====================
function Tutorial.createSession()
    return {
        active = true,
        stepIndex = 1,
        typeTimer = 0,
        shopStocked = false,
        giftGiven = false,
        completed = false,
    }
end

function Tutorial.getCurrentStep(app)
    local tut = app and app.tutorial
    if not tut or not tut.active then return nil end
    return Tutorial.STEPS[tut.stepIndex]
end

local function chirp(step, app)
    local pitch = (step and step.pitch) or 1.0
    Synth.play("card_hover", pitch, 0.58)
    if app and app.juice then
        app.juice:spawnSparks(640, 260, UI.COLORS.gold, 8)
    end
end

function Tutorial.start(app)
    -- Curated friendly Red Deck tutorial run with generous starter gold
    app:startNewRun("red", "MYTHIC01")
    if app.state then
        app.state.money = 12
    end
    app.tutorial = Tutorial.createSession()
    local step = Tutorial.getCurrentStep(app)
    chirp(step, app)
    app:showToast("Mythic Trials started!", UI.COLORS.gold, 2.6)
end

function Tutorial.ensureTutorialShop(st, tut)
    if not st or not st.shop or not tut or tut.shopStocked then return end
    tut.shopStocked = true

    local j1 = stateMod.makeJoker(st, "jolly_joker")
    local j2 = stateMod.makeJoker(st, "the_duo")
    local p1 = stateMod.makeConsumable(st, "jupiter")

    st.shop.items = {
        { id = "si_tut_jolly", kind = "joker",      joker = j1,      cost = 3, sold = false },
        { id = "si_tut_duo",   kind = "joker",      joker = j2,      cost = 4, sold = false },
        { id = "si_tut_jup",   kind = "consumable", consumable = p1, cost = 3, sold = false },
    }
end

local function maybeGrantOrderGift(app)
    local st = app.state
    local tut = app.tutorial
    if not st or not tut or tut.giftGiven then return end
    tut.giftGiven = true
    if #(st.jokers or {}) < 2 and #(st.jokers or {}) < (st.maxJokers or 5) then
        local hasDuo = false
        for _, j in ipairs(st.jokers or {}) do
            if j.defId == "the_duo" or j.defId == "card_sharp" then
                hasDuo = true
                break
            end
        end
        if hasDuo then
            local gift = stateMod.makeJoker(st, "jolly_joker")
            table.insert(st.jokers, 1, gift)
            app:showToast("Gift Joker: Jolly Joker (+8 Mult)!", UI.COLORS.gold, 2.8)
        else
            local gift = stateMod.makeJoker(st, "the_duo")
            table.insert(st.jokers, gift)
            app:showToast("Gift Joker: The Duo (X2 Mult)!", UI.COLORS.gold, 2.8)
        end
        if app.juice then
            app.juice:spawnSparks(610, 86, UI.COLORS.gold, 18)
        end
    end
end

local function advanceTo(app, idx)
    local tut = app.tutorial
    if not tut then return end
    if idx > #Tutorial.STEPS then
        Tutorial.finish(app)
        return
    end
    tut.stepIndex = idx
    tut.typeTimer = 0
    local step = Tutorial.STEPS[idx]
    if step then
        if step.id == "owl_shop" then
            Tutorial.ensureTutorialShop(app.state, tut)
        elseif step.id == "owl_order" then
            maybeGrantOrderGift(app)
        end
        chirp(step, app)
    end
end

function Tutorial.skip(app)
    app.tutorial = nil
    Synth.play("button", 0.92, 0.75)
    app:showToast("Skipped — press Tab anytime for Mythic Guide!", UI.COLORS.cream, 2.8)
end

function Tutorial.finish(app)
    if app.settings then
        app.settings.tutorialCompleted = true
    end
    if app.saveSettings then
        app:saveSettings()
    end
    app.tutorial = nil
    Synth.play("victory", 1.04, 0.85)
    if app.juice then
        app.juice:spawnSparks(640, 340, UI.COLORS.gold, 30)
        app.juice:spawnSparks(520, 300, UI.COLORS.purple, 18)
        app.juice:spawnSparks(760, 300, UI.COLORS.cyan, 18)
    end
    app:showToast("Mythic Initiate earned! Onward!", UI.COLORS.gold, 3.0)
end

function Tutorial.advanceNext(app)
    local step = Tutorial.getCurrentStep(app)
    if not step then return end
    if step.waitFor == "next" then
        advanceTo(app, app.tutorial.stepIndex + 1)
    elseif step.waitFor == "finish" then
        Tutorial.finish(app)
    end
end

-- Called by Controller:update(dt)
function Tutorial.update(app, dt)
    local tut = app.tutorial
    if not tut or not tut.active or not app.state then return end
    local st = app.state
    tut.typeTimer = tut.typeTimer + (dt or 0)

    local step = Tutorial.STEPS[tut.stepIndex]
    if not step then return end

    -- Reactive step checks for state-driven milestones
    if step.id == "welcome_blind" and st.phase == "playing" then
        advanceTo(app, 2)
    elseif step.id == "explain_select" and #(st.selectedCardIds or {}) >= 2 then
        advanceTo(app, 3)
    elseif step.id == "kitsune_discard" then
        -- If the player already beat the blind on hand 1, skip straight to Trial 3!
        if st.phase == "cashout" then
            advanceTo(app, 6)
        end
    elseif step.id == "kitsune_finish" and st.phase == "cashout" then
        advanceTo(app, 6)
    elseif step.id == "dragon_cashout" and st.phase == "shop" then
        advanceTo(app, 7)
    elseif step.id == "owl_shop" then
        Tutorial.ensureTutorialShop(st, tut)
        if #(st.jokers or {}) >= 1 then
            advanceTo(app, 8)
        end
    elseif step.id == "owl_leave" and st.phase == "blind_select" then
        advanceTo(app, 10)
    end
end

-- Called by Controller on key player actions so transitions feel instant!
function Tutorial.onEvent(app, eventName)
    local tut = app.tutorial
    if not tut or not tut.active or not app.state then return end
    local step = Tutorial.STEPS[tut.stepIndex]
    if not step then return end
    local st = app.state

    if eventName == "blind_select" and step.id == "welcome_blind" then
        advanceTo(app, 2)
    elseif eventName == "select_cards" and step.id == "explain_select" then
        if #(st.selectedCardIds or {}) >= 2 then
            advanceTo(app, 3)
        end
    elseif eventName == "play_hand" and step.id == "explain_score" then
        advanceTo(app, 4)
    elseif eventName == "discard" and step.id == "kitsune_discard" then
        advanceTo(app, 5)
    elseif eventName == "cashout_ready" then
        if step.id == "kitsune_discard" or step.id == "kitsune_finish" or step.id == "explain_score" then
            advanceTo(app, 6)
        end
    elseif eventName == "cashout_collect" and step.id == "dragon_cashout" then
        advanceTo(app, 7)
    elseif eventName == "buy_joker" and step.id == "owl_shop" then
        if #(st.jokers or {}) >= 1 then
            advanceTo(app, 8)
        end
    elseif eventName == "leave_shop" and step.id == "owl_leave" then
        advanceTo(app, 10)
    end
end

local function utf8Prefix(s, maxChars)
    if not s or maxChars <= 0 then return "" end
    local len = #s
    local i = 1
    local count = 0
    while i <= len and count < maxChars do
        local b = s:byte(i)
        if b < 0x80 then
            i = i + 1
        elseif b < 0xE0 then
            i = i + 2
        elseif b < 0xF0 then
            i = i + 3
        else
            i = i + 4
        end
        count = count + 1
    end
    if i - 1 >= len then return s end
    return s:sub(1, i - 1)
end

Tutorial.utf8Prefix = utf8Prefix

-- ===================== OVERLAY RENDERING =====================
local function drawSpotlightFrame(lg, rect, time)
    if not rect then return end
    local pulse = 0.65 + 0.35 * math_sin(time * 5.2)
    local pad = 3 + pulse * 3
    lg.setLineWidth(5)
    lg.setColor(0.98, 0.80, 0.16, 0.30 * pulse)
    lg.rectangle("line", rect.x - pad - 2, rect.y - pad - 2, rect.w + (pad + 2) * 2, rect.h + (pad + 2) * 2, 14, 14)
    lg.setLineWidth(3)
    lg.setColor(1.0, 0.86, 0.24, 0.92)
    lg.rectangle("line", rect.x - pad, rect.y - pad, rect.w + pad * 2, rect.h + pad * 2, 12, 12)
end

local function drawDimAroundRect(lg, rect)
    local alpha = 0.34
    local pad = 2400
    lg.setColor(0.02, 0.03, 0.06, alpha)
    if not rect then
        lg.rectangle("fill", -pad, -pad, VW + pad * 2, VH + pad * 2)
        return
    end
    local x1 = math_max(0, rect.x)
    local y1 = math_max(0, rect.y)
    local x2 = math_min(VW, rect.x + rect.w)
    local y2 = math_min(VH, rect.y + rect.h)
    lg.rectangle("fill", -pad, -pad, VW + pad * 2, y1 + pad)
    lg.rectangle("fill", -pad, y2, VW + pad * 2, (VH - y2) + pad)
    lg.rectangle("fill", -pad, y1, x1 + pad, y2 - y1)
    lg.rectangle("fill", x2, y1, (VW - x2) + pad, y2 - y1)
end

function Tutorial.drawOverlay(lg, app)
    local step = Tutorial.getCurrentStep(app)
    if not step or app.modal then return end
    local tut = app.tutorial
    local t = app.time or 0
    local info = Tutorial.CREATURES[step.creature] or Tutorial.CREATURES.imp

    -- Visual dim scrim around spotlight (NON-blocking — zero hitbox!)
    drawDimAroundRect(lg, step.spotlight)
    if step.spotlight then
        drawSpotlightFrame(lg, step.spotlight, t)
    end
    if step.extraSpotlight then
        drawSpotlightFrame(lg, step.extraSpotlight, t + 0.8)
    end

    -- Compute speech bubble position safely away from spotlight
    local bw, bh = 650, 214
    local bx, by = (VW - bw) * 0.5, 18
    if step.bubblePos == "bottom" then
        by = VH - bh - 18
        if step.spotlight and step.spotlight.x >= 500 then
            bx = math_max(288, math_min(VW - bw - 22, (VW - bw) * 0.5 + 70))
        end
    elseif step.bubblePos == "top" then
        by = 16
        bx = math_max(286, math_min(VW - bw - 22, 355))
    elseif step.bubblePos == "left" then
        bw, bh = 318, 344
        bx, by = 288, 194
    else -- "center" graduation card!
        bw, bh = 650, 326
        bx, by = (VW - bw) * 0.5, (VH - bh) * 0.5
    end

    -- Crisp mythic parchment/slate speech card
    UI.drawPanel(bx, by, bw, bh, { 0.09, 0.11, 0.16, 0.96 }, info.accent, 16, 6)

    -- Trial progress pill + mentor badge
    local pillW = 112
    UI.drawPill(bx + 18, by + 12, pillW, 24, "TRIAL " .. tostring(step.trial) .. "/5", info.color, UI.COLORS.white, 12)
    UI.drawPill(bx + pillW + 26, by + 12, math_min(210, bw - pillW - 140), 24, step.mentorName, { 0.16, 0.19, 0.26, 1 }, info.accent, 11)

    -- Skip Path button in top-right of bubble (unless final graduation card)
    if step.waitFor ~= "finish" then
        local skipRect = { x = bx + bw - 102, y = by + 11, w = 88, h = 26 }
        UI.drawButton(skipRect, "SKIP PATH", {
            color = { 0.26, 0.28, 0.34, 1 },
            fontSize = 10,
            shadowOffset = 2,
            mouseX = app.mouseX,
            mouseY = app.mouseY,
        })
        app:addHitbox({ kind = "tutorial_skip", id = "skip", rect = skipRect, priority = 85 })
    end

    -- Typewriter dialogue reveal (UTF-8 safe so multi-byte glyphs like — or × are never split!)
    local fullText = step.text or ""
    local chars = math_floor((tut.typeTimer or 0) * 115) + 12
    local shownText = utf8Prefix(fullText, chars)

    local isTall = (step.bubblePos == "left" or step.bubblePos == "center")
    if isTall then
        local cSize = (step.bubblePos == "center") and 112 or 84
        local cY = (step.bubblePos == "center") and (by + 116) or (by + 92)
        Tutorial.drawCreature(step.creature, bx + bw * 0.5, cY, cSize, t)

        local tf = UI.getFont((step.bubblePos == "center") and 24 or 16, true)
        lg.setFont(tf)
        local titleY = cY + cSize * 0.52
        local ttw = tf:getWidth(step.title)
        lg.setColor(0, 0, 0, 0.5)
        lg.print(step.title, bx + (bw - ttw) * 0.5, titleY + 2)
        lg.setColor(info.accent[1], info.accent[2], info.accent[3], 1)
        lg.print(step.title, bx + (bw - ttw) * 0.5, titleY)

        local bf = UI.getFont(13, false)
        lg.setFont(bf)
        local _, lines = bf:getWrap(shownText, bw - 36)
        local ty = titleY + ((step.bubblePos == "center") and 30 or 22)
        for i = 1, math_min(4, #lines) do
            lg.setColor(UI.COLORS.cream[1], UI.COLORS.cream[2], UI.COLORS.cream[3], 1)
            local lw = bf:getWidth(lines[i])
            lg.print(lines[i], bx + (bw - lw) * 0.5, ty + (i - 1) * 18)
        end
        if step.formula then
            UI.drawPill(bx + 18, by + bh - 84, bw - 36, 24, step.formula, { 0.06, 0.08, 0.13, 0.95 }, UI.COLORS.gold, 11, {
                borderColor = { 0.42, 0.48, 0.56, 0.7 },
            })
        end
    else
        -- Horizontal speech bubble: creature portrait on left, crisp text + concrete formula pill on right
        Tutorial.drawCreature(step.creature, bx + 68, by + 122, 98, t)

        local tx = bx + 132
        local tw = bw - 150
        local tf = UI.getFont(17, true)
        lg.setFont(tf)
        lg.setColor(0, 0, 0, 0.5)
        lg.print(step.title, tx, by + 46)
        lg.setColor(info.accent[1], info.accent[2], info.accent[3], 1)
        lg.print(step.title, tx, by + 44)

        local bf = UI.getFont(13, false)
        lg.setFont(bf)
        local _, lines = bf:getWrap(shownText, tw)
        for i = 1, math_min(3, #lines) do
            lg.setColor(UI.COLORS.cream[1], UI.COLORS.cream[2], UI.COLORS.cream[3], 1)
            lg.print(lines[i], tx, by + 68 + (i - 1) * 19)
        end
        if step.formula then
            UI.drawPill(tx, by + 132, tw, 24, step.formula, { 0.06, 0.08, 0.13, 0.95 }, UI.COLORS.gold, 11, {
                borderColor = { 0.42, 0.48, 0.56, 0.7 },
            })
        end
    end

    -- Bottom action area: objective pill OR NEXT/GOT IT!/ONWARD! button
    if step.waitFor == "next" then
        local btnW, btnH = 128, 34
        local nextRect = { x = bx + bw - btnW - 18, y = by + bh - btnH - 12, w = btnW, h = btnH }
        UI.drawButton(nextRect, "NEXT  >>", {
            color = UI.COLORS.gold,
            textColor = UI.COLORS.dark,
            fontSize = 14,
            shadowOffset = 3,
            mouseX = app.mouseX,
            mouseY = app.mouseY,
        })
        app:addHitbox({ kind = "tutorial_next", id = "next", rect = nextRect, priority = 85 })
    elseif step.waitFor == "finish" then
        local btnW, btnH = 188, 42
        local finRect = { x = bx + (bw - btnW) * 0.5, y = by + bh - btnH - 14, w = btnW, h = btnH }
        UI.drawButton(finRect, "ONWARD!", {
            color = UI.COLORS.gold,
            textColor = UI.COLORS.dark,
            fontSize = 18,
            shadowOffset = 4,
            mouseX = app.mouseX,
            mouseY = app.mouseY,
        })
        app:addHitbox({ kind = "tutorial_finish", id = "finish", rect = finRect, priority = 85 })
    else
        local objX = isTall and (bx + 18) or (bx + 132)
        local objW = isTall and (bw - 36) or (bw - 150)
        UI.drawPill(objX, by + bh - 40, objW, 26, ">> " .. (step.objective or ""), { info.color[1] * 0.55, info.color[2] * 0.55, info.color[3] * 0.55, 0.95 }, UI.COLORS.white, 12, {
            borderColor = info.accent,
        })
    end
end

-- ===================== MYTHIC GUIDE TAB (inside Run Info modal) =====================
function Tutorial.drawMythicGuide(lg, app, mx, my, mw, mh)
    local t = app.time or 0
    local padX = 24
    local innerW = mw - padX * 2

    -- Section 1 header: Poker Hands Visual Cheat Sheet + Card Value legend
    local hdrF = UI.getFont(14, true)
    lg.setFont(hdrF)
    lg.setColor(UI.COLORS.gold[1], UI.COLORS.gold[2], UI.COLORS.gold[3], 1)
    lg.print("POKER HANDS CHEAT SHEET", mx + padX, my + 70)
    UI.drawPill(mx + 266, my + 66, mw - 266 - padX, 22, "Score = CHIPS × MULT  |  2-10 = face, J/Q/K = 10, Ace = 11", { 0.08, 0.11, 0.16, 0.94 }, UI.COLORS.cream, 11, {
        borderColor = { 0.32, 0.40, 0.50, 0.8 },
    })

    local cols = 2
    local gapX = 12
    local gapY = 8
    local cardBoxW = (innerW - gapX) * 0.5
    local cardBoxH = 62
    local gridY = my + 90

    for i, ex in ipairs(Tutorial.HAND_EXAMPLES) do
        local col = (i - 1) % cols
        local row = math_floor((i - 1) / cols)
        local exX = mx + padX + col * (cardBoxW + gapX)
        local exY = gridY + row * (cardBoxH + gapY)

        UI.drawPanel(exX, exY, cardBoxW, cardBoxH, { 0.14, 0.18, 0.23, 0.96 }, { 0.28, 0.34, 0.42, 0.9 }, 8, 2)

        -- Mini rendered playing cards (34×48)
        local nCards = #ex.cards
        local cw, ch = 34, 48
        local stepX = (nCards > 3) and 29 or 36
        for ci, c in ipairs(ex.cards) do
            CardRenderer.drawPlayingCard(c, exX + 26 + (ci - 1) * stepX, exY + cardBoxH * 0.5, cw, ch, {
                time = t,
                highContrast = app and app.settings and app.settings.highContrastSuits,
            })
        end

        -- Hand name + short description + Chips×Mult badge
        local infoX = exX + 190
        local nf = UI.getFont(15, true)
        lg.setFont(nf)
        lg.setColor(UI.COLORS.white[1], UI.COLORS.white[2], UI.COLORS.white[3], 1)
        lg.print(ex.name, infoX, exY + 6)
        local df = UI.getFont(11, false)
        lg.setFont(df)
        lg.setColor(UI.COLORS.muted[1], UI.COLORS.muted[2], UI.COLORS.muted[3], 1)
        lg.print(ex.desc, infoX, exY + 24)
        UI.drawPill(infoX, exY + 40, 56, 17, tostring(ex.chips), UI.COLORS.blue, UI.COLORS.white, 10, { shadowOffset = 1 })
        lg.setFont(UI.getFont(10, true))
        lg.setColor(UI.COLORS.red[1], UI.COLORS.red[2], UI.COLORS.red[3], 1)
        lg.print("×", infoX + 60, exY + 42)
        UI.drawPill(infoX + 72, exY + 40, 46, 17, tostring(ex.mult), UI.COLORS.red, UI.COLORS.white, 10, { shadowOffset = 1 })
    end

    -- 8th slot: quick combo reminder box
    local tipX = mx + padX + (cardBoxW + gapX)
    local tipY = gridY + 3 * (cardBoxH + gapY)
    UI.drawPanel(tipX, tipY, cardBoxW, cardBoxH, { 0.16, 0.14, 0.26, 0.96 }, UI.COLORS.purple, 8, 2)
    lg.setFont(UI.getFont(14, true))
    lg.setColor(UI.COLORS.gold[1], UI.COLORS.gold[2], UI.COLORS.gold[3], 1)
    lg.print("Straight Flush / Royal Flush", tipX + 14, tipY + 8)
    lg.setFont(UI.getFont(12, false))
    lg.setColor(UI.COLORS.cream[1], UI.COLORS.cream[2], UI.COLORS.cream[3], 1)
    lg.print("5 consecutive cards of the SAME suit!", tipX + 14, tipY + 26)
    UI.drawPill(tipX + 14, tipY + 42, 62, 16, "100 Chips", UI.COLORS.blue, UI.COLORS.white, 9, { shadowOffset = 1 })
    UI.drawPill(tipX + 84, tipY + 42, 54, 16, "×8 Mult", UI.COLORS.red, UI.COLORS.white, 9, { shadowOffset = 1 })

    -- Section 2 header: 5 Mythic Rules with live creature portraits
    local ruleHdrY = gridY + 4 * (cardBoxH + gapY) + 12
    lg.setFont(hdrF)
    lg.setColor(UI.COLORS.gold[1], UI.COLORS.gold[2], UI.COLORS.gold[3], 1)
    lg.print("5 MYTHIC RULES", mx + padX, ruleHdrY)

    local rowY = ruleHdrY + 22
    local boxGap = 10
    local boxW = (innerW - boxGap * 4) / 5
    local boxH = mh - (rowY - my) - 16

    for i, cid in ipairs(Tutorial.CREATURE_ORDER) do
        local info = Tutorial.CREATURES[cid]
        local bx = mx + padX + (i - 1) * (boxW + boxGap)
        UI.drawPanel(bx, rowY, boxW, boxH, { 0.13, 0.16, 0.22, 0.96 }, info.color, 10, 3)

        Tutorial.drawCreature(cid, bx + boxW * 0.5, rowY + 48, 62, t)

        local nf = UI.getFont(13, true)
        lg.setFont(nf)
        local nw = nf:getWidth(info.name)
        lg.setColor(info.accent[1], info.accent[2], info.accent[3], 1)
        lg.print(info.name, bx + (boxW - nw) * 0.5, rowY + 86)

        local tf = UI.getFont(11, false)
        lg.setFont(tf)
        local _, lines = tf:getWrap(info.tip, boxW - 14)
        for li = 1, math_min(2, #lines) do
            local lw = tf:getWidth(lines[li])
            lg.setColor(UI.COLORS.cream[1], UI.COLORS.cream[2], UI.COLORS.cream[3], 1)
            lg.print(lines[li], bx + (boxW - lw) * 0.5, rowY + 106 + (li - 1) * 14)
        end
    end
end

return Tutorial
