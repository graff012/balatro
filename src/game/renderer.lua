-- Full Balatro-inspired LÖVE2D Renderer inside 1280x720 virtual coordinates
local constants = require("src.engine.constants")
local data = require("src.engine.data")
local jokersMod = require("src.engine.jokers")
local poker = require("src.engine.poker")
local stateMod = require("src.engine.state")

local Shaders = require("src.gfx.shaders")
local UI = require("src.gfx.ui_widgets")
local CardRenderer = require("src.gfx.card_renderer")
local Tutorial = require("src.game.tutorial")

local Renderer = {}

local VW = 1280
local VH = 720

local math_sin = math.sin
local math_cos = math.cos
local math_min = math.min
local math_max = math.max
local math_abs = math.abs
local math_floor = math.floor

local function formatMult(v)
    if type(v) ~= "number" then return tostring(v or 0) end
    if v == math_floor(v) then return tostring(math_floor(v)) end
    return string.format("%.2f", v):gsub("0+$", ""):gsub("%.$", "")
end

local function drawShadowedText(lg, text, x, y, font, color, shadowAlpha)
    if font then lg.setFont(font) end
    local s = tostring(text or "")
    lg.setColor(0, 0, 0, shadowAlpha or 0.52)
    lg.print(s, x, y + 2)
    lg.setColor(color[1], color[2], color[3], color[4] or 1)
    lg.print(s, x, y)
    lg.print(s, x + 0.55, y)
end

local function drawCenteredShadowedText(lg, text, cx, cy, font, color, shadowAlpha)
    if font then lg.setFont(font) end
    local s = tostring(text or "")
    local tw = font and font:getWidth(s) or 0
    local th = font and font:getHeight() or 16
    drawShadowedText(lg, s, cx - tw * 0.5, cy - th * 0.5, font, color, shadowAlpha)
end

local function fitFont(text, maxW, startSize, minSize, bold)
    local s = tostring(text or "")
    local sz = startSize or 18
    local lo = minSize or 10
    while sz > lo do
        local f = UI.getFont(sz, bold)
        if not f or f:getWidth(s) <= maxW then
            return f
        end
        sz = sz - 1
    end
    return UI.getFont(lo, bold)
end

local function drawBlindChip(lg, cx, cy, r, color, label, pulse)
    pulse = pulse or 0
    local sr = r * (1 + pulse * 0.06)
    lg.setColor(0, 0, 0, 0.36)
    lg.circle("fill", cx, cy + 4, sr)
    lg.setColor(color[1] * 0.55, color[2] * 0.55, color[3] * 0.55, 1)
    lg.circle("fill", cx, cy + 2, sr)
    lg.setColor(color[1], color[2], color[3], 1)
    lg.circle("fill", cx, cy, sr)

    -- Dashed outer casino chip rim
    lg.setColor(1, 1, 1, 0.90)
    local ticks = 12
    for i = 0, ticks - 1 do
        local a = (i / ticks) * math.pi * 2
        local tx = cx + math_cos(a) * (sr * 0.80)
        local ty = cy + math_sin(a) * (sr * 0.80)
        lg.circle("fill", tx, ty, math_max(2, sr * 0.09))
    end

    lg.setColor(color[1] * 0.72, color[2] * 0.72, color[3] * 0.72, 1)
    lg.circle("fill", cx, cy, sr * 0.64)
    lg.setColor(1, 1, 1, 0.45)
    lg.setLineWidth(1.6)
    lg.circle("line", cx, cy, sr * 0.64)

    if label and label ~= "" then
        local f = fitFont(label, sr * 1.15, math_floor(sr * 0.46), 9, true)
        drawCenteredShadowedText(lg, label, cx, cy, f, UI.COLORS.white, 0.55)
    end
end

local function drawMiniChipIcon(lg, cx, cy, r, color)
    lg.setColor(0, 0, 0, 0.35)
    lg.circle("fill", cx, cy + 1.5, r)
    lg.setColor(color[1], color[2], color[3], 1)
    lg.circle("fill", cx, cy, r)
    lg.setColor(1, 1, 1, 0.85)
    lg.setLineWidth(1.5)
    lg.circle("line", cx, cy, r * 0.72)
    lg.setColor(1, 1, 1, 0.45)
    lg.circle("fill", cx, cy, r * 0.28)
end

local function getDeckBackColors(deckId)
    local def = data.DECKS[deckId] or data.DECKS.red
    return { def.color[1], def.color[2], def.color[3], 1 },
           { 0.98, 0.94, 0.86, 1 }
end

