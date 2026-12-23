local CardRenderer = {}

local okUI, UI = pcall(require, "src.gfx.ui_widgets")
if not okUI then
    UI = nil
end

local okShaders, Shaders = pcall(require, "src.gfx.shaders")
if not okShaders then
    Shaders = nil
end

local math_sin = math.sin
local math_cos = math.cos
local math_pi = math.pi
local math_min = math.min
local math_max = math.max
local math_floor = math.floor
local math_abs = math.abs

local SUIT_COLORS_STD = {
    hearts   = { 0.90, 0.23, 0.28, 1 },
    diamonds = { 0.91, 0.32, 0.21, 1 },
    clubs    = { 0.16, 0.22, 0.28, 1 },
    spades   = { 0.11, 0.13, 0.18, 1 },
}

local SUIT_COLORS_HC = {
    hearts   = { 0.96, 0.20, 0.31, 1 },
    diamonds = { 0.95, 0.55, 0.04, 1 },
    clubs    = { 0.05, 0.53, 0.56, 1 },
    spades   = { 0.12, 0.15, 0.20, 1 },
}

local SEAL_COLORS = {
    gold   = { bg = { 0.96, 0.73, 0.08, 1 }, rim = { 0.68, 0.45, 0.02, 1 }, inner = { 1.00, 0.92, 0.55, 1 } },
    red    = { bg = { 0.95, 0.27, 0.26, 1 }, rim = { 0.60, 0.11, 0.12, 1 }, inner = { 1.00, 0.74, 0.70, 1 } },
    blue   = { bg = { 0.10, 0.57, 0.98, 1 }, rim = { 0.05, 0.32, 0.66, 1 }, inner = { 0.68, 0.89, 1.00, 1 } },
    purple = { bg = { 0.62, 0.31, 0.86, 1 }, rim = { 0.36, 0.14, 0.55, 1 }, inner = { 0.88, 0.72, 1.00, 1 } },
}

local RARITY_COLORS = {
    common    = { 0.08, 0.56, 0.96, 1 },
    uncommon  = { 0.26, 0.74, 0.53, 1 },
    rare      = { 0.96, 0.34, 0.31, 1 },
    legendary = { 0.72, 0.36, 0.86, 1 },
}

local PLANET_STYLES = {
    mercury  = { c1 = { 0.68, 0.66, 0.64 }, c2 = { 0.42, 0.41, 0.40 }, ring = false },
    venus    = { c1 = { 0.95, 0.78, 0.42 }, c2 = { 0.76, 0.52, 0.22 }, ring = false },
    earth    = { c1 = { 0.22, 0.58, 0.92 }, c2 = { 0.28, 0.74, 0.46 }, ring = false },
    mars     = { c1 = { 0.90, 0.36, 0.22 }, c2 = { 0.60, 0.19, 0.12 }, ring = false },
    jupiter  = { c1 = { 0.92, 0.72, 0.50 }, c2 = { 0.72, 0.42, 0.28 }, ring = false },
    saturn   = { c1 = { 0.92, 0.82, 0.56 }, c2 = { 0.72, 0.58, 0.32 }, ring = true, rc = { 0.88, 0.78, 0.52 } },
    uranus   = { c1 = { 0.50, 0.88, 0.94 }, c2 = { 0.26, 0.64, 0.76 }, ring = true, rc = { 0.72, 0.95, 0.98 } },
    neptune  = { c1 = { 0.24, 0.44, 0.96 }, c2 = { 0.12, 0.22, 0.66 }, ring = false },
    pluto    = { c1 = { 0.78, 0.68, 0.60 }, c2 = { 0.48, 0.38, 0.34 }, ring = false },
    planet_x = { c1 = { 0.58, 0.32, 0.92 }, c2 = { 0.16, 0.76, 0.88 }, ring = true, rc = { 0.76, 0.46, 1.0 } },
    ceres    = { c1 = { 0.62, 0.72, 0.78 }, c2 = { 0.38, 0.46, 0.52 }, ring = false },
    eris     = { c1 = { 0.92, 0.90, 0.96 }, c2 = { 0.58, 0.52, 0.72 }, ring = false },
}

local function getFont(size, bold)
    if UI and UI.getFont then
        return UI.getFont(size, bold)
    end
    return love.graphics.getFont()
end

local function normSuit(s)
    if not s then return "spades" end
    local l = string.lower(tostring(s))
    if l == "h" or l:find("heart", 1, true) then return "hearts" end
    if l == "d" or l:find("diam", 1, true) then return "diamonds" end
    if l == "c" or l:find("club", 1, true) then return "clubs" end
    return "spades"
end

local function normRank(r)
    if type(r) == "number" then
        if r == 14 or r == 1 then return "A", 14 end
        if r == 11 then return "J", 11 end
        if r == 12 then return "Q", 12 end
        if r == 13 then return "K", 13 end
        return tostring(r), r
    end
    local s = tostring(r or "A")
    local u = string.upper(s)
    if u == "A" or u == "ACE" or u == "1" or u == "14" then return "A", 14 end
    if u == "K" or u == "KING" or u == "13" then return "K", 13 end
    if u == "Q" or u == "QUEEN" or u == "12" then return "Q", 12 end
    if u == "J" or u == "JACK" or u == "11" then return "J", 11 end
    local n = tonumber(u)
    if n then return tostring(n), n end
    return u:sub(1, 2), 10
end

local function normEdition(ed)
    if not ed then return "none" end
    local l = string.lower(tostring(ed))
    if l == "foil" then return "foil" end
    if l == "holo" or l == "holographic" then return "holographic" end
    if l == "poly" or l == "polychrome" then return "polychrome" end
    if l == "neg" or l == "negative" then return "negative" end
    return "none"
end

local function normEnhancement(en)
    if not en then return "none" end
    local l = string.lower(tostring(en))
    if l == "base" or l == "none" or l == "" then return "none" end
    return l
end

local function normSeal(seal)
    if not seal then return nil end
    local l = string.lower(tostring(seal))
    if SEAL_COLORS[l] then return l end
    return nil
end

local function drawCenteredText(lg, text, cx, cy, font, color, shadow)
    if not text or text == "" then return end
    if font then lg.setFont(font) end
    local tw = font and font:getWidth(text) or 0
    local th = font and font:getHeight() or 12
    local tx = cx - tw * 0.5
    local ty = cy - th * 0.5
    if shadow then
        lg.setColor(0, 0, 0, shadow)
        lg.print(text, tx, ty + 1.2)
    end
    lg.setColor(color[1], color[2], color[3], color[4] or 1)
    lg.print(text, tx, ty)
    lg.print(text, tx + 0.45, ty)
end

local function fitFont(text, maxW, startSize, minSize, bold)
    local sz = startSize
    minSize = minSize or 8
    while sz > minSize do
        local f = getFont(sz, bold)
        if not f or f:getWidth(text) <= maxW then
            return f, sz
        end
        sz = sz - 1
    end
    return getFont(minSize, bold), minSize
end

-- Crisp procedural vector suit renderer
function CardRenderer.drawSuit(suit, cx, cy, size, color)
    local lg = love.graphics
    local s = size or 12
    local kind = normSuit(suit)
    if color then
        lg.setColor(color[1], color[2], color[3], color[4] or 1)
    end

    if kind == "hearts" then
        local r = s * 0.44
        lg.circle("fill", cx - r * 0.78, cy - r * 0.36, r * 0.88)
        lg.circle("fill", cx + r * 0.78, cy - r * 0.36, r * 0.88)
        lg.polygon("fill",
            cx - s * 0.77, cy - s * 0.04,
            cx + s * 0.77, cy - s * 0.04,
            cx, cy + s * 0.84
        )
    elseif kind == "diamonds" then
        local rx = s * 0.70
        local ry = s * 0.90
        local ix = rx * 0.34
        local iy = ry * 0.30
        -- Drawn as 4 convex faceted diamond tips around (cx, cy) (100% convex-safe in LÖVE2D)
        lg.polygon("fill", cx, cy - ry, cx + ix, cy - iy, cx, cy, cx - ix, cy - iy)
        lg.polygon("fill", cx + rx, cy, cx + ix, cy + iy, cx, cy, cx + ix, cy - iy)
        lg.polygon("fill", cx, cy + ry, cx - ix, cy + iy, cx, cy, cx + ix, cy + iy)
        lg.polygon("fill", cx - rx, cy, cx - ix, cy - iy, cx, cy, cx - ix, cy + iy)
    elseif kind == "clubs" then
        local r = s * 0.36
        lg.circle("fill", cx, cy - r * 1.05, r)
        lg.circle("fill", cx - r * 1.02, cy + r * 0.16, r)
        lg.circle("fill", cx + r * 1.02, cy + r * 0.16, r)
        lg.polygon("fill",
            cx - r * 0.38, cy + r * 0.08,
            cx + r * 0.38, cy + r * 0.08,
            cx + r * 0.72, cy + s * 0.82,
            cx - r * 0.72, cy + s * 0.82
        )
    else -- spades
        local r = s * 0.38
        lg.polygon("fill",
            cx, cy - s * 0.86,
            cx + s * 0.72, cy + s * 0.06,
            cx - s * 0.72, cy + s * 0.06
        )
        lg.circle("fill", cx - r * 0.76, cy + r * 0.22, r * 0.90)
        lg.circle("fill", cx + r * 0.76, cy + r * 0.22, r * 0.90)
        lg.polygon("fill",
            cx - r * 0.34, cy + r * 0.16,
            cx + r * 0.34, cy + r * 0.16,
            cx + r * 0.72, cy + s * 0.84,
            cx - r * 0.72, cy + s * 0.84
        )
    end
end

local drawSuit = CardRenderer.drawSuit

-- Apply Foil / Holographic / Polychrome sheen clipped cleanly to rounded card rectangle
local function applyEditionOverlay(lg, edition, w, h, radius, time, tilt)
    local edId = 0
    if edition == "foil" then edId = 1
    elseif edition == "holographic" then edId = 2
    elseif edition == "polychrome" then edId = 3
    else return end

    local hw, hh = w * 0.5, h * 0.5
    local t = time or (Shaders and Shaders.time) or 0
    local tl = tilt or 0

    local sh = Shaders and Shaders.getEditionShader and Shaders.getEditionShader() or nil
    local wp = Shaders and Shaders.getWhitePixel and Shaders.getWhitePixel() or nil

    if sh and wp and lg.stencil and lg.setStencilTest then
        local function maskFn()
            lg.rectangle("fill", -hw, -hh, w, h, radius, radius)
        end
        local ok = pcall(function()
            lg.stencil(maskFn, "replace", 1)
            lg.setStencilTest("greater", 0)
            local prevShader = lg.getShader()
            lg.setShader(sh)
            Shaders.sendSafe(sh, "u_time", t)
            Shaders.sendSafe(sh, "u_edition", edId)
            Shaders.sendSafe(sh, "u_tilt", tl)
            Shaders.sendSafe(sh, "u_alpha", 1.0)
            lg.setColor(1, 1, 1, 1)
            lg.draw(wp, -hw, -hh, 0, w, h)
            lg.setShader(prevShader)
            lg.setStencilTest()
        end)
        if ok then
            return
        end
        pcall(lg.setStencilTest)
        pcall(lg.setShader)
    end

    -- Crisp non-shader diagonal sheen fallback
    local phase = (t * 0.7 + tl * 0.6) % 2 - 1
    local sx = phase * w * 0.85
    if edition == "foil" then
        lg.setColor(0.75, 0.90, 1.0, 0.24)
    elseif edition == "holographic" then
        lg.setColor(0.65, 0.45, 1.0, 0.26)
    else
        local hue = (t * 0.4 + 0.1) % 1
        lg.setColor(0.5 + 0.5 * math_sin(hue * 6.28), 0.5 + 0.5 * math_sin(hue * 6.28 + 2.1), 0.5 + 0.5 * math_sin(hue * 6.28 + 4.2), 0.28)
    end
    lg.rectangle("fill", -hw + 2, -hh + 2, w - 4, h - 4, math_max(2, radius - 2), math_max(2, radius - 2))
    lg.setColor(1, 1, 1, 0.22)
    local x1 = math_max(-hw + 3, math_min(hw - 12, sx))
    lg.polygon("fill", x1, -hh + 3, math_min(hw - 3, x1 + 14), -hh + 3, math_max(-hw + 3, x1 - 12), hh - 3, math_max(-hw + 3, x1 - 24), hh - 3)
end

local function drawDebuffX(lg, w, h, radius)
    local hw, hh = w * 0.5, h * 0.5
    lg.setColor(0.08, 0.08, 0.10, 0.46)
    lg.rectangle("fill", -hw, -hh, w, h, radius, radius)
    local prevLw = lg.getLineWidth()
    lg.setLineWidth(math_max(5, w * 0.075))
    lg.setColor(0.95, 0.18, 0.18, 0.92)
    local pad = w * 0.16
    lg.line(-hw + pad, -hh + pad, hw - pad, hh - pad)
    lg.line(hw - pad, -hh + pad, -hw + pad, hh - pad)
    lg.setLineWidth(prevLw)
end

local function drawSealMedallion(lg, seal, cx, cy, r)
    local sc = SEAL_COLORS[seal]
    if not sc then return end
    lg.setColor(0, 0, 0, 0.32)
    lg.circle("fill", cx + 1, cy + 2, r + 1.5)
    -- Scalloped wax edge
    lg.setColor(sc.rim[1], sc.rim[2], sc.rim[3], 1)
    for i = 0, 9 do
        local a = (i / 10) * math_pi * 2
        lg.circle("fill", cx + math_cos(a) * r * 0.68, cy + math_sin(a) * r * 0.68, r * 0.42)
    end
    lg.setColor(sc.bg[1], sc.bg[2], sc.bg[3], 1)
    lg.circle("fill", cx, cy, r * 0.80)
    lg.setColor(sc.inner[1], sc.inner[2], sc.inner[3], 0.92)
    lg.setLineWidth(1.5)
    lg.circle("line", cx, cy, r * 0.56)
    lg.circle("fill", cx - r * 0.22, cy - r * 0.24, r * 0.14)
end

local function drawCardBack(lg, w, h, radius, opts)
    local hw, hh = w * 0.5, h * 0.5
    local back = (opts and opts.backColor) or { 0.85, 0.24, 0.21, 1 }
    local accent = (opts and opts.backAccent) or { 0.98, 0.94, 0.86, 1 }

    -- Cream outer frame
    lg.setColor(0.97, 0.96, 0.92, 1)
    lg.rectangle("fill", -hw, -hh, w, h, radius, radius)

    -- Main deck body
    local pad = math_max(4, w * 0.065)
    lg.setColor(back[1], back[2], back[3], 1)
    lg.rectangle("fill", -hw + pad, -hh + pad, w - pad * 2, h - pad * 2, math_max(2, radius - 2), math_max(2, radius - 2))

    -- Subtle inner geometric lattice
    lg.setColor(accent[1], accent[2], accent[3], 0.20)
    lg.setLineWidth(1)
    local step = math_max(8, w * 0.14)
    local innerW, innerH = w - pad * 2 - 4, h - pad * 2 - 4
    for ix = -innerW * 0.5, innerW * 0.5, step do
        for iy = -innerH * 0.5, innerH * 0.5, step do
            lg.polygon("line", ix, iy - step * 0.34, ix + step * 0.28, iy, ix, iy + step * 0.34, ix - step * 0.28, iy)
        end
    end

    -- Ornate center rosette
    local cr = math_min(w, h) * 0.22
    lg.setColor(accent[1], accent[2], accent[3], 0.92)
    lg.circle("line", 0, 0, cr)
    lg.setColor(back[1] * 0.65, back[2] * 0.65, back[3] * 0.65, 1)
    lg.circle("fill", 0, 0, cr * 0.82)
    lg.setColor(accent[1], accent[2], accent[3], 0.95)
    lg.polygon("fill", 0, -cr * 0.55, cr * 0.42, 0, 0, cr * 0.55, -cr * 0.42, 0)
    lg.setColor(back[1], back[2], back[3], 1)
    lg.circle("fill", 0, 0, cr * 0.18)

    lg.setColor(accent[1], accent[2], accent[3], 0.65)
    lg.setLineWidth(1.5)
    lg.rectangle("line", -hw + pad + 2, -hh + pad + 2, w - (pad + 2) * 2, h - (pad + 2) * 2, math_max(2, radius - 3), math_max(2, radius - 3))
end

local PIP_LAYOUTS = {
    [2]  = { { 0, -0.56 }, { 0, 0.56, true } },
    [3]  = { { 0, -0.60 }, { 0, 0 }, { 0, 0.60, true } },
    [4]  = { { -0.42, -0.58 }, { 0.42, -0.58 }, { -0.42, 0.58, true }, { 0.42, 0.58, true } },
    [5]  = { { -0.42, -0.58 }, { 0.42, -0.58 }, { 0, 0 }, { -0.42, 0.58, true }, { 0.42, 0.58, true } },
    [6]  = { { -0.42, -0.58 }, { 0.42, -0.58 }, { -0.42, 0 }, { 0.42, 0 }, { -0.42, 0.58, true }, { 0.42, 0.58, true } },
    [7]  = { { -0.42, -0.58 }, { 0.42, -0.58 }, { 0, -0.28 }, { -0.42, 0 }, { 0.42, 0 }, { -0.42, 0.58, true }, { 0.42, 0.58, true } },
    [8]  = { { -0.42, -0.60 }, { 0.42, -0.60 }, { 0, -0.30 }, { -0.42, 0 }, { 0.42, 0 }, { 0, 0.30, true }, { -0.42, 0.60, true }, { 0.42, 0.60, true } },
    [9]  = { { -0.42, -0.62 }, { 0.42, -0.62 }, { -0.42, -0.21 }, { 0.42, -0.21 }, { 0, 0 }, { -0.42, 0.21, true }, { 0.42, 0.21, true }, { -0.42, 0.62, true }, { 0.42, 0.62, true } },
    [10] = { { -0.42, -0.62 }, { 0.42, -0.62 }, { 0, -0.41 }, { -0.42, -0.21 }, { 0.42, -0.21 }, { -0.42, 0.21, true }, { 0.42, 0.21, true }, { 0, 0.41, true }, { -0.42, 0.62, true }, { 0.42, 0.62, true } },
}

local function drawFaceEmblem(lg, rankStr, suit, suitCol, w, h)
    local bw, bh = w * 0.58, h * 0.56
    -- Royal portrait box
    lg.setColor(suitCol[1], suitCol[2], suitCol[3], 0.12)
    lg.rectangle("fill", -bw * 0.5, -bh * 0.5, bw, bh, 5, 5)
    lg.setLineWidth(1.5)
    lg.setColor(suitCol[1], suitCol[2], suitCol[3], 0.72)
    lg.rectangle("line", -bw * 0.5, -bh * 0.5, bw, bh, 5, 5)

    -- Stylized doublet shoulders (convex base + collar highlight)
    lg.setColor(suitCol[1], suitCol[2], suitCol[3], 0.85)
    lg.rectangle("fill", -bw * 0.34, bh * 0.16, bw * 0.68, bh * 0.30, 5, 5)

    -- Head silhouette
    lg.setColor(0.96, 0.86, 0.72, 1)
    lg.circle("fill", 0, -bh * 0.02, bw * 0.22)
    lg.setColor(0.18, 0.16, 0.18, 0.85)
    lg.setLineWidth(1.2)
    lg.circle("line", 0, -bh * 0.02, bw * 0.22)

    -- Crown / hat keyed by J/Q/K (strictly convex primitives)
    if rankStr == "K" then
        lg.setColor(0.96, 0.74, 0.10, 1)
        lg.rectangle("fill", -bw * 0.26, -bh * 0.24, bw * 0.52, bh * 0.10)
        lg.polygon("fill", -bw * 0.27, -bh * 0.22, -bw * 0.29, -bh * 0.42, -bw * 0.08, -bh * 0.22)
        lg.polygon("fill", -bw * 0.12, -bh * 0.22, 0, -bh * 0.45, bw * 0.12, -bh * 0.22)
        lg.polygon("fill", bw * 0.08, -bh * 0.22, bw * 0.29, -bh * 0.42, bw * 0.27, -bh * 0.22)
        lg.setColor(0.92, 0.22, 0.26, 1)
        lg.circle("fill", 0, -bh * 0.21, bw * 0.05)
    elseif rankStr == "Q" then
        lg.setColor(0.98, 0.80, 0.22, 1)
        lg.rectangle("fill", -bw * 0.24, -bh * 0.24, bw * 0.48, bh * 0.09)
        lg.polygon("fill", -bw * 0.24, -bh * 0.22, -bw * 0.16, -bh * 0.38, -bw * 0.02, -bh * 0.22)
        lg.polygon("fill", bw * 0.02, -bh * 0.22, bw * 0.16, -bh * 0.38, bw * 0.24, -bh * 0.22)
        lg.setColor(suitCol[1], suitCol[2], suitCol[3], 1)
        lg.circle("fill", -bw * 0.16, -bh * 0.38, bw * 0.04)
        lg.circle("fill", bw * 0.16, -bh * 0.38, bw * 0.04)
    else -- Jack
        lg.setColor(suitCol[1], suitCol[2], suitCol[3], 1)
        lg.polygon("fill", -bw * 0.26, -bh * 0.15, -bw * 0.12, -bh * 0.36, bw * 0.28, -bh * 0.30, bw * 0.22, -bh * 0.15)
        lg.setColor(0.98, 0.82, 0.22, 1)
        lg.circle("fill", bw * 0.26, -bh * 0.30, bw * 0.05)
    end

    -- Chest suit crest
    drawSuit(suit, 0, bh * 0.32, bw * 0.15, { 0.99, 0.97, 0.92, 0.96 })