local function buildCardTooltip(card, st)
    local title
    local lines = {}
    local badges = {}
    local accent = UI.COLORS.blue

    if card.faceDown then
        return "Face Down", { "Flipped by The Mark" }, UI.COLORS.red, { { label = "HIDDEN", color = UI.COLORS.red } }
    end

    if card.enhancement == "stone" then
        title = "Stone Card"
        lines[#lines + 1] = { text = "+50 Chips", color = UI.COLORS.blue }
        lines[#lines + 1] = "No rank or suit"
        accent = { 0.56, 0.58, 0.62, 1 }
    else
        local rLabel = constants.RANK_LABELS[card.rank] or tostring(card.rank)
        local sLabel = constants.SUIT_LABELS[card.suit] or tostring(card.suit)
        title = rLabel .. " of " .. sLabel
        local baseChips = poker.getCardBaseChips(card) + (card.bonusChips or 0)
        lines[#lines + 1] = {
            segments = {
                { text = "+" .. tostring(baseChips), color = UI.COLORS.blue },
                { text = " chips", color = { 0.14, 0.17, 0.21, 1 } },
            },
        }
        accent = constants.SUIT_COLORS[card.suit] or UI.COLORS.blue
    end

    if card.enhancement and constants.ENHANCEMENTS[card.enhancement] then
        local enh = constants.ENHANCEMENTS[card.enhancement]
        if card.enhancement ~= "stone" then
            lines[#lines + 1] = { text = enh.desc, color = enh.color }
        end
        badges[#badges + 1] = { label = enh.name, color = enh.color }
    end

    if card.edition and constants.EDITIONS[card.edition] then
        local ed = constants.EDITIONS[card.edition]
        lines[#lines + 1] = { text = ed.name .. ": " .. ed.desc, color = ed.color }
        badges[#badges + 1] = { label = ed.name, color = ed.color }
    end

    if card.seal and constants.SEALS[card.seal] then
        local seal = constants.SEALS[card.seal]
        lines[#lines + 1] = { text = seal.desc, color = seal.color }
        badges[#badges + 1] = { label = seal.name, color = seal.color }
    end

    if card.debuffed then
        lines[#lines + 1] = { text = "Debuffed by Boss Blind", color = UI.COLORS.red }
        badges[#badges + 1] = { label = "DEBUFFED", color = UI.COLORS.red }
    end

    return title, lines, accent, badges
end

local function buildJokerTooltip(jokerInst, st, showSell)
    local def = jokersMod.JOKER_DEFS[jokerInst.defId] or jokersMod.JOKER_DEFS.joker
    local rarity = def.rarity or jokerInst.rarity or "common"
    local rCol = constants.RARITY_COLORS[rarity] or UI.COLORS.common
    local desc = (type(def.description) == "function") and def.description(jokerInst, st) or tostring(def.description or "")
    local lines = { desc }
    local badges = {
        { label = string.upper(rarity), color = rCol },
    }
    if jokerInst.edition and constants.EDITIONS[jokerInst.edition] then
        local ed = constants.EDITIONS[jokerInst.edition]
        lines[#lines + 1] = { text = ed.name .. ": " .. ed.desc, color = ed.color }
        badges[#badges + 1] = { label = ed.name, color = ed.color }
    end
    if st and st.crimsonDisabledJokerId == jokerInst.id then
        lines[#lines + 1] = { text = "Disabled by Crimson Heart", color = UI.COLORS.red }
        badges[#badges + 1] = { label = "DISABLED", color = UI.COLORS.red }
    end
    if showSell and jokerInst.sellValue then
        lines[#lines + 1] = { text = "Sell Value: $" .. tostring(jokerInst.sellValue), color = { 0.65, 0.44, 0.02, 1 } }
    end
    return def.name or jokerInst.name or "Joker", lines, rCol, badges
end

local function buildConsumableTooltip(consInst, costOverride)
    local def = data.getConsumableDef(consInst.defId or consInst.id)
    if not def then
        return "Consumable", { "Unknown card" }, UI.COLORS.purple, {}
    end
    local accent = UI.COLORS.purple
    local kindLabel = "TAROT"
    if def.kind == "planet" then
        accent = UI.COLORS.blue
        kindLabel = "PLANET"
    elseif def.kind == "spectral" then
        accent = UI.COLORS.cyan
        kindLabel = "SPECTRAL"
    end
    local lines = { def.description or "" }
    if def.minTargets and def.minTargets > 0 then
        if def.minTargets == def.maxTargets then
            lines[#lines + 1] = { text = "Select " .. tostring(def.minTargets) .. " card(s) in hand", color = accent }
        else
            lines[#lines + 1] = { text = "Select " .. tostring(def.minTargets) .. "-" .. tostring(def.maxTargets) .. " card(s)", color = accent }
        end
    end
    if costOverride ~= nil then
        lines[#lines + 1] = { text = "Cost: $" .. tostring(costOverride), color = { 0.65, 0.44, 0.02, 1 } }
    elseif consInst.sellValue then
        lines[#lines + 1] = { text = "Sell Value: $" .. tostring(consInst.sellValue), color = { 0.65, 0.44, 0.02, 1 } }
    end
    return def.name, lines, accent, { { label = kindLabel, color = accent } }
end

local function selectPalette(app)
    if app.screen == "menu" then
        Shaders.setPalette("menu")
        return
    end
    local st = app.state
    if not st then
        Shaders.setPalette("menu")
        return
    end
    if st.phase == "victory" then
        Shaders.setPalette("victory")
    elseif st.phase == "game_over" then
        Shaders.setPalette("gameover")
    elseif st.phase == "shop" then
        if st.activePack then
            Shaders.setPalette("pack")
        else
            Shaders.setPalette("shop")
        end
    elseif st.currentBlindKind == "boss" and (st.phase == "playing" or st.phase == "scoring") then
        Shaders.setPalette("boss")
    else
        Shaders.setPalette("blind")
    end
end

local function drawFlameBehindRect(lg, x, y, w, h, intensity, time)
    if intensity <= 0.04 then return end
    local sh = Shaders.getFlameShader()
    local wp = Shaders.getWhitePixel()
    local prevShader = lg.getShader()
    local pr, pg, pb, pa = lg.getColor()
    local padX = 14
    local fh = h + 46
    local fy = y - 40
    if sh and wp then
        lg.setShader(sh)
        Shaders.sendSafe(sh, "u_time", time)
        Shaders.sendSafe(sh, "u_intensity", intensity)
        Shaders.sendSafe(sh, "u_color_inner", { 1.0, 0.85, 0.25 })
        Shaders.sendSafe(sh, "u_color_outer", { 1.0, 0.30, 0.14 })
        lg.setColor(1, 1, 1, math_min(1, intensity * 0.92))
        lg.draw(wp, x - padX, fy, 0, w + padX * 2, fh)
        lg.setShader(prevShader)
    else
        -- Subtle glowing fallback
        for i = 1, 4 do
            local a = (0.12 + 0.08 * math_sin(time * 8 + i)) * math_min(1, intensity)
            lg.setColor(1.0, 0.42 + i * 0.1, 0.1, a)
            lg.rectangle("fill", x - i * 3, y - i * 8, w + i * 6, h + i * 4, 10, 10)
        end
    end
    lg.setColor(pr, pg, pb, pa)
end

-- ===================== MAIN MENU =====================
local function drawMainMenu(lg, app)
    local t = app.time
    local cx, cy = VW * 0.5, VH * 0.5

    -- Floating orbiting showcase cards (cleanly framed below the title)
    for _, sc in ipairs(app.menuShowcase) do
        local bobY = math_sin(t * 1.4 + sc.phase) * 12
        local tilt = sc.baseAngle + math_sin(t * 0.9 + sc.phase) * 0.05
        local sx = cx + sc.ox
        local sy = cy + sc.oy + bobY + 58
        if sc.kind == "card" then
            CardRenderer.drawPlayingCard(sc, sx, sy, 128, 178, {
                rot = tilt,
                scale = 1.06,
                time = t,
                highContrast = app.settings.highContrastSuits,
            })
        else
            local def = jokersMod.JOKER_DEFS[sc.defId] or jokersMod.JOKER_DEFS.joker
            local inst = { defId = sc.defId, edition = sc.edition, rarity = def.rarity }
            CardRenderer.drawJoker(inst, def, sx, sy, 120, 168, {
                rot = tilt,
                scale = 0.98,
                time = t,
            })
        end
    end

    -- Stylized bouncy BALATRO logo letters
    local letters = { "B", "A", "L", "A", "T", "R", "O" }
    local colors = {
        { 1.00, 0.98, 0.94, 1 },
        { 1.00, 0.94, 0.86, 1 },
        { 1.00, 0.98, 0.94, 1 },
        { 1.00, 0.94, 0.86, 1 },
        { 1.00, 0.98, 0.94, 1 },
        { 1.00, 0.94, 0.86, 1 },
        { 1.00, 0.98, 0.94, 1 },
    }
    local titleFont = UI.getFont(108, true)
    local spacing = 94
    local startX = cx - ((#letters - 1) * spacing) * 0.5
    local titleY = 148

    for i, ch in ipairs(letters) do
        local lx = startX + (i - 1) * spacing
        local ly = titleY + math_sin(t * 2.5 + i * 0.65) * 9
        local lrot = math_sin(t * 1.7 + i * 0.9) * 0.06 + (i - 4) * 0.015
        lg.push()
        lg.translate(lx, ly)
        lg.rotate(lrot)
        lg.setFont(titleFont)
        local tw = titleFont:getWidth(ch)
        local th = titleFont:getHeight()
        -- Chunky crimson + dark Balatro drop shadow
        lg.setColor(0.08, 0.06, 0.10, 0.85)
        lg.print(ch, -tw * 0.5 + 5, -th * 0.5 + 10)
        lg.setColor(0.92, 0.22, 0.24, 1)
        lg.print(ch, -tw * 0.5 + 2, -th * 0.5 + 6)
        lg.setColor(colors[i])
        lg.print(ch, -tw * 0.5, -th * 0.5)
        lg.print(ch, -tw * 0.5 + 1.5, -th * 0.5)
        lg.pop()
    end

    UI.drawPill(cx - 122, 224, 244, 30, "LUA  •  LÖVE2D EDITION", { 0.10, 0.14, 0.17, 0.92 }, UI.COLORS.gold, 13, {
        borderColor = UI.COLORS.gold,
    })

    -- Bottom chunky button bar
    local barW = app.hasSave and 904 or 692
    local barX = cx - barW * 0.5
    local barY = 556
    UI.drawPanel(barX, barY, barW, 96, { 0.09, 0.12, 0.14, 0.88 }, { 0.30, 0.36, 0.42, 0.85 }, 16, 6)

    local bx = barX + 18
    local by = barY + 17
    local bh = 62

    local playRect = { x = bx, y = by, w = 188, h = bh }
    UI.drawButton(playRect, "PLAY", { color = UI.COLORS.blue, fontSize = 24, mouseX = app.mouseX, mouseY = app.mouseY })
    app:addHitbox({ kind = "menu_play", id = "play", rect = playRect, priority = 10 })
    bx = bx + 202

    if app.hasSave then
        local sp = app.savePreview
        local sub = sp and (sp.deckName .. " • Ante " .. tostring(sp.ante)) or "Saved Run"
        local contRect = { x = bx, y = by, w = 198, h = bh }
        UI.drawButton(contRect, "CONTINUE", {
            color = UI.COLORS.green,
            fontSize = 19,
            subtitle = sub,
            subColor = { 0.95, 0.96, 0.82, 1 },
            mouseX = app.mouseX,
            mouseY = app.mouseY,
        })
        app:addHitbox({ kind = "menu_continue", id = "continue", rect = contRect, priority = 10 })
        bx = bx + 212
    end

    local learnDone = app.settings and app.settings.tutorialCompleted
    local learnRect = { x = bx, y = by, w = 152, h = bh }
    UI.drawButton(learnRect, "LEARN", {
        color = UI.COLORS.purple,
        borderColor = UI.COLORS.gold,
        fontSize = 19,
        badge = learnDone and "DONE" or "NEW!",
        mouseX = app.mouseX,
        mouseY = app.mouseY,
    })
    app:addHitbox({ kind = "menu_learn", id = "learn", rect = learnRect, priority = 10 })
    bx = bx + 166

    local optRect = { x = bx, y = by, w = 148, h = bh }
    UI.drawButton(optRect, "OPTIONS", { color = UI.COLORS.orange, fontSize = 18, mouseX = app.mouseX, mouseY = app.mouseY })
    app:addHitbox({ kind = "menu_options", id = "options", rect = optRect, priority = 10 })
    bx = bx + 162

    local quitRect = { x = bx, y = by, w = 122, h = bh }
    UI.drawButton(quitRect, "QUIT", { color = UI.COLORS.red, fontSize = 18, mouseX = app.mouseX, mouseY = app.mouseY })
    app:addHitbox({ kind = "menu_quit", id = "quit", rect = quitRect, priority = 10 })
end

-- ===================== LEFT SIDEBAR HUD =====================
local function drawSidebar(lg, app, st)
    local sx, sy, sw, sh = 14, 14, 260, 692
    UI.drawPanel(sx, sy, sw, sh, { 0.11, 0.14, 0.16, 0.95 }, { 0.25, 0.30, 0.34, 0.92 }, 14, 5)

    -- 1. Top Blind Banner
    local blindKind = st.currentBlindKind or "small"
    local blindName = "Small Blind"
    local blindColor = UI.COLORS.blue
    local blindBadge = "S"
    local blindDesc = nil
    local blindReward = 3

    if blindKind == "big" then
        blindName = "Big Blind"
        blindColor = UI.COLORS.orange
        blindBadge = "B"
        blindReward = 4
    elseif blindKind == "boss" then
        local bDef = data.BOSS_BLINDS[st.currentBossId]
        if bDef then
            blindName = bDef.name
            blindColor = bDef.color or UI.COLORS.purple
            blindDesc = bDef.description
            blindReward = bDef.reward or 5
        else
            blindName = "Boss Blind"
            blindColor = UI.COLORS.purple
            blindReward = 5
        end
        blindBadge = "!"
    end

    local bx, by, bw, bh = sx + 10, sy + 10, sw - 20, 140
    local inBlind = (st.phase == "playing" or st.phase == "scoring")
    local bannerBg = (st.phase == "shop") and { 0.18, 0.28, 0.24, 1 } or { blindColor[1] * 0.42, blindColor[2] * 0.42, blindColor[3] * 0.42, 1 }
    local bannerBorder = (st.phase == "shop") and UI.COLORS.gold or blindColor
    UI.drawPanel(bx, by, bw, bh, bannerBg, bannerBorder, 10, 4)

    if st.phase == "shop" then
        drawCenteredShadowedText(lg, "SHOP", bx + bw * 0.5, by + 34, UI.getFont(28, true), UI.COLORS.gold, 0.55)
        drawCenteredShadowedText(lg, "Improve your run!", bx + bw * 0.5, by + 72, UI.getFont(14, false), UI.COLORS.cream, 0.4)
        local nextLabel = (blindKind == "boss") and "Next: Boss Blind" or (blindKind == "big" and "Next: Big Blind" or "Next: Small Blind")
        UI.drawPill(bx + 26, by + 98, bw - 52, 26, nextLabel, { 0.10, 0.14, 0.17, 0.9 }, UI.COLORS.cream, 12)
    else
        -- Blind name header pill
        UI.drawPill(bx + 8, by + 8, bw - 16, 28, blindName, blindColor, UI.COLORS.white, 15)
        local target = (inBlind and (st.roundTarget or 0) > 0) and st.roundTarget or stateMod.getBlindTarget(st, blindKind)
        drawBlindChip(lg, bx + 38, by + 74, 24, blindColor, blindBadge, math_sin(app.time * 2.4) * 0.35)
        drawShadowedText(lg, "Score at least", bx + 74, by + 44, UI.getFont(12, true), UI.COLORS.cream, 0.45)
        local tFont = fitFont(UI.formatNumber(target), bw - 82, 24, 15, true)
        drawShadowedText(lg, UI.formatNumber(target), bx + 74, by + 62, tFont, UI.COLORS.red, 0.55)
        drawShadowedText(lg, "Reward: " .. string.rep("$", math_min(8, blindReward)), bx + 74, by + 92, UI.getFont(12, true), UI.COLORS.gold, 0.45)
        if blindDesc then
            local df = fitFont(blindDesc, bw - 18, 11, 9, false)
            drawCenteredShadowedText(lg, blindDesc, bx + bw * 0.5, by + 123, df, { 1, 0.92, 0.72, 1 }, 0.45)
        else
            drawCenteredShadowedText(lg, "Ante " .. tostring(st.ante or 1) .. " • " .. (blindKind == "big" and "1.5X Base" or "1X Base"), bx + bw * 0.5, by + 123, UI.getFont(11, false), UI.COLORS.muted, 0.3)
        end
    end

    -- 2. Round Score Panel
    local rsY = by + bh + 10
    UI.drawPanel(bx, rsY, bw, 82, { 0.14, 0.18, 0.21, 1 }, { 0.26, 0.31, 0.36, 1 }, 10, 4)
    drawShadowedText(lg, "Round", bx + 14, rsY + 14, UI.getFont(14, true), UI.COLORS.cream, 0.4)
    drawShadowedText(lg, "score", bx + 16, rsY + 32, UI.getFont(14, true), UI.COLORS.cream, 0.4)

    local scoreBoxX, scoreBoxY, scoreBoxW, scoreBoxH = bx + 76, rsY + 12, bw - 88, 42
    UI.drawPanel(scoreBoxX, scoreBoxY, scoreBoxW, scoreBoxH, { 0.08, 0.10, 0.12, 1 }, { 0.22, 0.26, 0.30, 1 }, 8, 2)
    drawMiniChipIcon(lg, scoreBoxX + 16, scoreBoxY + 21, 9, UI.COLORS.white)
    local rsVal = UI.formatNumber(math_floor((app.displayRoundScore or 0) + 0.5))
    local rsFont = fitFont(rsVal, scoreBoxW - 36, 20, 12, true)
    local rsPulse = 1 + app.anim.roundScorePulse * 0.12
    lg.push()
    lg.translate(scoreBoxX + scoreBoxW * 0.5 + 8, scoreBoxY + scoreBoxH * 0.5)
    lg.scale(rsPulse, rsPulse)
    drawCenteredShadowedText(lg, rsVal, 0, 0, rsFont, UI.COLORS.white, 0.45)
    lg.pop()

    -- Progress bar toward blind target
    local progTgt = math_max(1, (inBlind and st.roundTarget) or stateMod.getBlindTarget(st, blindKind))
    local progRatio = math_min(1, math_max(0, (app.displayRoundScore or 0) / progTgt))
    lg.setColor(0.07, 0.09, 0.11, 1)
    lg.rectangle("fill", bx + 12, rsY + 62, bw - 24, 10, 5, 5)
    if progRatio > 0 then
        local barCol = (progRatio >= 1) and UI.COLORS.gold or UI.COLORS.blue
        lg.setColor(barCol[1], barCol[2], barCol[3], 1)
        lg.rectangle("fill", bx + 12, rsY + 62, (bw - 24) * progRatio, 10, 5, 5)
    end

    -- 3. Poker Hand & CHIPS × MULT Centerpiece
    local hmY = rsY + 92
    local hmH = 142
    UI.drawPanel(bx, hmY, bw, hmH, { 0.13, 0.16, 0.19, 1 }, { 0.25, 0.30, 0.35, 1 }, 10, 4)

    local preview = app:getPreviewHand()
    local handName = "Select Cards"
    local handLv = nil
    local chipsVal = 0
    local multVal = 0
    local handScoreBanner = nil

    if preview then
        handName = preview.displayName or "Hand"
        handLv = preview.level or 1
        chipsVal = preview.chips or 0
        multVal = preview.mult or 0
        if preview.scoring then
            handScoreBanner = UI.formatNumber(math_floor((app.displayHandScore or 0) + 0.5))
        end
    end

    -- Hand name + level row
    if handScoreBanner then
        local hsPulse = 1 + app.anim.handScorePulse * 0.16
        lg.push()
        lg.translate(bx + bw * 0.5, hmY + 26)
        lg.scale(hsPulse, hsPulse)
        drawCenteredShadowedText(lg, handScoreBanner, 0, 0, fitFont(handScoreBanner, bw - 20, 26, 15, true), UI.COLORS.gold, 0.6)
        lg.pop()
    else
        local hnFont = fitFont(handName, bw - (handLv and 64 or 20), 19, 13, true)
        drawCenteredShadowedText(lg, handName, bx + bw * 0.5 - (handLv and 20 or 0), hmY + 26, hnFont, preview and UI.COLORS.white or UI.COLORS.muted, 0.45)
        if handLv then
            UI.drawPill(bx + bw - 54, hmY + 14, 44, 24, "lv." .. tostring(handLv), UI.COLORS.panelLight, UI.COLORS.cream, 12)
        end
    end

    -- Active event sub-pill during scoring
    if st.phase == "scoring" and app.scoringAnim.activeEventText then
        UI.drawPill(bx + 18, hmY + 46, bw - 36, 20, app.scoringAnim.activeEventText, { 0.08, 0.11, 0.14, 0.92 }, UI.COLORS.gold, 11)
    elseif preview and preview.estimated and preview.estimated > 0 then
        local estStr = "Base: " .. UI.formatNumber(math_floor(chipsVal * multVal))
        drawCenteredShadowedText(lg, estStr, bx + bw * 0.5, hmY + 56, UI.getFont(11, false), UI.COLORS.muted, 0.3)
    end

    -- Flame shader licking behind Chips × Mult boxes!
    local boxY = hmY + 76
    local boxH = 52
    local boxW = 96
    local chipsX = bx + 10
    local multX = bx + bw - boxW - 10
    drawFlameBehindRect(lg, chipsX, boxY, bw - 20, boxH, app.anim.flameIntensity, app.time)

    -- Blue CHIPS box
    local cp = 1 + app.anim.chipsPulse * 0.14
    lg.push()
    lg.translate(chipsX + boxW * 0.5, boxY + boxH * 0.5)
    lg.scale(cp, cp)
    UI.drawPanel(-boxW * 0.5, -boxH * 0.5, boxW, boxH, UI.COLORS.blue, { 0.52, 0.82, 1.0, 0.9 }, 8, 4)
    local cTxt = UI.formatNumber(math_floor(chipsVal + 0.5))
    drawCenteredShadowedText(lg, cTxt, 0, 0, fitFont(cTxt, boxW - 12, 22, 12, true), UI.COLORS.white, 0.5)
    lg.pop()

    -- Glowing X between them
    drawCenteredShadowedText(lg, "X", bx + bw * 0.5, boxY + boxH * 0.5, UI.getFont(20, true), UI.COLORS.red, 0.55)

    -- Red MULT box
    local mp = 1 + app.anim.multPulse * 0.14
    lg.push()
    lg.translate(multX + boxW * 0.5, boxY + boxH * 0.5)
    lg.scale(mp, mp)
    UI.drawPanel(-boxW * 0.5, -boxH * 0.5, boxW, boxH, UI.COLORS.red, { 1.0, 0.68, 0.64, 0.9 }, 8, 4)
    local mTxt = formatMult(multVal)
    drawCenteredShadowedText(lg, mTxt, 0, 0, fitFont(mTxt, boxW - 12, 22, 12, true), UI.COLORS.white, 0.5)
    lg.pop()

    -- 4. Bottom Stats Grid
    local sgY = hmY + hmH + 12
    local leftW = 92
    local rightX = bx + leftW + 10
    local rightW = bw - leftW - 10

    -- Left column: Run Info & Options buttons
    local infoRect = { x = bx, y = sgY, w = leftW, h = 84 }
    UI.drawButton(infoRect, "Run Info", { color = UI.COLORS.red, fontSize = 14, mouseX = app.mouseX, mouseY = app.mouseY })
    app:addHitbox({ kind = "btn_run_info", id = "run_info", rect = infoRect, priority = 10 })

    local optRect = { x = bx, y = sgY + 94, w = leftW, h = 84 }
    UI.drawButton(optRect, "Options", { color = UI.COLORS.orange, fontSize = 14, mouseX = app.mouseX, mouseY = app.mouseY })
    app:addHitbox({ kind = "btn_options", id = "options", rect = optRect, priority = 10 })

    -- Speed & CRT quick pills
    local spdRect = { x = bx, y = sgY + 188, w = leftW, h = 36 }
    UI.drawButton(spdRect, tostring(app.settings.speed) .. "X SPD", {
        color = { 0.24, 0.30, 0.36, 1 },
        fontSize = 12,
        mouseX = app.mouseX,
        mouseY = app.mouseY,
    })
    app:addHitbox({ kind = "opt_speed", id = (app.settings.speed == 1 and 2 or (app.settings.speed == 2 and 4 or 1)), rect = spdRect, priority = 10 })

    local crtRect = { x = bx, y = sgY + 232, w = leftW, h = 34 }
    UI.drawButton(crtRect, app.settings.crtEnabled and "CRT: ON" or "CRT: OFF", {
        color = app.settings.crtEnabled and UI.COLORS.cyan or { 0.24, 0.27, 0.30, 1 },
        fontSize = 11,
        mouseX = app.mouseX,
        mouseY = app.mouseY,
    })
    app:addHitbox({ kind = "opt_crt", id = "crt", rect = crtRect, priority = 10 })

    -- Right column: Hands & Discards
    local halfW = (rightW - 8) * 0.5
    local function drawStatCard(rx, ry, rw, rh, label, value, valColor)
        UI.drawPanel(rx, ry, rw, rh, { 0.16, 0.20, 0.23, 1 }, { 0.26, 0.31, 0.36, 1 }, 8, 3)
        drawCenteredShadowedText(lg, label, rx + rw * 0.5, ry + 15, UI.getFont(11, true), UI.COLORS.cream, 0.4)
        UI.drawPanel(rx + 6, ry + 26, rw - 12, rh - 33, { 0.08, 0.10, 0.12, 1 }, nil, 6, 1)
        local vf = fitFont(tostring(value), rw - 20, 22, 13, true)
        drawCenteredShadowedText(lg, tostring(value), rx + rw * 0.5, ry + 26 + (rh - 33) * 0.5, vf, valColor, 0.45)
    end

    drawStatCard(rightX, sgY, halfW, 74, "Hands", st.handsLeft or 0, UI.COLORS.blue)
    drawStatCard(rightX + halfW + 8, sgY, halfW, 74, "Discards", st.discardsLeft or 0, UI.COLORS.red)

    -- Money box
    UI.drawPanel(rightX, sgY + 84, rightW, 66, { 0.16, 0.20, 0.23, 1 }, { 0.26, 0.31, 0.36, 1 }, 8, 3)
    UI.drawPanel(rightX + 8, sgY + 92, rightW - 16, 50, { 0.08, 0.10, 0.12, 1 }, nil, 6, 1)
    local mStr = "$" .. UI.formatNumber(st.money or 0)
    drawCenteredShadowedText(lg, mStr, rightX + rightW * 0.5, sgY + 117, fitFont(mStr, rightW - 26, 28, 16, true), UI.COLORS.gold, 0.5)

    -- Ante & Round
    local anteText = tostring(st.ante or 1) .. "/8"
    if st.endlessMode then anteText = tostring(st.ante or 1) .. "∞" end
    drawStatCard(rightX, sgY + 160, halfW, 74, "Ante", anteText, UI.COLORS.orange)
    drawStatCard(rightX + halfW + 8, sgY + 160, halfW, 74, "Round", st.round or 0, UI.COLORS.orange)

    -- Deck badge + seed
    local deckDef = data.DECKS[st.deckId] or data.DECKS.red
    UI.drawPill(rightX, sgY + 242, rightW, 24, deckDef.name, { deckDef.color[1] * 0.72, deckDef.color[2] * 0.72, deckDef.color[3] * 0.72, 1 }, UI.COLORS.white, 11)
end

-- ===================== TOP TRAYS (JOKERS & CONSUMABLES) =====================
local function drawTrays(lg, app, st)
    local t = app.time
    local disabledId = st.crimsonDisabledJokerId

    -- JOKER TRAY
    local jx, jy, jw, jh = 290, 14, 646, 144
    UI.drawPanel(jx, jy, jw, jh, { 0.06, 0.09, 0.11, 0.62 }, { 0.25, 0.34, 0.36, 0.58 }, 12, 3)

    local jokers = st.jokers or {}
    local maxJ = st.maxJokers or 5
    local jFont = UI.getFont(12, true)
    drawShadowedText(lg, tostring(#jokers) .. "/" .. tostring(maxJ), jx + jw - 40, jy + jh - 20, jFont, UI.COLORS.cream, 0.45)
    drawShadowedText(lg, "JOKERS", jx + 12, jy + jh - 20, UI.getFont(11, true), UI.COLORS.muted, 0.35)

    local cardW, cardH = 92, 118
    local nJ = #jokers
    if nJ > 0 then
        local maxSpan = jw - 110
        local gap = (nJ > 1) and math_min(108, maxSpan / (nJ - 1)) or 0
        local startX = jx + jw * 0.5 - ((nJ - 1) * gap) * 0.5
        local baseY = jy + 66

        -- First compute target positions for all jokers
        for i, j in ipairs(jokers) do
            local tx = startX + (i - 1) * gap
            local ty = baseY
            local isDragging = (app.drag.active and app.drag.kind == "joker" and app.drag.id == j.id)
            local isHov = (app.hovered and app.hovered.kind == "joker" and app.hovered.id == j.id)
            local isSel = (app.selectedJokerId == j.id)
            local isActive = (app.scoringAnim.active and app.scoringAnim.activeSourceType == "joker" and app.scoringAnim.activeSourceId == j.id)

            local ja = app:getJokerAnim(j.id, tx, ty, 0, 1)
            ja.targetX = isDragging and app.mouseX or tx
            ja.targetY = isDragging and app.mouseY or (ty - (isSel and 6 or (isHov and 5 or 0)))
            ja.targetRot = isDragging and 0.08 or (math_sin(t * 1.4 + i * 0.9) * 0.015)
            ja.targetScale = isDragging and 1.08 or (isActive and 1.12 or (isHov and 1.06 or 1.0))
        end

        -- Draw non-dragged first, dragged on top
        for pass = 1, 2 do
            for i, j in ipairs(jokers) do
                local isDragging = (app.drag.active and app.drag.kind == "joker" and app.drag.id == j.id)
                if (pass == 1 and not isDragging) or (pass == 2 and isDragging) then
                    local ja = app:getJokerAnim(j.id)
                    local def = jokersMod.JOKER_DEFS[j.defId] or jokersMod.JOKER_DEFS.joker
                    local isHov = (app.hovered and app.hovered.kind == "joker" and app.hovered.id == j.id)
                    local isSel = (app.selectedJokerId == j.id)
                    local isActive = (app.scoringAnim.active and app.scoringAnim.activeSourceType == "joker" and app.scoringAnim.activeSourceId == j.id)
                    local shakeX = (ja.shake > 0.2) and math_sin(t * 58 + i) * ja.shake or 0
                    local shakeY = (ja.shake > 0.2) and math_cos(t * 51 + i) * ja.shake * 0.6 or 0
                    local sc = ja.scale * (1 + ja.bounce * 0.14)

                    CardRenderer.drawJoker(j, def, ja.x, ja.y, cardW, cardH, {
                        rot = ja.rot,
                        scale = sc,
                        hovered = isHov,
                        selected = isSel,
                        highlightScore = isActive,
                        disabled = (j.id == disabledId),
                        shakeX = shakeX,
                        shakeY = shakeY,
                        time = t,
                    })

                    local title, lines, accent, badges = buildJokerTooltip(j, st, true)
                    app:addHitbox({
                        kind = "joker",
                        id = j.id,
                        index = i,
                        rect = { x = ja.x - cardW * 0.5, y = ja.y - cardH * 0.5, w = cardW, h = cardH },
                        priority = isDragging and 40 or (20 + i * 0.1),
                        tooltip = { title = title, lines = lines, accent = accent, badges = badges, x = ja.x, y = ja.y + cardH * 0.5 + 16 },
                    })

                    -- Floating SELL button when selected
                    if isSel and not isDragging and not app.modal then
                        local btnW, btnH = 88, 30
                        local sellRect = { x = ja.x - btnW * 0.5, y = jy + jh - 4, w = btnW, h = btnH }
                        UI.drawButton(sellRect, "SELL $" .. tostring(j.sellValue or 1), {
                            color = UI.COLORS.gold,
                            textColor = UI.COLORS.dark,
                            fontSize = 12,
                            mouseX = app.mouseX,
                            mouseY = app.mouseY,
                        })
                        app:addHitbox({ kind = "sell_joker", id = j.id, rect = sellRect, priority = 80 })
                    end
                end
            end
        end
    end

    -- CONSUMABLE TRAY
    local cx, cy, cw, ch = 950, 14, 314, 144
    UI.drawPanel(cx, cy, cw, ch, { 0.06, 0.09, 0.11, 0.62 }, { 0.25, 0.34, 0.36, 0.58 }, 12, 3)

    local cons = st.consumables or {}
    local maxC = st.maxConsumables or 2
    drawShadowedText(lg, tostring(#cons) .. "/" .. tostring(maxC), cx + cw - 40, cy + ch - 20, jFont, UI.COLORS.cream, 0.45)
    drawShadowedText(lg, "CONSUMABLES", cx + 12, cy + ch - 20, UI.getFont(10, true), UI.COLORS.muted, 0.35)

    local cCardW, cCardH = 80, 112
    local nC = #cons
    if nC > 0 then
        local maxSpan = cw - 96
        local gap = (nC > 1) and math_min(94, maxSpan / (nC - 1)) or 0
        local startX = cx + cw * 0.5 - ((nC - 1) * gap) * 0.5
        local baseY = cy + 66

        for i, item in ipairs(cons) do
            local px = startX + (i - 1) * gap
            local isHov = (app.hovered and app.hovered.kind == "consumable" and app.hovered.id == item.id)
            local isSel = (app.selectedConsId == item.id)
            local py = baseY - (isSel and 7 or (isHov and 5 or 0))
            local def = data.getConsumableDef(item.defId) or item

            CardRenderer.drawConsumable(def, px, py, cCardW, cCardH, {
                hovered = isHov or isSel,
                scale = isHov and 1.06 or (isSel and 1.05 or 1.0),
                rot = math_sin(t * 1.6 + i * 1.3) * 0.02,
                time = t,
            })

            local title, lines, accent, badges = buildConsumableTooltip(item)
            app:addHitbox({
                kind = "consumable",
                id = item.id,
                index = i,
                rect = { x = px - cCardW * 0.5, y = py - cCardH * 0.5, w = cCardW, h = cCardH },
                priority = 20 + i * 0.1,
                tooltip = { title = title, lines = lines, accent = accent, badges = badges, x = px, y = py + cCardH * 0.5 + 16 },
            })

            if isSel and not app.modal then
                local canUseNow = (def.kind == "planet") or (st.phase == "playing") or (st.tempHandActive) or ((def.minTargets or 0) == 0)
                local useRect = { x = px - 74, y = cy + ch - 4, w = 70, h = 30 }
                UI.drawButton(useRect, "USE", {
                    color = canUseNow and UI.COLORS.green or nil,
                    disabled = not canUseNow,
                    fontSize = 12,
                    mouseX = app.mouseX,
                    mouseY = app.mouseY,
                })
                app:addHitbox({ kind = "use_cons", id = item.id, rect = useRect, priority = 80 })

                local sellRect = { x = px + 4, y = cy + ch - 4, w = 70, h = 30 }
                UI.drawButton(sellRect, "SELL $" .. tostring(item.sellValue or 1), {
                    color = UI.COLORS.gold,
                    textColor = UI.COLORS.dark,
                    fontSize = 11,
                    mouseX = app.mouseX,
                    mouseY = app.mouseY,
                })
                app:addHitbox({ kind = "sell_cons", id = item.id, rect = sellRect, priority = 80 })
            end
        end
    end
end

-- ===================== BLIND SELECT =====================
local function drawBlindSelect(lg, app, st)
    local startX = 304
    local colW = 298
    local gap = 24
    local colY = 186
    local colH = 504

    local blinds = {
        { kind = "small", name = "Small Blind", color = UI.COLORS.blue,   badge = "S", reward = 3, tagId = st.smallSkipTag, desc = "Defeat to advance & enter shop" },
        { kind = "big",   name = "Big Blind",   color = UI.COLORS.orange, badge = "B", reward = 4, tagId = st.bigSkipTag,   desc = "Bigger blind, better cash reward" },
    }
    local bossDef = data.BOSS_BLINDS[st.currentBossId] or {
        name = "Boss Blind", color = UI.COLORS.purple, reward = 5, description = "Ante Boss",
    }
    blinds[3] = {
        kind = "boss",
        name = bossDef.name,
        color = bossDef.color or UI.COLORS.purple,
        badge = "!",
        reward = bossDef.reward or 5,
        tagId = nil,
        desc = bossDef.description,
        isBoss = true,
    }

    for i, b in ipairs(blinds) do
        local bx = startX + (i - 1) * (colW + gap)
        local status = (st.blindProgress and st.blindProgress[b.kind]) or "locked"
        local isCurrent = (st.currentBlindKind == b.kind) and (status == "available")
        local bgCol = isCurrent and { b.color[1] * 0.28 + 0.10, b.color[2] * 0.28 + 0.10, b.color[3] * 0.28 + 0.12, 0.96 }
                      or { 0.11, 0.14, 0.16, 0.90 }
        local bdCol = isCurrent and UI.COLORS.gold or (status == "defeated" and UI.COLORS.green or { 0.28, 0.34, 0.38, 0.85 })
        local yOff = isCurrent and -6 or 10

        UI.drawPanel(bx, colY + yOff, colW, colH, bgCol, bdCol, 14, 6)

        -- Status Badge
        local stLabel = string.upper(status)
        local stCol = { 0.26, 0.31, 0.36, 1 }
        if isCurrent then
            stLabel = "CURRENT"
            stCol = b.color
        elseif status == "defeated" then
            stLabel = "DEFEATED"
            stCol = UI.COLORS.green
        elseif status == "skipped" then
            stLabel = "SKIPPED"
            stCol = UI.COLORS.orange
        elseif status == "locked" then
            stLabel = "UPCOMING"
        end
        UI.drawPill(bx + 24, colY + yOff + 18, colW - 48, 30, stLabel, stCol, UI.COLORS.white, 13)

        -- SELECT button at top for current blind (like original Balatro)
        local selRect = { x = bx + 28, y = colY + yOff + 60, w = colW - 56, h = 50 }
        if isCurrent then
            UI.drawButton(selRect, "SELECT", {
                color = UI.COLORS.orange,
                fontSize = 20,
                mouseX = app.mouseX,
                mouseY = app.mouseY,
            })
            app:addHitbox({ kind = "blind_select", id = b.kind, rect = selRect, priority = 15 })
        else
            UI.drawButton(selRect, status == "defeated" and "CLEARED" or (status == "skipped" and "SKIPPED" or "LOCKED"), {
                disabled = true,
                fontSize = 15,
            })
        end

        -- Name + chip emblem
        drawCenteredShadowedText(lg, b.name, bx + colW * 0.5, colY + yOff + 138, fitFont(b.name, colW - 30, 24, 15, true), UI.COLORS.white, 0.55)
        drawBlindChip(lg, bx + colW * 0.5, colY + yOff + 206, 44, b.color, b.badge, isCurrent and math_sin(app.time * 3.0) * 0.5 or 0)

        -- Target score box
        local tgt = stateMod.getBlindTarget(st, b.kind)
        UI.drawPanel(bx + 22, colY + yOff + 266, colW - 44, 78, { 0.08, 0.10, 0.12, 0.94 }, { 0.25, 0.30, 0.34, 1 }, 10, 2)
        drawCenteredShadowedText(lg, "Score at least", bx + colW * 0.5, colY + yOff + 284, UI.getFont(12, false), UI.COLORS.muted, 0.3)
        drawCenteredShadowedText(lg, UI.formatNumber(tgt), bx + colW * 0.5, colY + yOff + 312, fitFont(UI.formatNumber(tgt), colW - 60, 26, 16, true), UI.COLORS.red, 0.55)
        drawCenteredShadowedText(lg, "Reward: " .. string.rep("$", math_min(8, b.reward)), bx + colW * 0.5, colY + yOff + 334, UI.getFont(12, true), UI.COLORS.gold, 0.4)

        -- Description / Boss rule
        local df = fitFont(b.desc or "", colW - 38, 13, 11, b.isBoss)
        local descCol = b.isBoss and { 1.0, 0.88, 0.62, 1 } or UI.COLORS.cream
        if df then
            lg.setFont(df)
            local _, wrapped = df:getWrap(b.desc or "", colW - 38)
            local lineH = df:getHeight() + 3
            local startTY = colY + yOff + 368
            for li = 1, math_min(3, #wrapped) do
                drawCenteredShadowedText(lg, wrapped[li], bx + colW * 0.5, startTY + (li - 1) * lineH, df, descCol, 0.4)
            end
        end

        -- Skip Blind Tag preview & button for Small/Big
        if b.tagId then
            local tagDef = data.TAGS[b.tagId]
            local tagRect = { x = bx + 28, y = colY + yOff + 414, w = colW - 56, h = 32 }
            local tagCol = (tagDef and tagDef.color) or UI.COLORS.purple
            UI.drawPill(tagRect.x, tagRect.y, tagRect.w, tagRect.h, tagDef and tagDef.name or b.tagId, tagCol, UI.COLORS.white, 12)
            if tagDef then
                app:addHitbox({
                    kind = "tag_info",
                    id = b.tagId,
                    rect = tagRect,
                    priority = 12,
                    tooltip = {
                        title = tagDef.name,
                        lines = { tagDef.description or "" },
                        accent = tagCol,
                        badges = { { label = "SKIP TAG", color = tagCol } },
                        x = tagRect.x + tagRect.w * 0.5,
                        y = tagRect.y,
                    },
                })
            end

            if isCurrent then
                local skipRect = { x = bx + 44, y = colY + yOff + 452, w = colW - 88, h = 36 }
                UI.drawButton(skipRect, "SKIP BLIND", {
                    color = UI.COLORS.redDark,
                    fontSize = 13,
                    mouseX = app.mouseX,
                    mouseY = app.mouseY,
                })
                app:addHitbox({ kind = "blind_skip", id = b.kind, rect = skipRect, priority = 15 })
            end
        else
            UI.drawPill(bx + 54, colY + yOff + 436, colW - 108, 30, "CANNOT SKIP", { 0.22, 0.16, 0.24, 0.9 }, UI.COLORS.muted, 11)
        end
    end
end

-- ===================== HAND & DECK STACK HELPERS =====================
local function drawHandCards(lg, app, st, centerY, interactive, basePriority)
    basePriority = basePriority or 12
    local hand = st.hand or {}
    local n = #hand
    if n == 0 then return end

    local selMap = {}
    for _, id in ipairs(st.selectedCardIds or {}) do
        selMap[id] = true
    end

    local cardW, cardH = 96, 134
    local maxSpan = math_min(690, math_max(180, (n - 1) * 90))
    local step = (n > 1) and (maxSpan / (n - 1)) or 0
    local centerX = 724
    local startX = centerX - ((n - 1) * step) * 0.5
    local t = app.time

    -- Compute targets
    for i, card in ipairs(hand) do
        local norm = (n > 1) and ((i - 1) / (n - 1) - 0.5) * 2 or 0
        local tx = startX + (i - 1) * step
        local archY = (norm * norm) * 18
        local isSel = selMap[card.id] == true
        local isHov = interactive and (app.hovered and app.hovered.kind == "hand_card" and app.hovered.id == card.id)
        local isDragging = (app.drag.active and app.drag.kind == "hand" and app.drag.id == card.id)
        local ty = centerY + archY - (isSel and 28 or 0) - (isHov and 14 or 0)
        local rot = norm * 0.09

        local ca = app:getCardAnim(card.id, tx, ty, rot, 1.0)
        ca.targetX = isDragging and app.mouseX or tx
        ca.targetY = isDragging and app.mouseY or ty
        ca.targetRot = isDragging and 0.06 or rot
        ca.targetScale = isDragging and 1.09 or (isHov and 1.07 or (isSel and 1.04 or 1.0))
    end

    -- Draw non-dragged cards first, hovered/dragged on top
    for pass = 1, 2 do
        for i, card in ipairs(hand) do
            local isDragging = (app.drag.active and app.drag.kind == "hand" and app.drag.id == card.id)
            local isHov = interactive and (app.hovered and app.hovered.kind == "hand_card" and app.hovered.id == card.id)
            local isTop = isDragging or isHov
            if (pass == 1 and not isTop) or (pass == 2 and isTop) then
                local ca = app:getCardAnim(card.id)
                local isSel = selMap[card.id] == true
                local isActiveHeld = (app.scoringAnim.active and app.scoringAnim.activeSourceType == "held_card" and app.scoringAnim.activeSourceId == card.id)
                local shakeX = (ca.shake > 0.2) and math_sin(t * 58 + i) * ca.shake or 0
                local shakeY = (ca.shake > 0.2) and math_cos(t * 51 + i) * ca.shake * 0.6 or 0
                local sc = ca.scale * (1 + ca.bounce * 0.10)
                local backCol, backAcc = getDeckBackColors(st.deckId)

                CardRenderer.drawPlayingCard(card, ca.x, ca.y, cardW, cardH, {
                    rot = ca.rot,
                    scale = sc,
                    hovered = isHov,
                    selected = isSel,
                    highlightScore = isActiveHeld,
                    highContrast = app.settings.highContrastSuits,
                    backColor = backCol,
                    backAccent = backAcc,
                    shakeX = shakeX,
                    shakeY = shakeY,
                    time = t,
                })

                if interactive then
                    local title, lines, accent, badges = buildCardTooltip(card, st)
                    app:addHitbox({
                        kind = "hand_card",
                        id = card.id,
                        index = i,
                        rect = { x = ca.x - cardW * 0.5, y = ca.y - cardH * 0.5, w = cardW, h = cardH },
                        priority = isDragging and (basePriority + 28) or (isHov and (basePriority + 18) or (basePriority + i * 0.1)),
                        tooltip = { title = title, lines = lines, accent = accent, badges = badges, x = ca.x, y = ca.y - cardH * 0.5 - 8 },
                    })
                end
            end
        end
    end
end

local function drawDeckStack(lg, app, st)
    local dx, dy = 1196, 616
    local cw, ch = 78, 108
    local drawCount = #(st.drawPile or {})
    local totalCount = #(st.fullDeck or {})
    local backCol, backAcc = getDeckBackColors(st.deckId)
    local isHov = (app.hovered and app.hovered.kind == "btn_deck_view")

    local layers = math_min(5, math_max(1, math_floor(drawCount / 10) + 1))
    for i = layers, 1, -1 do
        local ox = (i - 1) * 2.5
        local oy = (i - 1) * -2.5
        CardRenderer.drawPlayingCard({ suit = "spades", rank = 14 }, dx + ox, dy + oy - (isHov and 4 or 0), cw, ch, {
            faceDown = true,
            backColor = backCol,
            backAccent = backAcc,
            hovered = (i == 1 and isHov),
            scale = (i == 1 and isHov) and 1.05 or 1.0,
            time = app.time,
        })
    end

    UI.drawPill(dx - 38, dy + 60, 76, 22, tostring(drawCount) .. "/" .. tostring(totalCount), { 0.08, 0.10, 0.13, 0.94 }, UI.COLORS.cream, 11, {
        borderColor = isHov and UI.COLORS.gold or { 0.35, 0.42, 0.48, 0.9 },
    })

    app:addHitbox({
        kind = "btn_deck_view",
        id = "deck",
        rect = { x = dx - 44, y = dy - 60, w = 96, h = 144 },
        priority = 18,
        tooltip = {
            title = "Your Deck",
            lines = { tostring(drawCount) .. " remaining in draw pile", tostring(totalCount) .. " total cards", "Click to view deck" },
            accent = backCol,
            x = dx,
            y = dy - 66,
        },
    })
end

-- ===================== PLAYING & SCORING ARENA =====================
local function drawPlayingAndScoring(lg, app, st)
    local t = app.time
    local centerX = 724

    -- Upper table guide / Boss warning / Active scoring event
    if st.phase == "scoring" and st.pendingScoring then
        local res = st.pendingScoring
        local scoringMap = {}
        for _, cid in ipairs(res.scoringCardIds or {}) do
            scoringMap[cid] = true
        end

        local played = res.playedCards or st.lastPlayedCards or {}
        local n = #played
        local cardW, cardH = 104, 146
        local step = math_min(126, (n > 1) and (680 / (n - 1)) or 0)
        local startX = centerX - ((n - 1) * step) * 0.5
        local baseY = 296

        for i, card in ipairs(played) do
            if not app.scoringAnim.shatteredMap[card.id] then
                local isScoringCard = scoringMap[card.id] == true
                local isActive = (app.scoringAnim.activeSourceType == "card" and app.scoringAnim.activeSourceId == card.id)
                local norm = (n > 1) and ((i - 1) / (n - 1) - 0.5) * 2 or 0
                local tx = startX + (i - 1) * step
                local ty = baseY + (norm * norm) * 8 - (isScoringCard and 16 or -14) - (isActive and 12 or 0)
                local pa = app:getPlayedAnim(card.id, tx, ty, norm * 0.04, 1.0)
                pa.targetX = tx
                pa.targetY = ty
                pa.targetRot = norm * 0.04
                pa.targetScale = isActive and 1.14 or (isScoringCard and 1.04 or 0.90)

                local shakeX = (pa.shake > 0.2) and math_sin(t * 60 + i) * pa.shake or 0
                local shakeY = (pa.shake > 0.2) and math_cos(t * 52 + i) * pa.shake * 0.6 or 0
                local sc = pa.scale * (1 + pa.bounce * 0.14)
                local backCol, backAcc = getDeckBackColors(st.deckId)

                CardRenderer.drawPlayingCard(card, pa.x, pa.y, cardW, cardH, {
                    rot = pa.rot,
                    scale = sc,
                    highlightScore = isActive,
                    dimmed = not isScoringCard,
                    highContrast = app.settings.highContrastSuits,
                    backColor = backCol,
                    backAccent = backAcc,
                    shakeX = shakeX,
                    shakeY = shakeY,
                    time = t,
                })
            end
        end

        UI.drawPill(centerX - 110, 174, 220, 26, "Click / Space to fast-forward", { 0.06, 0.09, 0.12, 0.78 }, UI.COLORS.muted, 11)
    elseif st.phase == "playing" then
        -- Active Boss reminder banner if boss blind
        if st.currentBlindKind == "boss" and st.currentBossId then
            local bDef = data.BOSS_BLINDS[st.currentBossId]
            if bDef then
                local bCol = bDef.color or UI.COLORS.purple
                UI.drawPanel(centerX - 240, 210, 480, 56, { bCol[1] * 0.35, bCol[2] * 0.35, bCol[3] * 0.35, 0.85 }, bCol, 12, 3)
                drawCenteredShadowedText(lg, bDef.name .. " — " .. bDef.description, centerX, 238, fitFont(bDef.name .. " — " .. bDef.description, 452, 15, 11, true), UI.COLORS.cream, 0.45)
            end
        else
            drawCenteredShadowedText(lg, "Select 1 to 5 cards to play or discard", centerX, 290, UI.getFont(16, true), { 1, 1, 1, 0.28 }, 0.2)
        end
    end

    -- Hand fan
    drawHandCards(lg, app, st, 492, st.phase == "playing")

    -- Bottom action bar
    local barY = 618
    local canPlay, playReason = stateMod.canPlayHand(st)
    local selCount = #(st.selectedCardIds or {})
    local canDiscard = (st.phase == "playing") and (st.discardsLeft or 0) > 0 and selCount >= 1 and selCount <= 5

    local playRect = { x = 368, y = barY, w = 216, h = 68 }
    UI.drawButton(playRect, "Play Hand", {
        color = UI.COLORS.blue,
        disabled = not canPlay,
        fontSize = 21,
        subtitle = (st.phase == "playing" and selCount > 0) and (tostring(selCount) .. " selected") or nil,
        subColor = { 0.85, 0.95, 1.0, 0.9 },
        mouseX = app.mouseX,
        mouseY = app.mouseY,
    })
    app:addHitbox({
        kind = "btn_play_hand",
        id = "play_hand",
        rect = playRect,
        priority = 18,
        tooltip = (not canPlay and st.phase == "playing") and {
            title = "Cannot Play",
            lines = { playReason or "Select 1 to 5 cards" },
            accent = UI.COLORS.red,
            x = playRect.x + playRect.w * 0.5,
            y = playRect.y,
        } or nil,
    })

    -- Sort Hand pill box
    local sortX = 602
    UI.drawPanel(sortX, barY, 212, 68, { 0.12, 0.15, 0.18, 0.92 }, { 0.26, 0.31, 0.36, 0.9 }, 10, 4)
    drawCenteredShadowedText(lg, "Sort Hand", sortX + 106, barY + 14, UI.getFont(12, true), UI.COLORS.cream, 0.35)
    local rankRect = { x = sortX + 10, y = barY + 28, w = 92, h = 32 }
    local suitRect = { x = sortX + 110, y = barY + 28, w = 92, h = 32 }
    UI.drawButton(rankRect, "Rank", {
        color = UI.COLORS.orange,
        active = (st.sortMode == "rank"),
        fontSize = 14,
        shadowOffset = 3,
        mouseX = app.mouseX,
        mouseY = app.mouseY,
    })
    UI.drawButton(suitRect, "Suit", {
        color = UI.COLORS.orange,
        active = (st.sortMode == "suit"),
        fontSize = 14,
        shadowOffset = 3,
        mouseX = app.mouseX,
        mouseY = app.mouseY,
    })
    app:addHitbox({ kind = "btn_sort_rank", id = "rank", rect = rankRect, priority = 18 })
    app:addHitbox({ kind = "btn_sort_suit", id = "suit", rect = suitRect, priority = 18 })

    local discRect = { x = 832, y = barY, w = 216, h = 68 }
    UI.drawButton(discRect, "Discard", {
        color = UI.COLORS.red,
        disabled = not canDiscard,
        fontSize = 21,
        mouseX = app.mouseX,
        mouseY = app.mouseY,
    })
    app:addHitbox({ kind = "btn_discard", id = "discard", rect = discRect, priority = 18 })

    drawDeckStack(lg, app, st)
end

-- ===================== CASHOUT =====================
local function drawCashout(lg, app, st)
    local co = st.cashout
    if not co then return end
    local cx, cy = 777, 434
    local w, h = 480, 466
    local x, y = cx - w * 0.5, cy - h * 0.5

    UI.drawPanel(x, y, w, h, { 0.11, 0.14, 0.17, 0.96 }, UI.COLORS.gold, 16, 7)

    -- Big gold CASH OUT button at top
    local btnRect = { x = x + 36, y = y + 24, w = w - 72, h = 64 }
    UI.drawButton(btnRect, "CASH OUT: $" .. tostring(co.total or 0), {
        color = UI.COLORS.gold,
        textColor = UI.COLORS.dark,
        fontSize = 24,
        mouseX = app.mouseX,
        mouseY = app.mouseY,
    })
    app:addHitbox({ kind = "btn_cashout", id = "cashout", rect = btnRect, priority = 20 })

    -- Itemized receipt rows
    local rows = {}
    local blindTitle = (co.blindKind == "big") and "Big Blind" or ((co.blindKind == "boss") and ((data.BOSS_BLINDS[co.bossId] and data.BOSS_BLINDS[co.bossId].name) or "Boss Blind") or "Small Blind")
    rows[#rows + 1] = { label = blindTitle .. " Reward", val = co.reward or 0, col = UI.COLORS.white }
    if (co.handsBonus or 0) > 0 then
        rows[#rows + 1] = { label = tostring(co.handsLeft or 0) .. " Remaining Hands", val = co.handsBonus, col = UI.COLORS.blue }
    end
    if (co.discardsBonus or 0) > 0 then
        rows[#rows + 1] = { label = tostring(co.discardsLeft or 0) .. " Remaining Discards", val = co.discardsBonus, col = UI.COLORS.red }
    end
    if (co.interest or 0) > 0 then
        rows[#rows + 1] = { label = "Interest Earned", val = co.interest, col = UI.COLORS.gold }
    end
    if (co.investmentBonus or 0) > 0 then
        rows[#rows + 1] = { label = "Investment Tag", val = co.investmentBonus, col = UI.COLORS.orange }
    end
    if (co.endOfRoundMoney or 0) > 0 then
        rows[#rows + 1] = { label = "Gold Cards & Jokers", val = co.endOfRoundMoney, col = UI.COLORS.gold }
    end

    local ry = y + 114
    local rowH = 38
    for _, row in ipairs(rows) do
        drawShadowedText(lg, row.label, x + 36, ry + 8, UI.getFont(15, true), row.col, 0.35)
        local dollars = "$" .. tostring(row.val)
        local df = UI.getFont(18, true)
        local dw = df:getWidth(dollars)
        drawShadowedText(lg, dollars, x + w - 36 - dw, ry + 6, df, UI.COLORS.gold, 0.45)

        lg.setColor(0.32, 0.38, 0.44, 0.45)
        lg.setLineWidth(1.5)
        lg.line(x + 36, ry + rowH - 2, x + w - 36, ry + rowH - 2)
        ry = ry + rowH
    end

    if co.notes and #co.notes > 0 then
        local ny = math_max(ry + 14, y + h - 102)
        UI.drawPanel(x + 32, ny, w - 64, y + h - ny - 20, { 0.08, 0.10, 0.13, 0.9 }, { 0.25, 0.30, 0.35, 1 }, 8, 2)
        local nf = UI.getFont(12, false)
        for i = 1, math_min(3, #co.notes) do
            drawCenteredShadowedText(lg, co.notes[i], cx, ny + 18 + (i - 1) * 20, nf, UI.COLORS.cream, 0.3)
        end
    end
end

-- ===================== SHOP =====================
local function drawShop(lg, app, st)
    local shop = st.shop
    if not shop then return end
    local t = app.time

    -- Shop neon header sign
    UI.drawPanel(290, 168, 974, 54, { 0.11, 0.15, 0.17, 0.94 }, UI.COLORS.red, 12, 4)
    drawCenteredShadowedText(lg, "SHOP", 777, 195, UI.getFont(28, true), UI.COLORS.gold, 0.6)
    UI.drawPill(308, 181, 160, 28, "Improve your run!", { 0.18, 0.22, 0.26, 1 }, UI.COLORS.cream, 12)
    UI.drawPill(1096, 181, 150, 28, "Hold: $" .. UI.formatNumber(st.money or 0), { 0.16, 0.20, 0.23, 1 }, UI.COLORS.gold, 12)

    -- Left column: Next Round & Reroll & Voucher Stand
    local lx, lw = 304, 214
    local nextRect = { x = lx, y = 238, w = lw, h = 92 }
    UI.drawButton(nextRect, "Next Round", {
        color = UI.COLORS.orange,
        fontSize = 22,
        mouseX = app.mouseX,
        mouseY = app.mouseY,
    })
    app:addHitbox({ kind = "shop_next_round", id = "next_round", rect = nextRect, priority = 15 })

    local rerollCost = shop.rerollCost or 5
    local canReroll = (st.money or 0) >= rerollCost and not st.activePack
    local rerollRect = { x = lx, y = 342, w = lw, h = 84 }
    UI.drawButton(rerollRect, "Reroll", {
        color = UI.COLORS.green,
        disabled = not canReroll,
        fontSize = 20,
        subtitle = "$" .. tostring(rerollCost),
        subColor = UI.COLORS.gold,
        mouseX = app.mouseX,
        mouseY = app.mouseY,
    })
    app:addHitbox({ kind = "shop_reroll", id = "reroll", rect = rerollRect, priority = 15 })

    -- Ante Voucher stand
    UI.drawPanel(lx, 444, lw, 246, { 0.08, 0.11, 0.13, 0.88 }, { 0.26, 0.31, 0.36, 0.9 }, 12, 4)
    drawCenteredShadowedText(lg, "ANTE VOUCHER", lx + lw * 0.5, 464, UI.getFont(12, true), UI.COLORS.muted, 0.35)
    local v = shop.voucher
    if v and not v.sold then
        local vDef = data.VOUCHERS[v.id] or v
        local vx, vy = lx + lw * 0.5, 550
        local isHov = app.hovered and app.hovered.kind == "shop_voucher"
        CardRenderer.drawVoucher(vDef, vx, vy, 108, 130, { hovered = isHov, scale = isHov and 1.05 or 1.0, time = t })
        UI.drawPill(vx - 30, vy - 78, 60, 22, "$" .. tostring(v.cost), UI.COLORS.gold, UI.COLORS.dark, 12)

        local canBuyV = (st.money or 0) >= v.cost and not st.activePack
        local buyVRect = { x = lx + 28, y = 638, w = lw - 56, h = 38 }
        UI.drawButton(buyVRect, "REDEEM", {
            color = UI.COLORS.red,
            disabled = not canBuyV,
            fontSize = 14,
            mouseX = app.mouseX,
            mouseY = app.mouseY,
        })
        app:addHitbox({ kind = "shop_buy_voucher", id = v.id, rect = buyVRect, priority = 16 })
        app:addHitbox({
            kind = "shop_voucher",
            id = v.id,
            rect = { x = vx - 56, y = vy - 68, w = 112, h = 136 },
            priority = 14,
            tooltip = {
                title = v.name,
                lines = { v.description or "", { text = "Cost: $" .. tostring(v.cost), color = { 0.65, 0.44, 0.02, 1 } } },
                accent = vDef.color or UI.COLORS.red,
                badges = { { label = "VOUCHER", color = vDef.color or UI.COLORS.red } },
                x = vx,
                y = vy - 68,
            },
        })
    else
        drawCenteredShadowedText(lg, "SOLD OUT", lx + lw * 0.5, 560, UI.getFont(16, true), UI.COLORS.muted, 0.35)
    end

    -- Top Item Shelf (Jokers / Planets / Tarots)
    local sx, sy, sw, sh = 538, 238, 712, 226
    UI.drawPanel(sx, sy, sw, sh, { 0.08, 0.11, 0.13, 0.88 }, { 0.26, 0.31, 0.36, 0.9 }, 12, 4)
    local items = shop.items or {}
    local nItems = #items
    local itemSlotW = (nItems > 0) and (sw - 40) / math_max(2, nItems) or 220

    for i, item in ipairs(items) do
        local ix = sx + 20 + (i - 0.5) * itemSlotW
        local iy = sy + 96
        if not item.sold then
            local canAfford = (st.money or 0) >= item.cost and not st.activePack
            local hasRoom = (item.kind == "joker") and (#st.jokers < st.maxJokers) or (#st.consumables < st.maxConsumables)

            UI.drawPill(ix - 30, sy + 10, 60, 22, item.cost == 0 and "FREE!" or ("$" .. tostring(item.cost)),
                item.cost == 0 and UI.COLORS.green or UI.COLORS.gold, UI.COLORS.dark, 12)

            if item.kind == "joker" and item.joker then
                local def = jokersMod.JOKER_DEFS[item.joker.defId] or jokersMod.JOKER_DEFS.joker
                local isHov = app.hovered and app.hovered.kind == "shop_item_card" and app.hovered.id == item.id
                CardRenderer.drawJoker(item.joker, def, ix, iy + 6, 94, 122, { hovered = isHov, scale = isHov and 1.06 or 1.0, time = t })
                local title, lines, accent, badges = buildJokerTooltip(item.joker, st, false)
                lines[#lines + 1] = { text = "Cost: $" .. tostring(item.cost), color = { 0.65, 0.44, 0.02, 1 } }
                app:addHitbox({
                    kind = "shop_item_card",
                    id = item.id,
                    rect = { x = ix - 48, y = iy - 56, w = 96, h = 124 },
                    priority = 14,
                    tooltip = { title = title, lines = lines, accent = accent, badges = badges, x = ix, y = iy - 62 },
                })

                local buyRect = { x = ix - 56, y = sy + sh - 46, w = 112, h = 34 }
                UI.drawButton(buyRect, hasRoom and "BUY" or "FULL", {
                    color = UI.COLORS.green,
                    disabled = not (canAfford and hasRoom),
                    fontSize = 13,
                    mouseX = app.mouseX,
                    mouseY = app.mouseY,
                })
                app:addHitbox({ kind = "shop_buy_item", id = item.id, rect = buyRect, priority = 16 })
            elseif item.kind == "consumable" and item.consumable then
                local def = data.getConsumableDef(item.consumable.defId) or item.consumable
                local isHov = app.hovered and app.hovered.kind == "shop_item_card" and app.hovered.id == item.id
                CardRenderer.drawConsumable(def, ix, iy + 6, 86, 118, { hovered = isHov, scale = isHov and 1.06 or 1.0, time = t })
                local title, lines, accent, badges = buildConsumableTooltip(item.consumable, item.cost)
                app:addHitbox({
                    kind = "shop_item_card",
                    id = item.id,
                    rect = { x = ix - 45, y = iy - 54, w = 90, h = 120 },
                    priority = 14,
                    tooltip = { title = title, lines = lines, accent = accent, badges = badges, x = ix, y = iy - 60 },
                })

                local needsTargets = (def.minTargets or 0) > 0
                if not needsTargets then
                    local buyRect = { x = ix - 78, y = sy + sh - 46, w = 72, h = 34 }
                    local useRect = { x = ix + 4, y = sy + sh - 46, w = 78, h = 34 }
                    UI.drawButton(buyRect, "BUY", {
                        color = UI.COLORS.green,
                        disabled = not (canAfford and hasRoom),
                        fontSize = 12,
                        mouseX = app.mouseX,
                        mouseY = app.mouseY,
                    })
                    UI.drawButton(useRect, "BUY&USE", {
                        color = UI.COLORS.blue,
                        disabled = not canAfford,
                        fontSize = 10,
                        mouseX = app.mouseX,
                        mouseY = app.mouseY,
                    })
                    app:addHitbox({ kind = "shop_buy_item", id = item.id, rect = buyRect, priority = 16 })
                    app:addHitbox({ kind = "shop_buy_use", id = item.id, rect = useRect, priority = 16 })
                else
                    local buyRect = { x = ix - 56, y = sy + sh - 46, w = 112, h = 34 }
                    UI.drawButton(buyRect, hasRoom and "BUY" or "FULL", {
                        color = UI.COLORS.green,
                        disabled = not (canAfford and hasRoom),
                        fontSize = 13,
                        mouseX = app.mouseX,
                        mouseY = app.mouseY,
                    })
                    app:addHitbox({ kind = "shop_buy_item", id = item.id, rect = buyRect, priority = 16 })
                end
            end
        else
            drawCenteredShadowedText(lg, "SOLD", ix, iy + 6, UI.getFont(16, true), { 0.45, 0.50, 0.55, 0.55 }, 0.2)
        end
    end

    -- Bottom Booster Packs Shelf
    local px, py, pw, ph = 538, 480, 712, 210
    UI.drawPanel(px, py, pw, ph, { 0.08, 0.11, 0.13, 0.88 }, { 0.26, 0.31, 0.36, 0.9 }, 12, 4)
    drawCenteredShadowedText(lg, "BOOSTER PACKS", px + 96, py + 18, UI.getFont(12, true), UI.COLORS.muted, 0.35)

    local packs = shop.packs or {}
    for i, pk in ipairs(packs) do
        local pkx = px + 220 + (i - 1) * 268
        local pky = py + 94
        if not pk.sold then
            local tpl = data.PACK_TEMPLATES[pk.defId] or pk
            local isHov = app.hovered and app.hovered.kind == "shop_pack_card" and app.hovered.id == pk.id
            CardRenderer.drawPack(tpl, pkx, pky, 102, 134, { hovered = isHov, scale = isHov and 1.07 or 1.0, time = t })
            UI.drawPill(pkx - 30, py + 8, 60, 22, pk.cost == 0 and "FREE!" or ("$" .. tostring(pk.cost)),
                pk.cost == 0 and UI.COLORS.green or UI.COLORS.gold, UI.COLORS.dark, 12)

            local canOpen = (st.money or 0) >= pk.cost and not st.activePack
            local openRect = { x = pkx - 56, y = py + ph - 42, w = 112, h = 32 }
            UI.drawButton(openRect, "OPEN", {
                color = UI.COLORS.purple,
                disabled = not canOpen,
                fontSize = 13,
                mouseX = app.mouseX,
                mouseY = app.mouseY,
            })
            app:addHitbox({ kind = "shop_buy_pack", id = pk.id, rect = openRect, priority = 16 })
            app:addHitbox({
                kind = "shop_pack_card",
                id = pk.id,
                rect = { x = pkx - 52, y = pky - 68, w = 104, h = 136 },
                priority = 14,
                tooltip = {
                    title = pk.name,
                    lines = { tpl.description or "", { text = "Cost: $" .. tostring(pk.cost), color = { 0.65, 0.44, 0.02, 1 } } },
                    accent = tpl.color or UI.COLORS.purple,
                    badges = { { label = string.upper(pk.kind or "PACK"), color = tpl.color or UI.COLORS.purple } },
                    x = pkx,
                    y = pky - 72,
                },
            })
        else
            drawCenteredShadowedText(lg, "OPENED", pkx, pky, UI.getFont(15, true), { 0.45, 0.50, 0.55, 0.55 }, 0.2)
        end
    end

    -- Active Booster Pack Overlay
    if st.activePack then
        local pack = st.activePack
        local tHand = st.tempHandActive
        lg.setColor(0.03, 0.04, 0.08, 0.80)
        lg.rectangle("fill", 278, 162, 1002, 558, 12, 12)
        app:addHitbox({ kind = "pack_bg", id = "pack_bg", rect = { x = 278, y = 162, w = 1002, h = 558 }, priority = 45 })

        local titleY = tHand and 196 or 230
        local optY = tHand and 308 or 402
        drawCenteredShadowedText(lg, pack.name, 777, titleY, UI.getFont(28, true), UI.COLORS.gold, 0.6)
        UI.drawPill(692, titleY + 24, 170, 26, "Choose " .. tostring(pack.picksLeft or 1), UI.COLORS.purple, UI.COLORS.white, 13)

        local opts = pack.options or {}
        local nOpts = #opts
        local gap = math_min(144, (nOpts > 1) and (660 / (nOpts - 1)) or 0)
        local startX = 777 - ((nOpts - 1) * gap) * 0.5

        for i, opt in ipairs(opts) do
            local ox = startX + (i - 1) * gap
            local isHov = app.hovered and app.hovered.kind == "pack_opt_card" and app.hovered.id == opt.id
            local cardW, cardH = 98, 132
            local title, lines, accent, badges = "", {}, UI.COLORS.purple, {}
            local consKind = nil
            local btnLabel = "SELECT"

            if opt.kind == "joker" and opt.joker then
                local def = jokersMod.JOKER_DEFS[opt.joker.defId] or jokersMod.JOKER_DEFS.joker
                CardRenderer.drawJoker(opt.joker, def, ox, optY, cardW, cardH, { hovered = isHov, scale = isHov and 1.07 or 1.0, time = t })
                title, lines, accent, badges = buildJokerTooltip(opt.joker, st, false)
            elseif opt.kind == "card" and opt.card then
                local backCol, backAcc = getDeckBackColors(st.deckId)
                CardRenderer.drawPlayingCard(opt.card, ox, optY, cardW, cardH, {
                    hovered = isHov,
                    scale = isHov and 1.07 or 1.0,
                    highContrast = app.settings.highContrastSuits,
                    backColor = backCol,
                    backAccent = backAcc,
                    time = t,
                })
                title, lines, accent, badges = buildCardTooltip(opt.card, st)
                btnLabel = "ADD"
            elseif opt.kind == "consumable" and opt.consumable then
                local def = data.getConsumableDef(opt.consumable.defId) or opt.consumable
                consKind = def.kind
                CardRenderer.drawConsumable(def, ox, optY, 92, 128, { hovered = isHov, scale = isHov and 1.07 or 1.0, time = t })
                title, lines, accent, badges = buildConsumableTooltip(opt.consumable)
                btnLabel = "USE"
            end

            local pickRect = { x = ox - 44, y = optY + cardH * 0.5 + 10, w = 88, h = 30 }
            UI.drawButton(pickRect, btnLabel, {
                color = UI.COLORS.green,
                fontSize = 12,
                mouseX = app.mouseX,
                mouseY = app.mouseY,
            })
            app:addHitbox({ kind = "pack_pick", id = opt.id, optKind = opt.kind, consKind = consKind, rect = pickRect, priority = 55 })
            app:addHitbox({
                kind = "pack_opt_card",
                id = opt.id,
                rect = { x = ox - cardW * 0.5, y = optY - cardH * 0.5, w = cardW, h = cardH },
                priority = 52,
                tooltip = { title = title, lines = lines, accent = accent, badges = badges, x = ox, y = optY - cardH * 0.5 - 6 },
            })
        end

        -- Temporary hand for Arcana / Spectral packs
        if tHand then
            drawHandCards(lg, app, st, 558, true, 52)
        end

        local skipRect = { x = 1126, y = 656, w = 118, h = 40 }
        UI.drawButton(skipRect, "SKIP", { color = UI.COLORS.red, fontSize = 15, mouseX = app.mouseX, mouseY = app.mouseY })
        app:addHitbox({ kind = "pack_skip", id = "skip", rect = skipRect, priority = 56 })
    end
end

-- ===================== VICTORY / GAME OVER =====================
local function drawEndScreen(lg, app, st)
    local isWin = (st.phase == "victory")
    local cx, cy = 777, 437
    local w, h = 580, 446
    local x, y = cx - w * 0.5, cy - h * 0.5
    local accent = isWin and UI.COLORS.gold or UI.COLORS.red

    UI.drawPanel(x, y, w, h, { 0.10, 0.13, 0.16, 0.96 }, accent, 16, 7)
    drawCenteredShadowedText(lg, isWin and "YOU WIN!" or "GAME OVER", cx, y + 54, UI.getFont(44, true), accent, 0.65)
    drawCenteredShadowedText(lg, isWin and "Ante 8 Boss Defeated!" or "Out of hands!", cx, y + 96, UI.getFont(17, true), UI.COLORS.cream, 0.4)

    -- Stats grid
    local stats = st.stats or {}
    local rows = {
        { "Best Hand", UI.formatNumber(stats.bestHandScore or 0), UI.COLORS.blue },
        { "Ante Reached", tostring(st.ante or 1), UI.COLORS.orange },
        { "Round", tostring(st.round or 0), UI.COLORS.orange },
        { "Hands Played", tostring(stats.handsPlayed or 0), UI.COLORS.blue },
        { "Blinds Beaten", tostring(stats.blindsBeaten or 0), UI.COLORS.green },
        { "Money Earned", "$" .. UI.formatNumber(stats.moneyEarned or 0), UI.COLORS.gold },
    }
    local gy = y + 130
    local cellW = 248
    local cellH = 52
    for i, r in ipairs(rows) do
        local col = (i - 1) % 2
        local row = math_floor((i - 1) / 2)
        local rx = x + 32 + col * (cellW + 20)
        local ry = gy + row * (cellH + 12)
        UI.drawPanel(rx, ry, cellW, cellH, { 0.15, 0.19, 0.22, 1 }, { 0.25, 0.30, 0.35, 1 }, 8, 2)
        drawShadowedText(lg, r[1], rx + 14, ry + 16, UI.getFont(14, false), UI.COLORS.muted, 0.3)
        local vf = fitFont(r[2], 124, 20, 12, true)
        drawShadowedText(lg, r[2], rx + cellW - 14 - vf:getWidth(r[2]), ry + 14, vf, r[3], 0.45)
    end

    UI.drawPill(cx - 104, y + 326, 208, 26, "SEED: " .. tostring(st.seed or ""), { 0.08, 0.10, 0.13, 1 }, UI.COLORS.cream, 12)

    local by = y + 368
    if isWin then
        local endRect = { x = x + 30, y = by, w = 176, h = 52 }
        local newRect = { x = x + 216, y = by, w = 160, h = 52 }
        local menuRect = { x = x + 386, y = by, w = 164, h = 52 }
        UI.drawButton(endRect, "ENDLESS", { color = UI.COLORS.purple, fontSize = 17, mouseX = app.mouseX, mouseY = app.mouseY })
        UI.drawButton(newRect, "NEW RUN", { color = UI.COLORS.blue, fontSize = 17, mouseX = app.mouseX, mouseY = app.mouseY })
        UI.drawButton(menuRect, "MAIN MENU", { color = UI.COLORS.orange, fontSize = 16, mouseX = app.mouseX, mouseY = app.mouseY })
        app:addHitbox({ kind = "btn_endless", id = "endless", rect = endRect, priority = 25 })
        app:addHitbox({ kind = "btn_new_run", id = "new_run", rect = newRect, priority = 25 })
        app:addHitbox({ kind = "btn_main_menu", id = "main_menu", rect = menuRect, priority = 25 })
    else
        local newRect = { x = x + 70, y = by, w = 200, h = 54 }
        local menuRect = { x = x + 310, y = by, w = 200, h = 54 }
        UI.drawButton(newRect, "NEW RUN", { color = UI.COLORS.blue, fontSize = 19, mouseX = app.mouseX, mouseY = app.mouseY })
        UI.drawButton(menuRect, "MAIN MENU", { color = UI.COLORS.orange, fontSize = 19, mouseX = app.mouseX, mouseY = app.mouseY })
        app:addHitbox({ kind = "btn_new_run", id = "new_run", rect = newRect, priority = 25 })
        app:addHitbox({ kind = "btn_main_menu", id = "main_menu", rect = menuRect, priority = 25 })
    end
end

-- ===================== MODALS =====================
local function drawModalBackdrop(lg, app, w, h)
    -- Cover entire widescreen/ultrawide canvas cleanly without hard edge strips
    lg.setColor(0.02, 0.03, 0.06, 0.48)
    lg.rectangle("fill", -2400, -2400, VW + 4800, VH + 4800)
    -- Swallows clicks behind modal
    app:addHitbox({ kind = "modal_bg", id = "bg", rect = { x = 0, y = 0, w = VW, h = VH }, priority = 90 })
    local mx, my = (VW - w) * 0.5, (VH - h) * 0.5
    return mx, my
end

local function drawDeckSelectModal(lg, app)
    local mw, mh = 960, 560
    local mx, my = drawModalBackdrop(lg, app, mw, mh)
    UI.drawPanel(mx, my, mw, mh, { 0.11, 0.14, 0.17, 0.98 }, UI.COLORS.blue, 16, 7)

    drawCenteredShadowedText(lg, "CHOOSE YOUR DECK", mx + mw * 0.5, my + 34, UI.getFont(28, true), UI.COLORS.gold, 0.55)

    local closeRect = { x = mx + mw - 50, y = my + 16, w = 34, h = 34 }
    UI.drawButton(closeRect, "X", { color = UI.COLORS.red, fontSize = 15, shadowOffset = 3, mouseX = app.mouseX, mouseY = app.mouseY })
    app:addHitbox({ kind = "modal_close", id = "close", rect = closeRect, priority = 100 })

    -- 7 Starter Decks row
    local deckIds = data.DECK_ORDER
    local slotW = 122
    local gap = 10
    local totalW = #deckIds * slotW + (#deckIds - 1) * gap
    local startX = mx + (mw - totalW) * 0.5
    local deckY = my + 148

    for i, dId in ipairs(deckIds) do
        local def = data.DECKS[dId]
        local dx = startX + (i - 1) * (slotW + gap) + slotW * 0.5
        local isSel = (app.selectedDeckId == dId)
        local isHov = app.hovered and app.hovered.kind == "deck_pick" and app.hovered.id == dId

        CardRenderer.drawPlayingCard({ suit = "spades", rank = 14 }, dx, deckY - (isSel and 10 or 0), 96, 134, {
            faceDown = true,
            backColor = { def.color[1], def.color[2], def.color[3], 1 },
            backAccent = { 0.98, 0.94, 0.86, 1 },
            hovered = isHov,
            selected = isSel,
            scale = isSel and 1.07 or (isHov and 1.04 or 0.96),
            time = app.time,
        })
        drawCenteredShadowedText(lg, def.name:gsub(" Deck", ""), dx, deckY + 86, UI.getFont(13, true), isSel and UI.COLORS.gold or UI.COLORS.cream, 0.45)

        app:addHitbox({
            kind = "deck_pick",
            id = dId,
            rect = { x = dx - 54, y = deckY - 76, w = 108, h = 178 },
            priority = 98,
        })
    end

    -- Selected Deck details panel
    local selDef = data.DECKS[app.selectedDeckId] or data.DECKS.red
    UI.drawPanel(mx + 60, my + 266, mw - 120, 118, { 0.08, 0.11, 0.13, 0.95 }, selDef.color, 12, 3)
    drawCenteredShadowedText(lg, selDef.name, mx + mw * 0.5, my + 298, UI.getFont(24, true), selDef.color, 0.5)
    drawCenteredShadowedText(lg, selDef.description, mx + mw * 0.5, my + 340, fitFont(selDef.description, mw - 160, 18, 13, false), UI.COLORS.cream, 0.35)

    -- Seed input row
    local sy = my + 406
    drawShadowedText(lg, "SEED (optional):", mx + 170, sy + 13, UI.getFont(15, true), UI.COLORS.cream, 0.4)
    local seedRect = { x = mx + 320, y = sy, w = 260, h = 44 }
    local seedBorder = app.seedFocused and UI.COLORS.gold or { 0.35, 0.42, 0.48, 1 }
    UI.drawPanel(seedRect.x, seedRect.y, seedRect.w, seedRect.h, { 0.06, 0.08, 0.10, 1 }, seedBorder, 8, 2)
    local seedText = (app.seedInput ~= "" and app.seedInput or (app.seedFocused and "" or "RANDOM"))
    if app.seedFocused and math_floor(app.time * 2) % 2 == 0 then
        seedText = seedText .. "|"
    end
    drawCenteredShadowedText(lg, seedText, seedRect.x + seedRect.w * 0.5, seedRect.y + 22, UI.getFont(18, true), app.seedInput ~= "" and UI.COLORS.gold or UI.COLORS.muted, 0.3)
    app:addHitbox({ kind = "seed_input", id = "seed", rect = seedRect, priority = 98 })

    local randRect = { x = mx + 594, y = sy, w = 112, h = 44 }
    local clrRect = { x = mx + 716, y = sy, w = 84, h = 44 }
    UI.drawButton(randRect, "RANDOM", { color = UI.COLORS.purple, fontSize = 13, mouseX = app.mouseX, mouseY = app.mouseY })
    UI.drawButton(clrRect, "CLEAR", { color = { 0.30, 0.34, 0.38, 1 }, fontSize = 13, mouseX = app.mouseX, mouseY = app.mouseY })
    app:addHitbox({ kind = "seed_random", id = "rand", rect = randRect, priority = 98 })
    app:addHitbox({ kind = "seed_clear", id = "clear", rect = clrRect, priority = 98 })

    -- Big Start Run button
    local startRect = { x = mx + mw * 0.5 - 150, y = my + 474, w = 300, h = 62 }
    UI.drawButton(startRect, "START RUN", { color = UI.COLORS.blue, fontSize = 24, mouseX = app.mouseX, mouseY = app.mouseY })
    app:addHitbox({ kind = "start_run", id = "start", rect = startRect, priority = 99 })
end

local function drawRunInfoModal(lg, app, st)
    if not st then return end
    local mw, mh = 860, 560
    local mx, my = drawModalBackdrop(lg, app, mw, mh)
    UI.drawPanel(mx, my, mw, mh, { 0.11, 0.14, 0.17, 0.98 }, UI.COLORS.red, 16, 7)

    local tab1 = { x = mx + 26, y = my + 18, w = 178, h = 40 }
    local tab2 = { x = mx + 214, y = my + 18, w = 192, h = 40 }
    local tab3 = { x = mx + 416, y = my + 18, w = 178, h = 40 }
    UI.drawButton(tab1, "Poker Hands", {
        color = UI.COLORS.blue,
        active = (app.runInfoTab == "hands"),
        fontSize = 15,
        shadowOffset = 3,
        mouseX = app.mouseX,
        mouseY = app.mouseY,
    })
    UI.drawButton(tab2, "Blinds & Vouchers", {
        color = UI.COLORS.orange,
        active = (app.runInfoTab == "blinds"),
        fontSize = 14,
        shadowOffset = 3,
        mouseX = app.mouseX,
        mouseY = app.mouseY,
    })
    UI.drawButton(tab3, "Mythic Guide", {
        color = UI.COLORS.purple,
        borderColor = (app.runInfoTab == "guide") and UI.COLORS.gold or nil,
        active = (app.runInfoTab == "guide"),
        fontSize = 14,
        shadowOffset = 3,
        mouseX = app.mouseX,
        mouseY = app.mouseY,
    })
    app:addHitbox({ kind = "run_info_tab", id = "hands", rect = tab1, priority = 100 })
    app:addHitbox({ kind = "run_info_tab", id = "blinds", rect = tab2, priority = 100 })
    app:addHitbox({ kind = "run_info_tab", id = "guide", rect = tab3, priority = 100 })

    local closeRect = { x = mx + mw - 50, y = my + 18, w = 34, h = 34 }
    UI.drawButton(closeRect, "X", { color = UI.COLORS.red, fontSize = 15, shadowOffset = 3, mouseX = app.mouseX, mouseY = app.mouseY })
    app:addHitbox({ kind = "modal_close", id = "close", rect = closeRect, priority = 100 })

    if app.runInfoTab == "guide" then
        Tutorial.drawMythicGuide(lg, app, mx, my, mw, mh)
    elseif app.runInfoTab == "hands" then
        local ry = my + 74
        local rowH = 38
        for _, hType in ipairs(constants.HAND_ORDER) do
            local hl = st.handLevels and st.handLevels[hType]
            if hl and (not hl.secret or (hl.playedCount or 0) > 0 or (hl.level or 1) > 1) then
                local chips, mult = data.getHandChipsAndMult(hl)
                UI.drawPanel(mx + 26, ry, mw - 52, rowH - 4, { 0.16, 0.20, 0.24, 0.96 }, { 0.26, 0.31, 0.36, 0.8 }, 7, 2)
                UI.drawPill(mx + 34, ry + 5, 56, 24, "lv." .. tostring(hl.level or 1), UI.COLORS.panelLight, UI.COLORS.cream, 12)
                drawShadowedText(lg, hl.name, mx + 104, ry + 8, UI.getFont(16, true), UI.COLORS.white, 0.35)
                UI.drawPill(mx + 470, ry + 5, 84, 24, UI.formatNumber(chips), UI.COLORS.blue, UI.COLORS.white, 13)
                drawCenteredShadowedText(lg, "X", mx + 568, ry + 17, UI.getFont(14, true), UI.COLORS.red, 0.3)
                UI.drawPill(mx + 584, ry + 5, 76, 24, UI.formatNumber(mult), UI.COLORS.red, UI.COLORS.white, 13)
                drawShadowedText(lg, "#" .. tostring(hl.playedCount or 0), mx + 728, ry + 8, UI.getFont(14, true), UI.COLORS.orange, 0.3)
                ry = ry + rowH
            end
        end
    else
        -- Blinds breakdown
        local by = my + 82
        local bInfos = {
            { "Small Blind", UI.COLORS.blue,   stateMod.getBlindTarget(st, "small"), "Reward: $$$", (st.blindProgress and st.blindProgress.small) or "locked" },
            { "Big Blind",   UI.COLORS.orange, stateMod.getBlindTarget(st, "big"),   "Reward: $$$$", (st.blindProgress and st.blindProgress.big) or "locked" },
        }
        local boss = data.BOSS_BLINDS[st.currentBossId]
        bInfos[3] = {
            boss and boss.name or "Boss Blind",
            boss and boss.color or UI.COLORS.purple,
            stateMod.getBlindTarget(st, "boss"),
            boss and boss.description or "",
            (st.blindProgress and st.blindProgress.boss) or "locked",
        }
        for _, bi in ipairs(bInfos) do
            UI.drawPanel(mx + 34, by, mw - 68, 74, { bi[2][1] * 0.30, bi[2][2] * 0.30, bi[2][3] * 0.30, 0.95 }, bi[2], 10, 3)
            drawShadowedText(lg, bi[1], mx + 54, by + 12, UI.getFont(20, true), UI.COLORS.white, 0.45)
            drawShadowedText(lg, bi[4], mx + 54, by + 40, UI.getFont(13, false), UI.COLORS.cream, 0.3)
            drawShadowedText(lg, "Target: " .. UI.formatNumber(bi[3]), mx + mw - 270, by + 18, UI.getFont(17, true), UI.COLORS.red, 0.4)
            UI.drawPill(mx + mw - 260, by + 44, 120, 20, string.upper(bi[5]), bi[2], UI.COLORS.white, 10)
            by = by + 88
        end

        -- Owned Vouchers
        drawShadowedText(lg, "OWNED VOUCHERS", mx + 36, by + 18, UI.getFont(14, true), UI.COLORS.gold, 0.4)
        local vx = mx + 36
        local vy = by + 46
        local count = 0
        for _, vid in ipairs(data.VOUCHER_IDS) do
            if st.ownedVouchers and st.ownedVouchers[vid] then
                local vd = data.VOUCHERS[vid]
                if vd then
                    UI.drawPill(vx, vy, 178, 30, vd.name, vd.color or UI.COLORS.red, UI.COLORS.white, 12)
                    vx = vx + 188
                    count = count + 1
                    if count % 4 == 0 then
                        vx = mx + 36
                        vy = vy + 38
                    end
                end
            end
        end
        if count == 0 then
            drawShadowedText(lg, "No vouchers redeemed yet.", mx + 36, vy + 6, UI.getFont(14, false), UI.COLORS.muted, 0.25)
        end
    end
end

local function drawDeckViewModal(lg, app, st)
    if not st then return end
    local mw, mh = 1040, 600
    local mx, my = drawModalBackdrop(lg, app, mw, mh)
    UI.drawPanel(mx, my, mw, mh, { 0.11, 0.14, 0.17, 0.98 }, UI.COLORS.blue, 16, 7)

    local drawMap = {}
    for _, c in ipairs(st.drawPile or {}) do
        drawMap[c.id] = true
    end
    local total = #(st.fullDeck or {})
    local rem = #(st.drawPile or {})
    drawCenteredShadowedText(lg, "DECK VIEW  (" .. tostring(rem) .. " / " .. tostring(total) .. " Remaining)", mx + mw * 0.5, my + 32, UI.getFont(24, true), UI.COLORS.gold, 0.5)

    local closeRect = { x = mx + mw - 50, y = my + 16, w = 34, h = 34 }
    UI.drawButton(closeRect, "X", { color = UI.COLORS.red, fontSize = 15, shadowOffset = 3, mouseX = app.mouseX, mouseY = app.mouseY })
    app:addHitbox({ kind = "modal_close", id = "close", rect = closeRect, priority = 100 })

    local suitY = my + 114
    local rowStep = 114
    for _, suit in ipairs(constants.SUITS) do
        local cards = {}
        for _, c in ipairs(st.fullDeck or {}) do
            if c.enhancement ~= "stone" and c.suit == suit then
                cards[#cards + 1] = c
            end
        end
        table.sort(cards, function(a, b)
            if a.rank ~= b.rank then return a.rank > b.rank end
            return a.id < b.id
        end)

        local sCol = constants.SUIT_COLORS[suit] or UI.COLORS.white
        CardRenderer.drawSuit(suit, mx + 52, suitY, 18, sCol)
        drawCenteredShadowedText(lg, tostring(#cards), mx + 52, suitY + 34, UI.getFont(13, true), UI.COLORS.cream, 0.3)

        local maxShow = #cards
        if maxShow > 0 then
            local cw, ch = 58, 82
            local availW = mw - 120
            local gap = math_min(64, (maxShow > 1) and ((availW - cw) / (maxShow - 1)) or 0)
            for i, c in ipairs(cards) do
                local cx = mx + 118 + (i - 1) * gap
                local inDraw = drawMap[c.id] == true
                CardRenderer.drawPlayingCard(c, cx, suitY, cw, ch, {
                    dimmed = (rem > 0 and not inDraw),
                    highContrast = app.settings.highContrastSuits,
                    time = app.time,
                })
                local title, lines, accent, badges = buildCardTooltip(c, st)
                app:addHitbox({
                    kind = "deck_card",
                    id = c.id,
                    rect = { x = cx - cw * 0.5, y = suitY - ch * 0.5, w = cw, h = ch },
                    priority = 96 + i * 0.01,
                    tooltip = { title = title, lines = lines, accent = accent, badges = badges, x = cx, y = suitY - ch * 0.5 - 6 },
                })
            end
        end
        suitY = suitY + rowStep
    end

    -- Stone cards summary
    local stones = 0
    for _, c in ipairs(st.fullDeck or {}) do
        if c.enhancement == "stone" then stones = stones + 1 end
    end
    if stones > 0 then
        UI.drawPill(mx + mw * 0.5 - 90, my + mh - 42, 180, 26, "Stone Cards: " .. tostring(stones), { 0.42, 0.44, 0.48, 1 }, UI.COLORS.white, 12)
    end
end

local function drawOptionsModal(lg, app)
    local mw, mh = 560, 558
    local mx, my = drawModalBackdrop(lg, app, mw, mh)
    UI.drawPanel(mx, my, mw, mh, { 0.11, 0.14, 0.17, 0.96 }, UI.COLORS.orange, 16, 7)
    drawCenteredShadowedText(lg, "OPTIONS", mx + mw * 0.5, my + 34, UI.getFont(28, true), UI.COLORS.gold, 0.55)

    local closeRect = { x = mx + mw - 50, y = my + 16, w = 34, h = 34 }
    UI.drawButton(closeRect, "X", { color = UI.COLORS.red, fontSize = 15, shadowOffset = 3, mouseX = app.mouseX, mouseY = app.mouseY })
    app:addHitbox({ kind = "modal_close", id = "close", rect = closeRect, priority = 100 })

    -- Resolution row
    local resY = my + 78
    drawShadowedText(lg, "Resolution", mx + 38, resY + 10, UI.getFont(16, true), UI.COLORS.cream, 0.35)
    local resOpts = {
        { id = "720p",  label = "720p" },
        { id = "1080p", label = "1080p" },
        { id = "1440p", label = "1440p" },
        { id = "full",  label = "FULL" },
    }
    for i, ro in ipairs(resOpts) do
        local rr = { x = mx + 206 + (i - 1) * 80, y = resY, w = 72, h = 38 }
        UI.drawButton(rr, ro.label, {
            color = UI.COLORS.green,
            active = (app.settings.resolution == ro.id),
            fontSize = 13,
            shadowOffset = 3,
            mouseX = app.mouseX,
            mouseY = app.mouseY,
        })
        app:addHitbox({ kind = "opt_res", id = ro.id, rect = rr, priority = 99 })
    end

    -- Game Speed row
    local ry = resY + 52
    drawShadowedText(lg, "Game Speed", mx + 38, ry + 10, UI.getFont(16, true), UI.COLORS.cream, 0.35)
    for i, sp in ipairs({ 1, 2, 4 }) do
        local sr = { x = mx + 266 + (i - 1) * 86, y = ry, w = 76, h = 38 }
        UI.drawButton(sr, tostring(sp) .. "X", {
            color = UI.COLORS.blue,
            active = (app.settings.speed == sp),
            fontSize = 15,
            shadowOffset = 3,
            mouseX = app.mouseX,
            mouseY = app.mouseY,
        })
        app:addHitbox({ kind = "opt_speed", id = sp, rect = sr, priority = 99 })
    end

    -- Toggles
    local function drawToggle(label, on, kind, yPos, color)
        drawShadowedText(lg, label, mx + 38, yPos + 10, UI.getFont(16, true), UI.COLORS.cream, 0.35)
        local r = { x = mx + 338, y = yPos, w = 180, h = 38 }
        UI.drawButton(r, on and "ENABLED" or "OFF", {
            color = on and color or { 0.28, 0.32, 0.36, 1 },
            fontSize = 14,
            shadowOffset = 3,
            mouseX = app.mouseX,
            mouseY = app.mouseY,
        })
        app:addHitbox({ kind = kind, id = kind, rect = r, priority = 99 })
    end

    drawToggle("CRT Shader (F2)", app.settings.crtEnabled, "opt_crt", ry + 54, UI.COLORS.cyan)
    drawToggle("High-Contrast Suits", app.settings.highContrastSuits, "opt_hc", ry + 106, UI.COLORS.green)
    drawToggle("Sound Effects", app.settings.sfxEnabled, "opt_sfx", ry + 158, UI.COLORS.blue)
    drawToggle("Music", app.settings.musicEnabled, "opt_music", ry + 242, UI.COLORS.purple)

    -- Volume steppers
    local function drawVolRow(label, vol, kind, yPos)
        drawShadowedText(lg, label, mx + 58, yPos + 6, UI.getFont(13, false), UI.COLORS.muted, 0.25)
        local minusR = { x = mx + 314, y = yPos, w = 36, h = 28 }
        local plusR = { x = mx + 482, y = yPos, w = 36, h = 28 }
        UI.drawButton(minusR, "-", { color = UI.COLORS.panelLight, fontSize = 16, shadowOffset = 2, mouseX = app.mouseX, mouseY = app.mouseY })
        UI.drawButton(plusR, "+", { color = UI.COLORS.panelLight, fontSize = 16, shadowOffset = 2, mouseX = app.mouseX, mouseY = app.mouseY })
        UI.drawPill(mx + 358, yPos + 2, 116, 24, tostring(math_floor(vol * 100 + 0.5)) .. "%", { 0.08, 0.10, 0.13, 1 }, UI.COLORS.cream, 12)
        app:addHitbox({ kind = kind, id = -0.1, rect = minusR, priority = 99 })
        app:addHitbox({ kind = kind, id = 0.1, rect = plusR, priority = 99 })
    end

    drawVolRow("SFX Volume", app.settings.sfxVolume, "opt_sfx_vol", ry + 204)
    drawVolRow("Music Volume", app.settings.musicVolume, "opt_music_vol", ry + 288)

    -- Bottom action buttons
    local by = my + mh - 74
    if app.screen == "game" then
        local r1 = { x = mx + 38, y = by, w = 152, h = 50 }
        local r2 = { x = mx + 204, y = by, w = 152, h = 50 }
        local r3 = { x = mx + 370, y = by, w = 152, h = 50 }
        UI.drawButton(r1, "RESUME", { color = UI.COLORS.green, fontSize = 15, mouseX = app.mouseX, mouseY = app.mouseY })
        UI.drawButton(r2, "NEW RUN", { color = UI.COLORS.blue, fontSize = 15, mouseX = app.mouseX, mouseY = app.mouseY })
        UI.drawButton(r3, "MAIN MENU", { color = UI.COLORS.red, fontSize = 14, mouseX = app.mouseX, mouseY = app.mouseY })
        app:addHitbox({ kind = "modal_close", id = "resume", rect = r1, priority = 100 })
        app:addHitbox({ kind = "opt_new_run", id = "new_run", rect = r2, priority = 100 })
        app:addHitbox({ kind = "opt_main_menu", id = "main_menu", rect = r3, priority = 100 })
    else
        local rLearn = { x = mx + 38, y = by, w = 264, h = 50 }
        local r1 = { x = mx + 322, y = by, w = 200, h = 50 }
        UI.drawButton(rLearn, "REPLAY MYTHIC TUTORIAL", {
            color = UI.COLORS.purple,
            borderColor = UI.COLORS.gold,
            fontSize = 13,
            mouseX = app.mouseX,
            mouseY = app.mouseY,
        })
        UI.drawButton(r1, "DONE", { color = UI.COLORS.green, fontSize = 18, mouseX = app.mouseX, mouseY = app.mouseY })
        app:addHitbox({ kind = "opt_learn", id = "learn", rect = rLearn, priority = 100 })
        app:addHitbox({ kind = "modal_close", id = "done", rect = r1, priority = 100 })
    end
end

-- ===================== ENTRY POINT =====================
function Renderer.selectPalette(app)
    selectPalette(app)
end

function Renderer.draw(app, skipBackground)
    if not (love and love.graphics) then
        return
    end
    local lg = love.graphics

    selectPalette(app)
    app:clearHitboxes()

    -- Swirl background fills entire virtual viewport (unless already drawn full-window by main.lua)
    if not skipBackground then
        Shaders.drawBackground(VW, VH)
    end

    local sx, sy = app.juice:getShakeOffset()
    lg.push()
    lg.translate(sx, sy)

    if app.screen == "menu" then
        drawMainMenu(lg, app)
    elseif app.state then
        local st = app.state
        drawSidebar(lg, app, st)
        drawTrays(lg, app, st)

        if st.phase == "blind_select" then
            drawBlindSelect(lg, app, st)
        elseif st.phase == "playing" or st.phase == "scoring" then
            drawPlayingAndScoring(lg, app, st)
        elseif st.phase == "cashout" then
            drawCashout(lg, app, st)
        elseif st.phase == "shop" then
            drawShop(lg, app, st)
        elseif st.phase == "victory" or st.phase == "game_over" then
            drawEndScreen(lg, app, st)
        end
    end

    -- Floating score popups & confetti sparks
    app.juice:draw()
    lg.pop()

    -- Interactive Mythic Trials Tutorial overlay (above gameplay, below modals)
    if app.tutorial and app.tutorial.active and not app.modal then
        Tutorial.drawOverlay(lg, app)
    end

    -- Modals render cleanly above scene without shake
    if app.modal == "deck_select" then
        drawDeckSelectModal(lg, app)
    elseif app.modal == "run_info" then
        drawRunInfoModal(lg, app, app.state)
    elseif app.modal == "deck_view" then
        drawDeckViewModal(lg, app, app.state)
    elseif app.modal == "options" then
        drawOptionsModal(lg, app)
    end

    -- Hover tooltip (computed from fresh hitboxes, drawn topmost)
    if not app.drag.active then
        local top = app:findTopHitbox(app.mouseX, app.mouseY)
        if top and top.tooltip then
            local tt = top.tooltip
            UI.drawTooltip(tt.x or app.mouseX, tt.y or app.mouseY, tt.title, tt.lines, tt.accent, tt.badges, VW, VH)
        end
    end

    -- Toast notification banner
    if app.toast then
        local alpha = math_min(1, app.toast.timer / 0.4)
        local tf = UI.getFont(15, true)
        local tw = math_max(200, (tf and tf:getWidth(app.toast.text) or 160) + 40)
        local tx = VW * 0.5 - tw * 0.5
        local ty = 12
        lg.setColor(1, 1, 1, alpha)
        UI.drawPill(tx, ty, tw, 32, app.toast.text, { 0.08, 0.11, 0.14, 0.94 * alpha }, { app.toast.color[1], app.toast.color[2], app.toast.color[3], alpha }, 14, {
            borderColor = { app.toast.color[1], app.toast.color[2], app.toast.color[3], alpha },
        })
    end
end

return Renderer