end

function CardRenderer.drawPlayingCard(card, x, y, w, h, opts)
    if not (love and love.graphics and card) then
        return
    end
    opts = opts or {}
    local lg = love.graphics
    local pr, pg, pb, pa = lg.getColor()
    local prevFont = lg.getFont()
    local prevLw = lg.getLineWidth()

    w = w or 88
    h = h or 124
    local hw, hh = w * 0.5, h * 0.5
    local radius = math_max(5, math_min(w, h) * 0.085)

    local scale = opts.scale or 1
    local rot = opts.rot or 0
    local hovered = not not opts.hovered
    local selected = not not opts.selected
    local time = opts.time or (Shaders and Shaders.time) or 0
    local lift = (selected and 5 or 0) + (hovered and 4 or 0)
    local sx = (opts.shakeX or 0)
    local sy = (opts.shakeY or 0)

    local faceDown = opts.faceDown or card.faceDown or card.face_down
    local enh = normEnhancement(card.enhancement)
    local edition = normEdition(card.edition)
    local seal = normSeal(card.seal)
    local debuffed = card.debuffed or card.disabled

    lg.push()
    lg.translate(x + sx, y + sy)
    lg.rotate(rot)
    lg.scale(scale, scale)

    -- Soft contact drop shadow (shifts slightly for 3D lift)
    lg.setColor(0, 0, 0, 0.32 + (hovered and 0.08 or 0))
    lg.rectangle("fill", -hw + 2 + lift * 0.4, -hh + 5 + lift, w, h, radius, radius)

    -- Highlight pulsing golden halo when scoring!
    if opts.highlightScore then
        local pulse = 0.65 + 0.35 * math_sin(time * 12)
        lg.setColor(1.0, 0.84, 0.22, 0.72 * pulse)
        lg.rectangle("fill", -hw - 5, -hh - 5, w + 10, h + 10, radius + 3, radius + 3)
    elseif selected then
        lg.setColor(1.0, 0.86, 0.32, 0.62)
        lg.rectangle("fill", -hw - 3, -hh - 3, w + 6, h + 6, radius + 2, radius + 2)
    end

    if faceDown then
        drawCardBack(lg, w, h, radius, opts)
        lg.pop()
        if prevFont then lg.setFont(prevFont) end
        lg.setLineWidth(prevLw)
        lg.setColor(pr, pg, pb, pa)
        return
    end

    -- Enhancement base palette
    local baseCol = { 0.973, 0.965, 0.941, 1 } -- Warm ivory parchment
    local borderCol = { 0.76, 0.73, 0.67, 1 }
    if enh == "bonus" then
        baseCol = { 0.88, 0.95, 1.00, 1 }
        borderCol = { 0.14, 0.60, 0.98, 1 }
    elseif enh == "mult" then
        baseCol = { 1.00, 0.90, 0.89, 1 }
        borderCol = { 0.96, 0.33, 0.30, 1 }
    elseif enh == "wild" then
        baseCol = { 0.98, 0.96, 0.99, 1 }
        borderCol = { 0.72, 0.36, 0.92, 1 }
    elseif enh == "glass" then
        baseCol = { 0.83, 0.95, 0.99, 0.86 }
        borderCol = { 0.48, 0.88, 0.99, 1 }
    elseif enh == "steel" then
        baseCol = { 0.74, 0.78, 0.83, 1 }
        borderCol = { 0.38, 0.44, 0.50, 1 }
    elseif enh == "stone" then
        baseCol = { 0.55, 0.57, 0.60, 1 }
        borderCol = { 0.34, 0.36, 0.39, 1 }
    elseif enh == "gold" then
        baseCol = { 0.98, 0.84, 0.36, 1 }
        borderCol = { 0.76, 0.50, 0.04, 1 }
    elseif enh == "lucky" then
        baseCol = { 0.91, 0.98, 0.91, 1 }
        borderCol = { 0.20, 0.72, 0.42, 1 }
    end

    -- Subtle 3D card edge thickness
    lg.setColor(borderCol[1] * 0.72, borderCol[2] * 0.72, borderCol[3] * 0.72, 1)
    lg.rectangle("fill", -hw, -hh + 2.5, w, h, radius, radius)

    -- Card base body
    lg.setColor(baseCol[1], baseCol[2], baseCol[3], baseCol[4] or 1)
    lg.rectangle("fill", -hw, -hh, w, h, radius, radius)

    -- Enhancement surface embellishments
    if enh == "mult" then
        lg.setColor(0.98, 0.35, 0.32, 0.14)
        for i = -2, 3 do
            local lx = i * (w * 0.26)
            lg.polygon("fill", lx, -hh + 2, lx + w * 0.11, -hh + 2, lx - w * 0.20, hh - 2, lx - w * 0.31, hh - 2)
        end
    elseif enh == "bonus" then
        lg.setColor(0.05, 0.58, 1.0, 0.16)
        lg.polygon("fill", 0, -hh + 8, hw - 8, 0, 0, hh - 8, -hw + 8, 0)
        lg.setColor(0.05, 0.58, 1.0, 0.55)
        lg.circle("fill", hw - 10, -hh + 10, 4)
        lg.circle("fill", -hw + 10, hh - 10, 4)
    elseif enh == "wild" then
        local cList = {
            { 0.96, 0.32, 0.32, 0.85 },
            { 0.96, 0.76, 0.12, 0.85 },
            { 0.22, 0.78, 0.52, 0.85 },
            { 0.18, 0.60, 0.98, 0.85 },
        }
        lg.setLineWidth(2.6)
        for i = 1, 4 do
            lg.setColor(cList[i])
            local a = -hw + 4 + (i - 1) * (w * 0.23)
            lg.line(a, -hh + 4, a + w * 0.20, -hh + 4)
            lg.line(a, hh - 4, a + w * 0.20, hh - 4)
        end
    elseif enh == "glass" then
        lg.setColor(1, 1, 1, 0.55)
        lg.polygon("fill", -hw + 6, -hh + 4, -hw + 22, -hh + 4, -hw + 4, -hh + 34)
        lg.polygon("fill", -hw + 28, -hh + 4, -hw + 40, -hh + 4, -hw + 4, hh - 12, -hw + 4, hh - 28)
        lg.setColor(0.68, 0.95, 1.0, 0.32)
        lg.polygon("fill", hw - 26, hh - 4, hw - 4, hh - 4, hw - 4, hh - 38)
    elseif enh == "steel" then
        lg.setColor(1, 1, 1, 0.22)
        lg.rectangle("fill", -hw + 4, -hh * 0.35, w - 8, h * 0.22)
        lg.setColor(0.32, 0.36, 0.42, 0.88)
        local rOff = 8
        lg.circle("fill", -hw + rOff, -hh + rOff, 2.5)
        lg.circle("fill", hw - rOff, -hh + rOff, 2.5)
        lg.circle("fill", -hw + rOff, hh - rOff, 2.5)
        lg.circle("fill", hw - rOff, hh - rOff, 2.5)
    elseif enh == "gold" then
        lg.setColor(1.0, 0.97, 0.72, 0.52)
        lg.polygon("fill", -hw + 12, -hh + 3, -hw + 32, -hh + 3, -hw + 4, hh - 3, -hw + 2, hh - 18)
        lg.setColor(0.82, 0.56, 0.04, 0.35)
        lg.rectangle("line", -hw + 5, -hh + 5, w - 10, h - 10, math_max(2, radius - 3), math_max(2, radius - 3))
    elseif enh == "lucky" then
        lg.setColor(0.18, 0.72, 0.40, 0.16)
        lg.circle("fill", 0, 0, math_min(w, h) * 0.34)
        lg.setColor(0.95, 0.76, 0.10, 0.75)
        lg.setLineWidth(1.8)
        lg.rectangle("line", -hw + 4, -hh + 4, w - 8, h - 8, math_max(2, radius - 2), math_max(2, radius - 2))
    end

    -- Stone card: rugged rock slab with no rank/suit!
    if enh == "stone" then
        lg.setColor(0.42, 0.44, 0.48, 0.85)
        lg.polygon("fill", -hw + 4, -hh + 4, hw - 18, -hh + 6, hw - 4, hh - 20, -hw + 14, hh - 4)
        lg.setColor(0.28, 0.30, 0.33, 0.90)
        lg.setLineWidth(1.8)
        lg.line(-hw + 12, -hh + 18, -8, -6, 6, 4, 24, -14)
        lg.line(-8, -6, -16, 22, -4, 38)
        lg.line(6, 4, 18, 28, hw - 10, 34)
        drawCenteredText(lg, "+50", 0, -6, getFont(math_floor(w * 0.28), true), { 0.96, 0.97, 0.99, 1 }, 0.6)
        drawCenteredText(lg, "STONE", 0, h * 0.16, getFont(math_floor(w * 0.13), true), { 0.80, 0.84, 0.88, 1 }, 0.45)
    else
        local suit = normSuit(card.suit)
        local rankStr, rankNum = normRank(card.rank or card.value)
        local suitPalette = opts.highContrast and SUIT_COLORS_HC or SUIT_COLORS_STD
        local suitCol = suitPalette[suit] or suitPalette.spades

        -- Inner subtle border
        lg.setLineWidth(1.2)
        lg.setColor(suitCol[1], suitCol[2], suitCol[3], enh == "none" and 0.14 or 0.30)
        lg.rectangle("line", -hw + 4.5, -hh + 4.5, w - 9, h - 9, math_max(2, radius - 3), math_max(2, radius - 3))

        -- Corner rank + mini suit (top-left)
        local rankFont = getFont(math_max(11, math_floor(w * 0.21)), true)
        lg.setFont(rankFont)
        local rx = -hw + w * 0.135
        local ry = -hh + h * 0.085
        local rw = rankFont:getWidth(rankStr)
        lg.setColor(suitCol[1], suitCol[2], suitCol[3], 1)
        lg.print(rankStr, rx - rw * 0.5, ry - rankFont:getHeight() * 0.35)
        lg.print(rankStr, rx - rw * 0.5 + 0.5, ry - rankFont:getHeight() * 0.35)
        drawSuit(suit, rx, ry + rankFont:getHeight() * 0.68, w * 0.068, suitCol)

        -- Bottom-right inverted corner rank + suit
        lg.push()
        lg.rotate(math_pi)
        lg.setFont(rankFont)
        lg.setColor(suitCol[1], suitCol[2], suitCol[3], 1)
        lg.print(rankStr, rx - rw * 0.5, ry - rankFont:getHeight() * 0.35)
        lg.print(rankStr, rx - rw * 0.5 + 0.5, ry - rankFont:getHeight() * 0.35)
        drawSuit(suit, rx, ry + rankFont:getHeight() * 0.68, w * 0.068, suitCol)
        lg.pop()

        -- Center artwork
        if rankNum == 14 then
            -- Ornate oversized Ace emblem
            lg.setColor(suitCol[1], suitCol[2], suitCol[3], 0.14)
            lg.circle("fill", 0, 0, w * 0.28)
            lg.setColor(suitCol[1], suitCol[2], suitCol[3], 0.50)
            lg.setLineWidth(1.6)
            lg.circle("line", 0, 0, w * 0.28)
            drawSuit(suit, 0, 0, w * 0.23, suitCol)
        elseif rankNum >= 11 and rankNum <= 13 then
            drawFaceEmblem(lg, rankStr, suit, suitCol, w, h)
        else
            local layout = PIP_LAYOUTS[rankNum]
            if layout then
                local pipSize = w * 0.092
                if rankNum >= 9 then pipSize = w * 0.080 end
                for i = 1, #layout do
                    local p = layout[i]
                    local px = p[1] * w * 0.48
                    local py = p[2] * h * 0.48
                    if p[3] then
                        lg.push()
                        lg.translate(px, py)
                        lg.rotate(math_pi)
                        drawSuit(suit, 0, 0, pipSize, suitCol)
                        lg.pop()
                    else
                        drawSuit(suit, px, py, pipSize, suitCol)
                    end
                end
            else
                drawSuit(suit, 0, 0, w * 0.20, suitCol)
            end
        end
    end

    -- Outer crisp border
    lg.setLineWidth(hovered and 2.4 or 1.8)
    lg.setColor(hovered and 1 or borderCol[1], hovered and 0.90 or borderCol[2], hovered and 0.35 or borderCol[3], 1)
    lg.rectangle("line", -hw + 0.5, -hh + 0.5, w - 1, h - 1, radius, radius)

    -- Wax seal medallion
    if seal then
        drawSealMedallion(lg, seal, hw - w * 0.19, hh - h * 0.20, math_max(6.5, w * 0.105))
    end

    -- Edition sheen shader overlay
    if edition ~= "none" and edition ~= "negative" then
        applyEditionOverlay(lg, edition, w, h, radius, time, rot * 2.2)
    elseif edition == "negative" then
        lg.setColor(0.10, 0.12, 0.22, 0.34)
        lg.rectangle("fill", -hw + 1, -hh + 1, w - 2, h - 2, radius, radius)
    end

    -- Debuffed X overlay
    if debuffed then
        drawDebuffX(lg, w, h, radius)
    elseif opts.dimmed then
        lg.setColor(0, 0, 0, 0.42)
        lg.rectangle("fill", -hw, -hh, w, h, radius, radius)
    end

    lg.pop()
    if prevFont then lg.setFont(prevFont) end
    lg.setLineWidth(prevLw)
    lg.setColor(pr, pg, pb, pa)
end

-- Stylized Joker motif library (25+ custom procedural vector emblems!)
local function drawJokerMotif(lg, motif, cx, cy, r, accent, primary, time)
    local m = string.lower(tostring(motif or "jester"))

    if m:find("banana", 1, true) or m:find("gros", 1, true) or m:find("cavendish", 1, true) then
        -- Curved gleaming yellow banana
        lg.setColor(0.98, 0.85, 0.14, 1)
        lg.setLineWidth(r * 0.48)
        local pts = {}
        for i = 0, 12 do
            local a = -0.35 + (i / 12) * 2.25
            pts[#pts + 1] = cx + math_cos(a) * r * 0.72 - r * 0.18
            pts[#pts + 1] = cy + math_sin(a) * r * 0.62 - r * 0.10
        end
        lg.line(pts)
        lg.setColor(0.32, 0.22, 0.06, 1)
        lg.circle("fill", pts[1], pts[2], r * 0.14)
        lg.circle("fill", pts[#pts - 1], pts[#pts], r * 0.12)
        lg.setColor(1.0, 0.96, 0.56, 0.7)
        lg.setLineWidth(r * 0.12)
        lg.line(pts[5], pts[6], pts[13], pts[14])

    elseif m:find("blueprint", 1, true) then
        -- Technical drafting grid + mini blueprint card
        lg.setColor(0.08, 0.34, 0.78, 1)
        lg.rectangle("fill", cx - r, cy - r * 0.85, r * 2, r * 1.7, 4, 4)
        lg.setColor(0.68, 0.88, 1.0, 0.42)
        lg.setLineWidth(1)
        for i = -3, 3 do
            lg.line(cx + i * r * 0.28, cy - r * 0.8, cx + i * r * 0.28, cy + r * 0.8)
        end
        for j = -2, 2 do
            lg.line(cx - r * 0.92, cy + j * r * 0.30, cx + r * 0.92, cy + j * r * 0.30)
        end
        lg.setColor(1, 1, 1, 0.95)
        lg.setLineWidth(2)
        lg.rectangle("line", cx - r * 0.44, cy - r * 0.56, r * 0.88, r * 1.12, 3, 3)
        lg.line(cx - r * 0.24, cy - r * 0.10, cx + r * 0.24, cy - r * 0.10)
        lg.line(cx - r * 0.24, cy + r * 0.18, cx + r * 0.12, cy + r * 0.18)

    elseif m:find("brainstorm", 1, true) or m:find("lightning", 1, true) then
        -- Electric glowing idea bolt (2 convex triangles)
        lg.setColor(1.0, 0.90, 0.28, 0.30)
        lg.circle("fill", cx, cy, r * 0.88)
        lg.setColor(1.0, 0.86, 0.14, 1)
        lg.polygon("fill", cx + r * 0.16, cy - r * 0.86, cx - r * 0.46, cy + r * 0.08, cx + r * 0.12, cy + r * 0.08)
        lg.polygon("fill", cx - r * 0.12, cy - r * 0.10, cx + r * 0.48, cy - r * 0.10, cx - r * 0.18, cy + r * 0.86)

    elseif m:find("crown", 1, true) or m:find("baron", 1, true) or m:find("triboulet", 1, true) or m:find("king", 1, true) then
        -- Royal gleaming gold crown (convex base + 3 convex spikes)
        lg.setColor(0.98, 0.78, 0.12, 1)
        lg.rectangle("fill", cx - r * 0.82, cy + r * 0.04, r * 1.64, r * 0.48, 3, 3)
        lg.polygon("fill", cx - r * 0.82, cy + r * 0.08, cx - r * 0.90, cy - r * 0.40, cx - r * 0.28, cy + r * 0.08)
        lg.polygon("fill", cx - r * 0.38, cy + r * 0.08, cx, cy - r * 0.64, cx + r * 0.38, cy + r * 0.08)
        lg.polygon("fill", cx + r * 0.28, cy + r * 0.08, cx + r * 0.90, cy - r * 0.40, cx + r * 0.82, cy + r * 0.08)
        lg.setColor(0.96, 0.25, 0.28, 1)
        lg.circle("fill", cx, cy + r * 0.26, r * 0.16)
        lg.setColor(0.18, 0.68, 0.98, 1)
        lg.circle("fill", cx - r * 0.46, cy + r * 0.28, r * 0.11)
        lg.circle("fill", cx + r * 0.46, cy + r * 0.28, r * 0.11)

    elseif m:find("ice", 1, true) or m:find("cream", 1, true) then
        -- Waffle cone + pastel scoops + cherry
        lg.setColor(0.84, 0.58, 0.26, 1)
        lg.polygon("fill", cx - r * 0.42, cy + r * 0.02, cx + r * 0.42, cy + r * 0.02, cx, cy + r * 0.88)
        lg.setColor(0.98, 0.68, 0.80, 1)
        lg.circle("fill", cx, cy - r * 0.10, r * 0.42)
        lg.setColor(0.98, 0.96, 0.88, 1)
        lg.circle("fill", cx, cy - r * 0.46, r * 0.34)
        lg.setColor(0.96, 0.20, 0.26, 1)
        lg.circle("fill", cx + r * 0.10, cy - r * 0.78, r * 0.13)

    elseif m:find("constell", 1, true) or m:find("star", 1, true) then
        -- Starfield constellation diagram
        local pts = {
            { -0.62, -0.40 }, { -0.18, -0.62 }, { 0.32, -0.22 },
            { 0.68, -0.50 }, { 0.14, 0.32 }, { -0.46, 0.52 },
        }
        lg.setColor(0.68, 0.86, 1.0, 0.68)
        lg.setLineWidth(1.6)
        for i = 1, #pts - 1 do
            lg.line(cx + pts[i][1] * r, cy + pts[i][2] * r, cx + pts[i + 1][1] * r, cy + pts[i + 1][2] * r)
        end
        for i = 1, #pts do
            local sx, sy = cx + pts[i][1] * r, cy + pts[i][2] * r
            lg.setColor(1, 0.96, 0.72, 1)
            lg.circle("fill", sx, sy, i % 2 == 0 and r * 0.12 or r * 0.09)
        end

    elseif m:find("camera", 1, true) or m:find("photo", 1, true) then
        -- Retro camera body & glassy lens
        lg.setColor(0.20, 0.24, 0.30, 1)
        lg.rectangle("fill", cx - r * 0.86, cy - r * 0.48, r * 1.72, r * 1.08, 6, 6)
        lg.setColor(0.88, 0.90, 0.94, 1)
        lg.rectangle("fill", cx - r * 0.34, cy - r * 0.68, r * 0.68, r * 0.22, 3, 3)
        lg.setColor(0.96, 0.32, 0.30, 1)
        lg.circle("fill", cx + r * 0.58, cy - r * 0.26, r * 0.10)
        lg.setColor(0.10, 0.52, 0.86, 1)
        lg.circle("fill", cx, cy + r * 0.06, r * 0.38)
        lg.setColor(0.72, 0.92, 1.0, 0.85)
        lg.circle("fill", cx - r * 0.12, cy - r * 0.06, r * 0.11)

    elseif m:find("bull", 1, true) then
        -- Geometric bull head & ivory horns
        lg.setColor(0.96, 0.94, 0.86, 1)
        lg.polygon("fill", cx - r * 0.42, cy - r * 0.26, cx - r * 0.92, cy - r * 0.66, cx - r * 0.56, cy - r * 0.02)
        lg.polygon("fill", cx + r * 0.42, cy - r * 0.26, cx + r * 0.92, cy - r * 0.66, cx + r * 0.56, cy - r * 0.02)
        lg.setColor(0.42, 0.26, 0.18, 1)
        lg.polygon("fill", cx - r * 0.52, cy - r * 0.26, cx + r * 0.52, cy - r * 0.26, cx + r * 0.34, cy + r * 0.62, cx - r * 0.34, cy + r * 0.62)
        lg.setColor(0.96, 0.76, 0.18, 1)
        lg.setLineWidth(2.4)
        lg.circle("line", cx, cy + r * 0.60, r * 0.17)

    elseif m:find("mask", 1, true) or m:find("sock", 1, true) or m:find("buskin", 1, true) then
        -- Comedy & Tragedy theater masks
        lg.setColor(0.98, 0.96, 0.90, 1)
        lg.ellipse("fill", cx - r * 0.34, cy - r * 0.10, r * 0.40, r * 0.52)
        lg.setColor(0.22, 0.20, 0.26, 1)
        lg.ellipse("fill", cx + r * 0.34, cy + r * 0.14, r * 0.40, r * 0.52)
        lg.setColor(0.14, 0.14, 0.18, 1)
        lg.circle("fill", cx - r * 0.46, cy - r * 0.20, r * 0.07)
        lg.circle("fill", cx - r * 0.22, cy - r * 0.20, r * 0.07)
        lg.arc("line", "open", cx - r * 0.34, cy - r * 0.02, r * 0.18, 0.2, math_pi - 0.2)
        lg.setColor(0.98, 0.96, 0.90, 1)
        lg.circle("fill", cx + r * 0.22, cy + r * 0.04, r * 0.07)
        lg.circle("fill", cx + r * 0.46, cy + r * 0.04, r * 0.07)
        lg.arc("line", "open", cx + r * 0.34, cy + r * 0.40, r * 0.18, math_pi + 0.2, math_pi * 2 - 0.2)

    elseif m:find("egg", 1, true) then
        lg.setColor(0.99, 0.95, 0.84, 1)
        lg.ellipse("fill", cx, cy + r * 0.06, r * 0.56, r * 0.72)
        lg.setColor(1, 1, 1, 0.65)
        lg.ellipse("fill", cx - r * 0.18, cy - r * 0.18, r * 0.14, r * 0.24)
        lg.setColor(0.86, 0.74, 0.48, 0.65)
        lg.setLineWidth(1.8)
        lg.ellipse("line", cx, cy + r * 0.06, r * 0.56, r * 0.72)

    elseif m:find("sword", 1, true) or m:find("swash", 1, true) or m:find("dagger", 1, true) then
        -- Crossed sabers
        lg.setLineWidth(r * 0.18)
        lg.setColor(0.84, 0.90, 0.96, 1)
        lg.line(cx - r * 0.68, cy - r * 0.68, cx + r * 0.68, cy + r * 0.68)
        lg.line(cx + r * 0.68, cy - r * 0.68, cx - r * 0.68, cy + r * 0.68)
        lg.setColor(0.96, 0.74, 0.14, 1)
        lg.circle("fill", cx, cy, r * 0.20)

    elseif m:find("dice", 1, true) or m:find("oops", 1, true) then
        lg.push()
        lg.translate(cx, cy)
        lg.rotate(-0.22)
        lg.setColor(0.20, 0.78, 0.48, 1)
        lg.rectangle("fill", -r * 0.62, -r * 0.62, r * 1.24, r * 1.24, 6, 6)
        lg.setColor(1, 1, 1, 1)
        lg.setLineWidth(2)
        lg.rectangle("line", -r * 0.62, -r * 0.62, r * 1.24, r * 1.24, 6, 6)
        local pr = r * 0.12
        lg.circle("fill", -r * 0.30, -r * 0.32, pr)
        lg.circle("fill", r * 0.30, -r * 0.32, pr)
        lg.circle("fill", -r * 0.30, 0, pr)
        lg.circle("fill", r * 0.30, 0, pr)
        lg.circle("fill", -r * 0.30, r * 0.32, pr)
        lg.circle("fill", r * 0.30, r * 0.32, pr)
        lg.pop()

    elseif m:find("fire", 1, true) or m:find("flame", 1, true) or m:find("camp", 1, true) then
        local flick = math_sin((time or 0) * 8) * r * 0.06
        lg.setColor(0.98, 0.34, 0.14, 1)
        lg.circle("fill", cx, cy + r * 0.22, r * 0.52)
        lg.polygon("fill", cx - r * 0.50, cy + r * 0.22, cx + flick, cy - r * 0.82, cx + r * 0.50, cy + r * 0.22)
        lg.polygon("fill", cx - r * 0.52, cy + r * 0.30, cx - r * 0.34, cy - r * 0.32, cx - r * 0.02, cy + r * 0.24)
        lg.polygon("fill", cx + r * 0.02, cy + r * 0.24, cx + r * 0.38, cy - r * 0.26, cx + r * 0.52, cy + r * 0.30)
        lg.setColor(1.0, 0.82, 0.18, 1)
        lg.circle("fill", cx, cy + r * 0.30, r * 0.30)
        lg.polygon("fill", cx - r * 0.29, cy + r * 0.30, cx - flick * 0.5, cy - r * 0.38, cx + r * 0.29, cy + r * 0.30)

    elseif m:find("coin", 1, true) or m:find("money", 1, true) or m:find("gold", 1, true) or m:find("midas", 1, true) then
        lg.setColor(0.96, 0.72, 0.06, 1)
        lg.circle("fill", cx, cy, r * 0.72)
        lg.setColor(0.70, 0.46, 0.02, 1)
        lg.setLineWidth(2.4)
        lg.circle("line", cx, cy, r * 0.54)
        drawCenteredText(lg, "$", cx, cy, getFont(math_max(12, math_floor(r * 0.92)), true), { 0.48, 0.30, 0.02, 1 })

    elseif m:find("rocket", 1, true) or m:find("space", 1, true) then
        lg.push()
        lg.translate(cx, cy)
        lg.rotate(-0.55)
        lg.setColor(0.96, 0.38, 0.14, 1)
        lg.polygon("fill", -r * 0.20, r * 0.54, 0, r * 0.92, r * 0.20, r * 0.54)
        lg.setColor(0.96, 0.96, 0.98, 1)
        lg.polygon("fill", 0, -r * 0.84, r * 0.30, -r * 0.18, r * 0.28, r * 0.54, -r * 0.28, r * 0.54, -r * 0.30, -r * 0.18)
        lg.setColor(0.96, 0.28, 0.28, 1)
        lg.polygon("fill", -r * 0.28, r * 0.20, -r * 0.52, r * 0.58, -r * 0.28, r * 0.54)
        lg.polygon("fill", r * 0.28, r * 0.20, r * 0.52, r * 0.58, r * 0.28, r * 0.54)
        lg.setColor(0.18, 0.68, 0.98, 1)
        lg.circle("fill", 0, -r * 0.10, r * 0.16)
        lg.pop()

    elseif m:find("heart", 1, true) or m:find("lusty", 1, true) then
        drawSuit("hearts", cx, cy, r * 0.86, { 0.96, 0.26, 0.32, 1 })
    elseif m:find("diamond", 1, true) or m:find("greedy", 1, true) then
        drawSuit("diamonds", cx, cy, r * 0.88, { 0.98, 0.58, 0.08, 1 })
    elseif m:find("spade", 1, true) or m:find("wrath", 1, true) then
        drawSuit("spades", cx, cy, r * 0.88, { 0.16, 0.20, 0.28, 1 })
    elseif m:find("club", 1, true) or m:find("glut", 1, true) then
        drawSuit("clubs", cx, cy, r * 0.88, { 0.08, 0.64, 0.56, 1 })

    elseif m:find("chip", 1, true) or m:find("banner", 1, true) or m:find("stunt", 1, true) then
        -- Stacked poker chips
        for i = 2, 0, -1 do
            local oy = (i - 1) * r * 0.28
            lg.setColor(i == 0 and { 0.08, 0.62, 1.0, 1 } or (i == 1 and { 0.96, 0.32, 0.30, 1 } or { 0.96, 0.74, 0.10, 1 }))
            lg.ellipse("fill", cx, cy + oy, r * 0.66, r * 0.34)
            lg.setColor(1, 1, 1, 0.85)
            lg.setLineWidth(1.5)
            lg.ellipse("line", cx, cy + oy, r * 0.50, r * 0.24)
        end

    elseif m:find("gem", 1, true) or m:find("bloodstone", 1, true) or m:find("onyx", 1, true) or m:find("arrow", 1, true) then
        lg.setColor(accent[1], accent[2], accent[3], 1)
        lg.polygon("fill", cx, cy - r * 0.82, cx + r * 0.64, cy - r * 0.20, cx + r * 0.38, cy + r * 0.74, cx - r * 0.38, cy + r * 0.74, cx - r * 0.64, cy - r * 0.20)
        lg.setColor(1, 1, 1, 0.38)
        lg.polygon("fill", cx, cy - r * 0.82, cx + r * 0.26, cy - r * 0.20, cx - r * 0.26, cy - r * 0.20)

    elseif m:find("card", 1, true) or m:find("half", 1, true) or m:find("stencil", 1, true) or m:find("abstract", 1, true) then
        -- Overlapping miniature playing cards
        lg.push()
        lg.translate(cx - r * 0.18, cy)
        lg.rotate(-0.22)
        lg.setColor(0.98, 0.97, 0.94, 1)
        lg.rectangle("fill", -r * 0.38, -r * 0.56, r * 0.76, r * 1.12, 4, 4)
        lg.setColor(accent[1], accent[2], accent[3], 1)
        lg.rectangle("line", -r * 0.38, -r * 0.56, r * 0.76, r * 1.12, 4, 4)
        lg.pop()
        lg.push()
        lg.translate(cx + r * 0.20, cy + r * 0.04)
        lg.rotate(0.18)
        lg.setColor(0.98, 0.97, 0.94, 1)
        lg.rectangle("fill", -r * 0.38, -r * 0.56, r * 0.76, r * 1.12, 4, 4)
        lg.setColor(0.82, 0.26, 0.28, 0.85)
        lg.rectangle("line", -r * 0.38, -r * 0.56, r * 0.76, r * 1.12, 4, 4)
        drawSuit("hearts", 0, 0, r * 0.26, { 0.96, 0.28, 0.32, 1 })
        lg.pop()

    else
        -- Iconic classic Balatro Jester / Jimbo illustration!
        -- Two-pronged colorful jester hat
        lg.setColor(0.96, 0.31, 0.28, 1)
        lg.polygon("fill", cx - r * 0.10, cy - r * 0.26, cx - r * 0.86, cy - r * 0.58, cx - r * 0.50, cy - r * 0.02)
        lg.setColor(0.06, 0.56, 0.96, 1)
        lg.polygon("fill", cx + r * 0.10, cy - r * 0.26, cx + r * 0.86, cy - r * 0.58, cx + r * 0.50, cy - r * 0.02)
        -- Bells on tips
        lg.setColor(0.98, 0.80, 0.16, 1)
        lg.circle("fill", cx - r * 0.86, cy - r * 0.58, r * 0.15)
        lg.circle("fill", cx + r * 0.86, cy - r * 0.58, r * 0.15)
        -- Ruff collar (3 convex triangles)
        lg.setColor(0.98, 0.96, 0.90, 1)
        lg.polygon("fill", cx - r * 0.62, cy + r * 0.42, cx - r * 0.28, cy + r * 0.74, cx, cy + r * 0.42)
        lg.polygon("fill", cx - r * 0.26, cy + r * 0.42, cx, cy + r * 0.74, cx + r * 0.26, cy + r * 0.42)
        lg.polygon("fill", cx, cy + r * 0.42, cx + r * 0.28, cy + r * 0.74, cx + r * 0.62, cy + r * 0.42)
        -- Cheerful painted face
        lg.setColor(0.98, 0.95, 0.88, 1)
        lg.circle("fill", cx, cy + r * 0.06, r * 0.44)
        -- Eyes & big smile
        lg.setColor(0.14, 0.16, 0.20, 1)
        lg.circle("fill", cx - r * 0.16, cy - r * 0.04, r * 0.07)
        lg.circle("fill", cx + r * 0.16, cy - r * 0.04, r * 0.07)
        lg.setColor(0.96, 0.26, 0.28, 1)
        lg.setLineWidth(2.2)
        lg.arc("line", "open", cx, cy + r * 0.04, r * 0.24, 0.22, math_pi - 0.22)
        lg.circle("fill", cx, cy + r * 0.08, r * 0.07)
        -- Hat brim
        lg.setColor(primary[1], primary[2], primary[3], 1)
        lg.rectangle("fill", cx - r * 0.44, cy - r * 0.36, r * 0.88, r * 0.16, 4, 4)
    end
end

function CardRenderer.drawJoker(jokerInstance, jokerDef, x, y, w, h, opts)
    if not (love and love.graphics) then
        return
    end
    opts = opts or {}
    local def = jokerDef or jokerInstance or {}
    local inst = jokerInstance or {}

    local lg = love.graphics
    local pr, pg, pb, pa = lg.getColor()
    local prevFont = lg.getFont()
    local prevLw = lg.getLineWidth()

    w = w or 90
    h = h or 126
    local hw, hh = w * 0.5, h * 0.5
    local radius = math_max(6, math_min(w, h) * 0.085)

    local scale = opts.scale or 1
    local rot = opts.rot or 0
    local time = opts.time or (Shaders and Shaders.time) or 0
    local hovered = not not opts.hovered
    local selected = not not opts.selected

    local rarityKey = string.lower(tostring(def.rarity or inst.rarity or "common"))
    local rarityCol = RARITY_COLORS[rarityKey] or RARITY_COLORS.common
    local bgCol = def.bg or def.color or { 0.94, 0.93, 0.88, 1 }
    local accentCol = def.accent or rarityCol
    local edition = normEdition(inst.edition or def.edition)
    local disabled = inst.disabled or inst.debuffed or opts.disabled

    lg.push()
    lg.translate(x + (opts.shakeX or 0), y + (opts.shakeY or 0))
    lg.rotate(rot)
    lg.scale(scale, scale)

    -- Drop shadow
    lg.setColor(0, 0, 0, hovered and 0.46 or 0.34)
    lg.rectangle("fill", -hw + 2, -hh + 6 + (hovered and 3 or 0), w, h, radius, radius)

    if opts.highlightScore or selected then
        local pulse = 0.65 + 0.35 * math_sin(time * 12)
        lg.setColor(1.0, 0.84, 0.22, 0.72 * pulse)
        lg.rectangle("fill", -hw - 4, -hh - 4, w + 8, h + 8, radius + 3, radius + 3)
    end

    -- 3D bottom lip in rarity color
    lg.setColor(rarityCol[1] * 0.58, rarityCol[2] * 0.58, rarityCol[3] * 0.58, 1)
    lg.rectangle("fill", -hw, -hh + 3, w, h, radius, radius)

    -- Outer frame
    lg.setColor(edition == "negative" and { 0.14, 0.12, 0.22, 1 } or bgCol)
    lg.rectangle("fill", -hw, -hh, w, h, radius, radius)

    -- Top stylized illustration window
    local pad = 5
    local artH = h * 0.64
    local artBg = def.artBg or { rarityCol[1] * 0.22 + 0.14, rarityCol[2] * 0.22 + 0.14, rarityCol[3] * 0.22 + 0.16, 1 }
    if edition == "negative" then
        artBg = { 0.08, 0.08, 0.14, 1 }
    end
    lg.setColor(artBg[1], artBg[2], artBg[3], 1)
    lg.rectangle("fill", -hw + pad, -hh + pad + 12, w - pad * 2, artH, 5, 5)

    -- Subtle inner radial spotlight behind motif
    lg.setColor(accentCol[1], accentCol[2], accentCol[3], 0.22)
    lg.circle("fill", 0, -hh + pad + 12 + artH * 0.5, math_min(w, artH) * 0.42)

    -- Header tag
    local rLabel = rarityKey == "legendary" and "LEGEND" or string.upper(rarityKey)
    drawCenteredText(lg, rLabel, 0, -hh + 9, getFont(math_max(8, math_floor(w * 0.095)), true), rarityCol)

    -- Custom motif illustration
    local motif = def.motif or def.id or def.name or "jester"
    drawJokerMotif(lg, motif, 0, -hh + pad + 12 + artH * 0.5, math_min(w * 0.34, artH * 0.40), accentCol, rarityCol, time)

    -- Decorative frame corner pips
    lg.setColor(rarityCol[1], rarityCol[2], rarityCol[3], 0.85)
    lg.circle("fill", -hw + pad + 4, -hh + pad + 16, 2)
    lg.circle("fill", hw - pad - 4, -hh + pad + 16, 2)
    lg.circle("fill", -hw + pad + 4, -hh + pad + 8 + artH, 2)
    lg.circle("fill", hw - pad - 4, -hh + pad + 8 + artH, 2)

    -- Bottom title banner
    local bannerY = -hh + pad + 16 + artH
    local bannerH = hh - bannerY - pad
    lg.setColor(rarityCol[1], rarityCol[2], rarityCol[3], 0.96)
    lg.rectangle("fill", -hw + pad, bannerY, w - pad * 2, math_max(18, bannerH), 4, 4)

    local name = tostring(def.name or def.id or "Joker")
    local nameFont = fitFont(name, w - pad * 2 - 6, math_max(10, math_floor(w * 0.135)), 8, true)
    drawCenteredText(lg, name, 0, bannerY + math_max(18, bannerH) * 0.5 - 0.5, nameFont, { 1, 1, 1, 1 }, 0.45)

    -- Outer rarity border trim
    lg.setLineWidth(hovered and 2.8 or 2.2)
    lg.setColor(hovered and { 1, 0.90, 0.35, 1 } or rarityCol)
    lg.rectangle("line", -hw + 0.5, -hh + 0.5, w - 1, h - 1, radius, radius)

    -- Edition sheen
    if edition ~= "none" and edition ~= "negative" then
        applyEditionOverlay(lg, edition, w, h, radius, time, rot * 2.2)
    end

    if disabled then
        drawDebuffX(lg, w, h, radius)
    end

    lg.pop()
    if prevFont then lg.setFont(prevFont) end
    lg.setLineWidth(prevLw)
    lg.setColor(pr, pg, pb, pa)
end

local function drawConsumableMotif(lg, kind, consDef, cx, cy, r, time)
    local id = string.lower(tostring(consDef.id or consDef.name or ""))
    if kind == "planet" then
        local style = PLANET_STYLES[id] or { c1 = { 0.36, 0.72, 0.96 }, c2 = { 0.18, 0.34, 0.72 }, ring = false }
        -- Twinkling starfield
        for i = 1, 14 do
            local sx = cx + math_sin(i * 12.9898) * r * 1.15
            local sy = cy + math_cos(i * 78.233) * r * 1.05
            local tw = 0.5 + 0.5 * math_sin(time * 2.6 + i * 1.7)
            lg.setColor(1, 0.98, 0.90, 0.35 + 0.55 * tw)
            lg.circle("fill", sx, sy, i % 3 == 0 and 1.8 or 1.1)
        end
        -- Back ring half
        if style.ring then
            lg.push()
            lg.translate(cx, cy)
            lg.rotate(-0.32)
            lg.setColor(style.rc[1], style.rc[2], style.rc[3], 0.72)
            lg.setLineWidth(r * 0.14)
            lg.ellipse("line", 0, 0, r * 1.02, r * 0.28)
            lg.pop()
        end
        -- Shaded planet sphere
        lg.setColor(style.c2[1], style.c2[2], style.c2[3], 1)
        lg.circle("fill", cx, cy, r * 0.62)
        lg.setColor(style.c1[1], style.c1[2], style.c1[3], 1)
        lg.circle("fill", cx - r * 0.10, cy - r * 0.10, r * 0.50)
        -- Atmospheric crescent glow
        lg.setColor(1, 1, 1, 0.28)
        lg.circle("fill", cx - r * 0.22, cy - r * 0.24, r * 0.18)
        -- Orbital dashed highlight
        lg.setColor(0.75, 0.92, 1.0, 0.45)
        lg.setLineWidth(1.2)
        lg.ellipse("line", cx, cy, r * 0.88, r * 0.34)
    elseif kind == "spectral" then
        local pulse = 0.65 + 0.35 * math_sin(time * 3.8)
        lg.setColor(0.20, 0.88, 0.98, 0.26 * pulse)
        lg.circle("fill", cx, cy, r * 0.90)
        lg.setColor(0.92, 0.32, 0.86, 0.78)
        lg.setLineWidth(1.8)
        lg.circle("line", cx, cy, r * 0.72)
        lg.push()
        lg.translate(cx, cy)
        lg.rotate(time * 0.4)
        lg.setColor(0.32, 0.96, 1.0, 0.90)
        lg.polygon("line", 0, -r * 0.62, r * 0.54, 0, 0, r * 0.62, -r * 0.54, 0)
        lg.pop()
        lg.setColor(1, 0.96, 1.0, 0.96)
        lg.polygon("fill", 0 + cx, -r * 0.34 + cy, r * 0.22 + cx, cy, cx, r * 0.34 + cy, -r * 0.22 + cx, cy)
    else -- Tarot
        lg.setColor(0.96, 0.80, 0.32, 0.20)
        lg.circle("fill", cx, cy, r * 0.76)
        lg.setColor(0.96, 0.78, 0.28, 0.95)
        lg.setLineWidth(1.8)
        lg.circle("line", cx, cy, r * 0.66)
        if id:find("wheel", 1, true) then
            for i = 0, 7 do
                local a = (i / 8) * math_pi * 2 + time * 0.45
                lg.line(cx, cy, cx + math_cos(a) * r * 0.64, cy + math_sin(a) * r * 0.64)
            end
            lg.circle("fill", cx, cy, r * 0.16)
        elseif id:find("sun", 1, true) then
            lg.circle("fill", cx, cy, r * 0.34)
            for i = 0, 11 do
                local a = (i / 12) * math_pi * 2
                lg.line(cx + math_cos(a) * r * 0.42, cy + math_sin(a) * r * 0.42, cx + math_cos(a) * r * 0.66, cy + math_sin(a) * r * 0.66)
            end
        elseif id:find("moon", 1, true) then
            lg.circle("fill", cx, cy, r * 0.40)
            lg.setColor(0.24, 0.16, 0.34, 1)
            lg.circle("fill", cx + r * 0.16, cy - r * 0.08, r * 0.32)
        elseif id:find("star", 1, true) then
            lg.circle("fill", cx, cy, r * 0.26)
            for i = 0, 4 do
                local a = (i / 5) * math_pi * 2 - math_pi * 0.5
                local aL = a - 0.34
                local aR = a + 0.34
                lg.polygon("fill",
                    cx + math_cos(aL) * r * 0.24, cy + math_sin(aL) * r * 0.24,
                    cx + math_cos(a) * r * 0.60, cy + math_sin(a) * r * 0.60,
                    cx + math_cos(aR) * r * 0.24, cy + math_sin(aR) * r * 0.24
                )
            end
        else
            -- Mystical all-seeing Tarot diamond eye
            lg.polygon("line", cx, cy - r * 0.58, cx + r * 0.46, cy, cx, cy + r * 0.58, cx - r * 0.46, cy)
            lg.ellipse("fill", cx, cy, r * 0.34, r * 0.18)
            lg.setColor(0.22, 0.14, 0.32, 1)
            lg.circle("fill", cx, cy, r * 0.12)
        end
    end
end

function CardRenderer.drawConsumable(consDef, x, y, w, h, opts)
    if not (love and love.graphics and consDef) then
        return
    end
    opts = opts or {}
    local lg = love.graphics
    local pr, pg, pb, pa = lg.getColor()
    local prevFont = lg.getFont()
    local prevLw = lg.getLineWidth()

    w = w or 84
    h = h or 118
    local hw, hh = w * 0.5, h * 0.5
    local radius = math_max(6, math_min(w, h) * 0.09)
    local scale = opts.scale or 1
    local rot = opts.rot or 0
    local time = opts.time or (Shaders and Shaders.time) or 0
    local hovered = not not opts.hovered

    local rawKind = string.lower(tostring(consDef.kind or consDef.type or consDef.set or "tarot"))
    local kind = "tarot"
    if rawKind:find("planet", 1, true) or rawKind:find("celest", 1, true) then
        kind = "planet"
    elseif rawKind:find("spectr", 1, true) then
        kind = "spectral"
    end

    local bg, border, banner, headerLabel
    if kind == "planet" then
        bg = { 0.09, 0.14, 0.28, 1 }
        border = { 0.36, 0.78, 0.98, 1 }
        banner = { 0.12, 0.52, 0.84, 1 }
        headerLabel = "PLANET"
    elseif kind == "spectral" then
        bg = { 0.09, 0.07, 0.18, 1 }
        border = { 0.26, 0.94, 0.96, 1 }
        banner = { 0.42, 0.22, 0.78, 1 }
        headerLabel = "SPECTRAL"
    else
        bg = { 0.24, 0.16, 0.34, 1 }
        border = { 0.95, 0.76, 0.28, 1 }
        banner = { 0.54, 0.36, 0.68, 1 }
        headerLabel = consDef.numeral and tostring(consDef.numeral) or "TAROT"
    end

    lg.push()
    lg.translate(x + (opts.shakeX or 0), y + (opts.shakeY or 0))
    lg.rotate(rot)
    lg.scale(scale, scale)

    -- Shadow & 3D lip
    lg.setColor(0, 0, 0, 0.36)
    lg.rectangle("fill", -hw + 2, -hh + 6, w, h, radius, radius)
    lg.setColor(border[1] * 0.55, border[2] * 0.55, border[3] * 0.55, 1)
    lg.rectangle("fill", -hw, -hh + 3, w, h, radius, radius)

    -- Body
    lg.setColor(bg[1], bg[2], bg[3], 1)
    lg.rectangle("fill", -hw, -hh, w, h, radius, radius)

    -- Inner antique border
    lg.setLineWidth(1.2)
    lg.setColor(border[1], border[2], border[3], 0.52)
    lg.rectangle("line", -hw + 5, -hh + 5, w - 10, h - 10, math_max(2, radius - 3), math_max(2, radius - 3))

    -- Header label
    drawCenteredText(lg, headerLabel, 0, -hh + 13, getFont(math_max(8, math_floor(w * 0.11)), true), border)

    -- Central motif
    drawConsumableMotif(lg, kind, consDef, 0, -4, math_min(w * 0.34, h * 0.26), time)

    -- Footer name banner
    local bh = math_max(20, h * 0.20)
    local by = hh - bh - 5
    lg.setColor(banner[1], banner[2], banner[3], 0.96)
    lg.rectangle("fill", -hw + 5, by, w - 10, bh, 4, 4)
    local name = tostring(consDef.name or consDef.id or "Card")
    local nf = fitFont(name, w - 14, math_max(10, math_floor(w * 0.135)), 8, true)
    drawCenteredText(lg, name, 0, by + bh * 0.5 - 0.5, nf, { 1, 1, 1, 1 }, 0.45)

    -- Outer trim
    lg.setLineWidth(hovered and 2.6 or 2.0)
    lg.setColor(hovered and { 1, 0.92, 0.40, 1 } or border)
    lg.rectangle("line", -hw + 0.5, -hh + 0.5, w - 1, h - 1, radius, radius)

    local edition = normEdition(consDef.edition)
    if edition ~= "none" and edition ~= "negative" then
        applyEditionOverlay(lg, edition, w, h, radius, time, rot * 2.0)
    end

    lg.pop()
    if prevFont then lg.setFont(prevFont) end
    lg.setLineWidth(prevLw)
    lg.setColor(pr, pg, pb, pa)
end

-- Ticket-stub notched Voucher renderer
function CardRenderer.drawVoucher(voucherDef, x, y, w, h, opts)
    if not (love and love.graphics and voucherDef) then
        return
    end
    opts = opts or {}
    local lg = love.graphics
    local pr, pg, pb, pa = lg.getColor()
    local prevFont = lg.getFont()
    local prevLw = lg.getLineWidth()

    w = w or 92
    h = h or 116
    local hw, hh = w * 0.5, h * 0.5
    local notch = math_max(7, w * 0.11)
    local scale = opts.scale or 1
    local rot = opts.rot or 0
    local hovered = not not opts.hovered

    local mainCol = voucherDef.color or { 0.88, 0.30, 0.28, 1 }
    local cream = { 0.97, 0.93, 0.83, 1 }

    lg.push()
    lg.translate(x, y)
    lg.rotate(rot)
    lg.scale(scale, scale)

    -- Shadow
    lg.setColor(0, 0, 0, 0.36)
    lg.rectangle("fill", -hw + 2, -hh + 5, w, h, 7, 7)

    -- Body with side stub notches
    lg.setColor(cream[1], cream[2], cream[3], 1)
    lg.rectangle("fill", -hw, -hh, w, h, 7, 7)
    lg.setColor(mainCol[1], mainCol[2], mainCol[3], 1)
    lg.rectangle("fill", -hw + 4, -hh + 4, w - 8, h * 0.56, 5, 5)

    -- Dashed ticket perforation line
    lg.setColor(0.42, 0.36, 0.28, 0.60)
    lg.setLineWidth(1.5)
    for dx = -hw + 12, hw - 12, 8 do
        lg.line(dx, hh * 0.24, dx + 4, hh * 0.24)
    end

    -- Emblem inside top section
    local cy = -hh + 4 + h * 0.28
    lg.setColor(cream[1], cream[2], cream[3], 0.95)
    lg.circle("line", 0, cy, math_min(w, h) * 0.22)
    lg.setColor(0.98, 0.80, 0.22, 1)
    lg.polygon("fill", 0, cy - 12, 10, cy, 0, cy + 12, -10, cy)

    -- Side punch holes matching backdrop shadow
    lg.setColor(0.08, 0.12, 0.14, 0.95)
    lg.circle("fill", -hw, hh * 0.24, notch * 0.62)
    lg.circle("fill", hw, hh * 0.24, notch * 0.62)

    drawCenteredText(lg, "VOUCHER", 0, -hh + 13, getFont(math_max(8, math_floor(w * 0.10)), true), { 1, 0.96, 0.86, 1 }, 0.4)

    local name = tostring(voucherDef.name or voucherDef.id or "Voucher")
    local nf = fitFont(name, w - 14, math_max(10, math_floor(w * 0.13)), 8, true)
    drawCenteredText(lg, name, 0, hh * 0.56, nf, { 0.20, 0.16, 0.14, 1 })

    lg.setLineWidth(hovered and 2.6 or 1.8)
    lg.setColor(hovered and { 1, 0.90, 0.34, 1 } or { 0.72, 0.58, 0.38, 1 })
    lg.rectangle("line", -hw + 0.5, -hh + 0.5, w - 1, h - 1, 7, 7)

    -- Optional price tag
    if opts.showPrice and voucherDef.cost then
        local pt = "$" .. tostring(voucherDef.cost)
        if UI and UI.drawPill then
            UI.drawPill(-22, -hh - 12, 44, 20, pt, UI.COLORS.gold, UI.COLORS.white, 12)
        end
    end

    lg.pop()
    if prevFont then lg.setFont(prevFont) end
    lg.setLineWidth(prevLw)
    lg.setColor(pr, pg, pb, pa)
end

local function buildCrimpPoly(hw, hh, crimpH, teeth)
    local pts = {}
    local step = (hw * 2) / teeth
    -- Top serrated crimp edge
    for i = 0, teeth do
        local px = -hw + i * step
        local py = -hh + (i % 2 == 0 and 0 or crimpH)
        pts[#pts + 1] = px
        pts[#pts + 1] = py
    end
    -- Bottom serrated crimp edge
    for i = teeth, 0, -1 do
        local px = -hw + i * step
        local py = hh - (i % 2 == 0 and 0 or crimpH)
        pts[#pts + 1] = px
        pts[#pts + 1] = py
    end
    return pts
end

-- Foil-crimped Booster Pack renderer
function CardRenderer.drawPack(pack, x, y, w, h, opts)
    if not (love and love.graphics and pack) then
        return
    end
    opts = opts or {}
    local lg = love.graphics
    local pr, pg, pb, pa = lg.getColor()
    local prevFont = lg.getFont()
    local prevLw = lg.getLineWidth()

    w = w or 94
    h = h or 132
    local hw, hh = w * 0.5, h * 0.5
    local crimpH = math_max(5, h * 0.048)
    local teeth = 10
    local scale = opts.scale or 1
    local rot = opts.rot or 0
    local hovered = not not opts.hovered
    local time = opts.time or (Shaders and Shaders.time) or 0

    local kind = string.lower(tostring(pack.kind or pack.type or pack.name or "buffoon"))
    local bg, accent, titleLabel
    if kind:find("arcana", 1, true) then
        bg = { 0.44, 0.24, 0.62, 1 }
        accent = { 0.96, 0.78, 0.28, 1 }
        titleLabel = "ARCANA"
    elseif kind:find("celest", 1, true) then
        bg = { 0.14, 0.28, 0.64, 1 }
        accent = { 0.36, 0.86, 1.0, 1 }
        titleLabel = "CELESTIAL"
    elseif kind:find("spectr", 1, true) then
        bg = { 0.12, 0.12, 0.28, 1 }
        accent = { 0.28, 0.96, 0.98, 1 }
        titleLabel = "SPECTRAL"
    elseif kind:find("standard", 1, true) then
        bg = { 0.16, 0.52, 0.58, 1 }
        accent = { 0.98, 0.96, 0.88, 1 }
        titleLabel = "STANDARD"
    else
        bg = { 0.86, 0.26, 0.24, 1 }
        accent = { 0.98, 0.82, 0.22, 1 }
        titleLabel = "BUFFOON"
    end

    local poly = buildCrimpPoly(hw, hh, crimpH, teeth)

    lg.push()
    lg.translate(x, y)
    lg.rotate(rot)
    lg.scale(scale, scale)

    -- Strictly convex booster pouch filler (body rect + individual crimp triangles)
    local function fillBoosterPouch()
        lg.rectangle("fill", -hw, -hh + crimpH, w, h - crimpH * 2)
        local step = (hw * 2) / teeth
        for i = 0, teeth - 2, 2 do
            local x0 = -hw + i * step
            local x1 = x0 + step
            local x2 = x0 + step * 2
            lg.polygon("fill", x0, -hh + crimpH, x0, -hh, x1, -hh + crimpH)
            lg.polygon("fill", x1, -hh + crimpH, x2, -hh, x2, -hh + crimpH)
            lg.polygon("fill", x0, hh - crimpH, x0, hh, x1, hh - crimpH)
            lg.polygon("fill", x1, hh - crimpH, x2, hh, x2, hh - crimpH)
        end
    end

    -- Shadow
    lg.push()
    lg.translate(3, 6)
    lg.setColor(0, 0, 0, 0.38)
    fillBoosterPouch()
    lg.pop()

    -- Metallic foil pouch body
    lg.setColor(bg[1], bg[2], bg[3], 1)
    fillBoosterPouch()

    -- Top & bottom crimped seal bands
    lg.setColor(accent[1], accent[2], accent[3], 0.88)
    lg.rectangle("fill", -hw + 1, -hh + crimpH, w - 2, 5)
    lg.rectangle("fill", -hw + 1, hh - crimpH - 5, w - 2, 5)

    -- Vertical foil sheen stripe
    lg.setColor(1, 1, 1, 0.16 + 0.06 * math_sin(time * 2.5))
    lg.rectangle("fill", -hw + w * 0.18, -hh + crimpH + 6, w * 0.18, h - (crimpH + 6) * 2)

    -- Center pack art
    local artR = math_min(w, h) * 0.26
    lg.setColor(0, 0, 0, 0.22)
    lg.circle("fill", 0, -4, artR * 1.12)
    lg.setColor(accent[1], accent[2], accent[3], 0.95)
    lg.setLineWidth(2)
    lg.circle("line", 0, -4, artR * 1.12)
    if titleLabel == "ARCANA" then
        lg.ellipse("fill", 0, -4, artR * 0.85, artR * 0.44)
        lg.setColor(bg[1], bg[2], bg[3], 1)
        lg.circle("fill", 0, -4, artR * 0.28)
    elseif titleLabel == "CELESTIAL" then
        lg.circle("fill", 0, -4, artR * 0.62)
        lg.setLineWidth(2.4)
        lg.ellipse("line", 0, -4, artR * 1.04, artR * 0.30)
    elseif titleLabel == "SPECTRAL" then
        lg.polygon("fill", 0, -4 - artR * 0.78, artR * 0.62, -4, 0, -4 + artR * 0.78, -artR * 0.62, -4)
    elseif titleLabel == "STANDARD" then
        drawSuit("spades", 0, -4, artR * 0.72, accent)
    else
        lg.polygon("fill", 0, -4 - artR * 0.76, artR * 0.66, -4, 0, -4 + artR * 0.76, -artR * 0.66, -4)
        lg.setColor(bg[1], bg[2], bg[3], 1)
        lg.circle("fill", 0, -4, artR * 0.22)
    end

    -- Size tag & title
    local sizeLabel = string.upper(tostring(pack.size or ""))
    if sizeLabel ~= "" then
        drawCenteredText(lg, sizeLabel, 0, -hh + crimpH + 16, getFont(math_max(8, math_floor(w * 0.10)), true), { 1, 1, 1, 0.90 }, 0.45)
    end
    local nf = fitFont(titleLabel, w - 12, math_max(11, math_floor(w * 0.14)), 8, true)
    drawCenteredText(lg, titleLabel, 0, hh - crimpH - 22, nf, { 1, 1, 1, 1 }, 0.55)

    -- Outline
    lg.setLineWidth(hovered and 2.6 or 1.6)
    lg.setColor(hovered and { 1, 0.92, 0.36, 1 } or accent)
    lg.polygon("line", poly)

    if opts.showPrice and pack.cost then
        if UI and UI.drawPill then
            UI.drawPill(-22, -hh - 12, 44, 20, "$" .. tostring(pack.cost), UI.COLORS.gold, UI.COLORS.white, 12)
        end
    end

    lg.pop()
    if prevFont then lg.setFont(prevFont) end
    lg.setLineWidth(prevLw)
    lg.setColor(pr, pg, pb, pa)
end

return CardRenderer
