local UI = {}

local math_floor = math.floor
local math_abs = math.abs
local math_min = math.min
local math_max = math.max
local math_log10 = function(x) return math.log(x) / math.log(10) end

UI.COLORS = {
    blue       = { 0.000, 0.576, 1.000, 1 }, -- #0093FF (Chips)
    blueDark   = { 0.000, 0.365, 0.690, 1 },
    red        = { 0.996, 0.373, 0.333, 1 }, -- #FE5F55 (Mult)
    redDark    = { 0.686, 0.212, 0.192, 1 },
    gold       = { 0.961, 0.718, 0.000, 1 }, -- #F5B700 (Money)
    goldDark   = { 0.651, 0.467, 0.000, 1 },
    green      = { 0.294, 0.761, 0.573, 1 }, -- #4BC292 (Uncommon / Play)
    greenDark  = { 0.173, 0.490, 0.361, 1 },
    orange     = { 1.000, 0.561, 0.000, 1 }, -- #FF8F00 (Play / Boss)
    orangeDark = { 0.686, 0.353, 0.000, 1 },
    purple     = { 0.533, 0.404, 0.647, 1 }, -- #8867A5 (Tarot)
    purpleDark = { 0.345, 0.243, 0.439, 1 },
    cyan       = { 0.247, 0.769, 0.953, 1 }, -- Spectral / Foil
    pink       = { 0.953, 0.392, 0.655, 1 },
    dark       = { 0.102, 0.133, 0.149, 1 }, -- #1A2226
    panel      = { 0.153, 0.188, 0.208, 1 }, -- #273035
    panelLight = { 0.212, 0.259, 0.290, 1 }, -- #36424A
    panelEdge  = { 0.310, 0.369, 0.408, 1 },
    white      = { 1.000, 1.000, 1.000, 1 },
    cream      = { 0.973, 0.965, 0.941, 1 },
    muted      = { 0.616, 0.667, 0.698, 1 },
    common     = { 0.000, 0.576, 1.000, 1 },
    uncommon   = { 0.294, 0.761, 0.573, 1 },
    rare       = { 0.996, 0.373, 0.333, 1 },
    legendary  = { 0.698, 0.424, 0.733, 1 },
}

local fontCache = {}
local fontScale = 1.0

function UI.setFontScale(scale)
    local q = math_floor(math_max(1.0, math_min(4.0, scale or 1.0)) * 4 + 0.5) / 4
    if q ~= fontScale then
        fontScale = q
        fontCache = {}
    end
end

function UI.getFontScale()
    return fontScale
end

local function clamp(v, lo, hi)
    if v < lo then return lo end
    if v > hi then return hi end
    return v
end

local function lighten(col, amount)
    return {
        clamp((col[1] or 1) + amount, 0, 1),
        clamp((col[2] or 1) + amount, 0, 1),
        clamp((col[3] or 1) + amount, 0, 1),
        col[4] or 1,
    }
end

local function darken(col, amount)
    return {
        clamp((col[1] or 0) * (1 - amount), 0, 1),
        clamp((col[2] or 0) * (1 - amount), 0, 1),
        clamp((col[3] or 0) * (1 - amount), 0, 1),
        col[4] or 1,
    }
end

function UI.getFont(size, bold)
    local sz = math_max(8, math_floor((size or 16) + 0.5))
    local key = sz .. (bold and "_b" or "_r")
    local cached = fontCache[key]
    if cached then
        return cached
    end
    if love and love.graphics and love.graphics.newFont then
        local ok, f = pcall(love.graphics.newFont, sz, "normal", fontScale)
        if not (ok and f) then
            ok, f = pcall(love.graphics.newFont, sz)
        end
        if ok and f then
            f:setFilter("linear", "linear")
            fontCache[key] = f
            return f
        end
    end
    return love and love.graphics and love.graphics.getFont and love.graphics.getFont() or nil
end

function UI.pointInRect(px, py, rect)
    if not rect or not px or not py then
        return false
    end
    local rx = rect.x or 0
    local ry = rect.y or 0
    local rw = rect.w or rect.width or 0
    local rh = rect.h or rect.height or 0
    return px >= rx and px <= rx + rw and py >= ry and py <= ry + rh
end

function UI.formatNumber(n)
    if n == nil then
        return "0"
    end
    if type(n) ~= "number" then
        return tostring(n)
    end
    if n ~= n then
        return "NaN"
    end
    if n == math.huge then
        return "Inf"
    elseif n == -math.huge then
        return "-Inf"
    end

    local neg = n < 0
    local absn = math_abs(n)
    local prefix = neg and "-" or ""

    if absn >= 1e8 then
        local exp = math_floor(math_log10(absn))
        local mant = absn / (10 ^ exp)
        if mant >= 9.995 then
            mant = mant / 10
            exp = exp + 1
        end
        return prefix .. string.format("%.2fe%d", mant, exp)
    end

    if absn ~= math_floor(absn) and absn < 1000 then
        local s = string.format("%.2f", absn)
        s = s:gsub("0+$", ""):gsub("%.$", "")
        return prefix .. s
    end

    local intStr = string.format("%.0f", math_floor(absn + 0.5))
    local out = intStr:reverse():gsub("(%d%d%d)", "%1,"):reverse()
    if out:sub(1, 1) == "," then
        out = out:sub(2)
    end
    return prefix .. out
end

function UI.drawPanel(x, y, w, h, bgColor, borderColor, radius, shadowOffset)
    if not (love and love.graphics) then
        return
    end
    local lg = love.graphics
    local pr, pg, pb, pa = lg.getColor()
    local prevLw = lg.getLineWidth()

    local bg = bgColor or UI.COLORS.panel
    local bd = borderColor
    local r = math_min(radius or 10, math_min(w, h) * 0.5)
    local sh = shadowOffset
    if sh == nil then
        sh = 5
    end

    -- Soft ambient drop shadow beneath bevel lip
    if sh > 0 then
        lg.setColor(0, 0, 0, 0.34)
        lg.rectangle("fill", x, y + sh + 3, w, h, r, r)

        -- Chunky 3D bottom lip bevel
        local lip = darken(bg, 0.44)
        lg.setColor(lip[1], lip[2], lip[3], bg[4] or 1)
        lg.rectangle("fill", x, y + sh, w, h, r, r)
    end

    -- Main rounded body
    lg.setColor(bg[1], bg[2], bg[3], bg[4] or 1)
    lg.rectangle("fill", x, y, w, h, r, r)

    -- Subtle inner top highlight sheen
    local hi = lighten(bg, 0.14)
    lg.setColor(hi[1], hi[2], hi[3], (bg[4] or 1) * 0.45)
    lg.rectangle("fill", x + 2, y + 2, math_max(0, w - 4), math_min(8, h * 0.25), math_max(1, r - 2), math_max(1, r - 2))

    -- Crisp outer border
    if bd then
        lg.setLineWidth(2)
        lg.setColor(bd[1], bd[2], bd[3], bd[4] or 1)
        lg.rectangle("line", x + 0.5, y + 0.5, w - 1, h - 1, r, r)
    end

    lg.setLineWidth(prevLw)
    lg.setColor(pr, pg, pb, pa)
end

local function drawBoldText(lg, text, x, y, bold, shadowCol)
    if shadowCol then
        lg.setColor(shadowCol[1], shadowCol[2], shadowCol[3], shadowCol[4] or 0.55)
        lg.print(text, x, y + 2)
    end
    local r, g, b, a = lg.getColor()
    -- Caller sets text color before calling helper when shadowCol is nil
    if shadowCol then
        return
    end
    lg.print(text, x, y)
    if bold then
        lg.print(text, x + 0.65, y)
    end
    lg.setColor(r, g, b, a)
end

function UI.drawButton(rect, label, opts)
    if not (love and love.graphics and rect) then
        return false
    end
    opts = opts or {}
    local lg = love.graphics
    local pr, pg, pb, pa = lg.getColor()
    local prevFont = lg.getFont()
    local prevLw = lg.getLineWidth()

    local x = rect.x or 0
    local y = rect.y or 0
    local w = rect.w or rect.width or 100
    local h = rect.h or rect.height or 40

    local mx, my = opts.mouseX, opts.mouseY
    if (not mx or not my) and love.mouse and love.mouse.getPosition then
        mx, my = love.mouse.getPosition()
    end

    local disabled = not not opts.disabled
    local hovered = (not disabled) and UI.pointInRect(mx, my, rect)
    local pressed = (not disabled) and (opts.pressed or (hovered and love.mouse and love.mouse.isDown and love.mouse.isDown(1)))

    local baseColor = opts.color or UI.COLORS.blue
    if disabled then
        baseColor = { 0.27, 0.30, 0.33, 0.88 }
    elseif hovered then
        baseColor = lighten(baseColor, pressed and -0.02 or 0.09)
    end
    if opts.active and not disabled then
        baseColor = lighten(baseColor, 0.12)
    end

    local textColor = opts.textColor or (disabled and { 0.62, 0.66, 0.70, 0.9 } or UI.COLORS.white)
    local radius = math_min(opts.radius or 9, math_min(w, h) * 0.5)
    local fullLip = opts.shadowOffset
    if fullLip == nil then
        fullLip = 5
    end
    local sink = pressed and math_min(fullLip, 3.5) or 0
    local faceY = y + sink
    local curLip = math_max(1.5, fullLip - sink)

    -- Ground shadow
    lg.setColor(0, 0, 0, disabled and 0.20 or 0.38)
    lg.rectangle("fill", x, y + fullLip + 3, w, h, radius, radius)

    -- 3D bevel lip
    local lipCol = darken(baseColor, 0.45)
    lg.setColor(lipCol[1], lipCol[2], lipCol[3], baseColor[4] or 1)
    lg.rectangle("fill", x, faceY + curLip, w, h, radius, radius)

    -- Button face
    lg.setColor(baseColor[1], baseColor[2], baseColor[3], baseColor[4] or 1)
    lg.rectangle("fill", x, faceY, w, h, radius, radius)

    -- Glossy top highlight strip
    local hi = lighten(baseColor, 0.22)
    lg.setColor(hi[1], hi[2], hi[3], disabled and 0.10 or 0.35)
    lg.rectangle("fill", x + 3, faceY + 2, math_max(0, w - 6), math_max(3, h * 0.24), math_max(1, radius - 2), math_max(1, radius - 2))

    -- Border
    local borderCol = opts.borderColor
    if hovered and not borderCol then
        borderCol = { 1, 1, 1, 0.80 }
    elseif opts.active and not borderCol then
        borderCol = UI.COLORS.gold
    elseif not borderCol then
        borderCol = darken(baseColor, 0.58)
    end
    lg.setLineWidth(hovered and 2.5 or 2)
    lg.setColor(borderCol[1], borderCol[2], borderCol[3], borderCol[4] or 1)
    lg.rectangle("line", x + 0.5, faceY + 0.5, w - 1, h - 1, radius, radius)

    -- Label & optional subtitle
    local fsize = opts.fontSize or math_max(12, math_floor(math_min(h * 0.40, 22)))
    local font = UI.getFont(fsize, true)
    if font then lg.setFont(font) end

    local str = label and tostring(label) or ""
    local sub = opts.subtitle and tostring(opts.subtitle) or nil
    if sub and sub ~= "" then
        local subSize = math_max(10, math_floor(fsize * 0.72))
        local subFont = UI.getFont(subSize, true)
        local lh = font and font:getHeight() or fsize
        local sh = subFont and subFont:getHeight() or subSize
        local totalH = lh + sh - 2
        local ty = faceY + (h - totalH) * 0.5 - 1

        local tw = font and font:getWidth(str) or 0
        local tx = x + (w - tw) * 0.5
        lg.setColor(0, 0, 0, disabled and 0.25 or 0.48)
        lg.print(str, tx, ty + 2)
        lg.setColor(textColor[1], textColor[2], textColor[3], textColor[4] or 1)
        lg.print(str, tx, ty)
        lg.print(str, tx + 0.6, ty)

        if subFont then lg.setFont(subFont) end
        local sw = subFont and subFont:getWidth(sub) or 0
        local sx = x + (w - sw) * 0.5
        local sy = ty + lh - 2
        local subCol = opts.subColor or UI.COLORS.gold
        lg.setColor(0, 0, 0, 0.50)
        lg.print(sub, sx, sy + 1.5)
        lg.setColor(subCol[1], subCol[2], subCol[3], subCol[4] or 1)
        lg.print(sub, sx, sy)
        lg.print(sub, sx + 0.4, sy)
    elseif str ~= "" then
        local tw = font and font:getWidth(str) or 0
        local th = font and font:getHeight() or fsize
        local tx = x + (w - tw) * 0.5
        if opts.align == "left" then
            tx = x + 12
        elseif opts.align == "right" then
            tx = x + w - tw - 12
        end
        local ty = faceY + (h - th) * 0.5 - 1
        lg.setColor(0, 0, 0, disabled and 0.22 or 0.50)
        lg.print(str, tx, ty + 2)
        lg.setColor(textColor[1], textColor[2], textColor[3], textColor[4] or 1)
        lg.print(str, tx, ty)
        lg.print(str, tx + 0.6, ty)
    end

    -- Optional corner badge
    if opts.badge then
        local bText = tostring(opts.badge)
        local bf = UI.getFont(11, true)
        if bf then
            lg.setFont(bf)
            local bw = math_max(22, bf:getWidth(bText) + 12)
            local bh = 18
            local bx = x + w - bw + 6
            local by = faceY - 7
            UI.drawPill(bx, by, bw, bh, bText, UI.COLORS.gold, UI.COLORS.dark, 11)
        end
    end

    if prevFont then lg.setFont(prevFont) end
    lg.setLineWidth(prevLw)
    lg.setColor(pr, pg, pb, pa)
    return hovered
end

function UI.drawPill(x, y, w, h, text, bgColor, textColor, fontSize, opts)
    if not (love and love.graphics) then
        return
    end
    opts = opts or {}
    local lg = love.graphics
    local pr, pg, pb, pa = lg.getColor()
    local prevFont = lg.getFont()
    local prevLw = lg.getLineWidth()

    local bg = bgColor or UI.COLORS.blue
    local tc = textColor or UI.COLORS.white
    local r = math_min(opts.radius or (h * 0.42), math_min(w, h) * 0.5)
    local lip = opts.shadowOffset ~= nil and opts.shadowOffset or 2.5

    if lip > 0 then
        local lc = darken(bg, 0.42)
        lg.setColor(lc[1], lc[2], lc[3], bg[4] or 1)
        lg.rectangle("fill", x, y + lip, w, h, r, r)
    end

    lg.setColor(bg[1], bg[2], bg[3], bg[4] or 1)
    lg.rectangle("fill", x, y, w, h, r, r)

    local hi = lighten(bg, 0.18)
    lg.setColor(hi[1], hi[2], hi[3], (bg[4] or 1) * 0.30)
    lg.rectangle("fill", x + 2, y + 1.5, math_max(0, w - 4), math_max(2, h * 0.30), math_max(1, r - 2), math_max(1, r - 2))

    if opts.borderColor then
        lg.setLineWidth(1.5)
        lg.setColor(opts.borderColor[1], opts.borderColor[2], opts.borderColor[3], opts.borderColor[4] or 1)
        lg.rectangle("line", x + 0.5, y + 0.5, w - 1, h - 1, r, r)
    end

    if text ~= nil and text ~= "" then
        local fs = fontSize or math_max(10, math_floor(h * 0.58))
        local font = UI.getFont(fs, true)
        if font then lg.setFont(font) end
        local s = tostring(text)
        local tw = font and font:getWidth(s) or 0
        local th = font and font:getHeight() or fs
        local tx = x + (w - tw) * 0.5
        local ty = y + (h - th) * 0.5 - 0.5
        lg.setColor(0, 0, 0, 0.35)
        lg.print(s, tx, ty + 1.2)
        lg.setColor(tc[1], tc[2], tc[3], tc[4] or 1)
        lg.print(s, tx, ty)
        lg.print(s, tx + 0.45, ty)
    end

    if prevFont then lg.setFont(prevFont) end
    lg.setLineWidth(prevLw)
    lg.setColor(pr, pg, pb, pa)
end

local function normalizeLine(line)
    if type(line) == "string" then
        return line, UI.COLORS.cream
    elseif type(line) == "table" then
        if line.segments then
            local full = ""
            for i = 1, #line.segments do
                full = full .. tostring(line.segments[i].text or line.segments[i][1] or "")
            end
            return full, nil, line.segments
        end
        return tostring(line.text or line[1] or ""), line.color or line[2] or UI.COLORS.cream
    end
    return tostring(line or ""), UI.COLORS.cream
end

function UI.drawTooltip(x, y, title, lines, accentColor, badges, screenW, screenH)
    if not (love and love.graphics) then
        return
    end
    local lg = love.graphics
    local pr, pg, pb, pa = lg.getColor()
    local prevFont = lg.getFont()
    local prevLw = lg.getLineWidth()

    screenW = screenW or 1280
    screenH = screenH or 720
    accentColor = accentColor or UI.COLORS.blue
    lines = lines or {}

    local titleFont = UI.getFont(16, true)
    local bodyFont = UI.getFont(13, false)
    local badgeFont = UI.getFont(11, true)

    local padX = 12
    local padY = 9
    local headerH = title and title ~= "" and 30 or 8
    local maxW = 248
    local minW = 148
    local bodyW = minW - padX * 2

    if title and titleFont then
        bodyW = math_max(bodyW, math_min(maxW - padX * 2, titleFont:getWidth(tostring(title)) + 8))
    end

    -- Wrap plain lines and measure total body height
    local renderedLines = {}
    local lineH = (bodyFont and bodyFont:getHeight() or 15) + 3
    for i = 1, #lines do
        local text, col, segs = normalizeLine(lines[i])
        if segs and bodyFont then
            local segW = bodyFont:getWidth(text)
            bodyW = math_max(bodyW, math_min(maxW - padX * 2, segW))
            renderedLines[#renderedLines + 1] = { segments = segs, w = segW }
        elseif bodyFont and text ~= "" then
            local _, wrapped = bodyFont:getWrap(text, maxW - padX * 2)
            for j = 1, #wrapped do
                bodyW = math_max(bodyW, bodyFont:getWidth(wrapped[j]))
                renderedLines[#renderedLines + 1] = { text = wrapped[j], color = col }
            end
        else
            renderedLines[#renderedLines + 1] = { text = "", color = col }
        end
    end

    local badgesList = badges or {}
    local badgeRowH = 0
    local badgeGap = 5
    local badgeItems = {}
    if #badgesList > 0 and badgeFont then
        local totalBW = 0
        for i = 1, #badgesList do
            local b = badgesList[i]
            local label = type(b) == "table" and tostring(b.label or b.text or b[1] or "") or tostring(b)
            local col = type(b) == "table" and (b.color or b[2] or accentColor) or accentColor
            local tc = type(b) == "table" and (b.textColor or UI.COLORS.white) or UI.COLORS.white
            local bw = badgeFont:getWidth(label) + 14
            badgeItems[#badgeItems + 1] = { label = label, color = col, textColor = tc, w = bw }
            totalBW = totalBW + bw + (i > 1 and badgeGap or 0)
        end
        bodyW = math_max(bodyW, math_min(maxW - padX * 2, totalBW))
        badgeRowH = 24
    end

    local w = clamp(bodyW + padX * 2, minW, maxW)
    local h = headerH + padY + (#renderedLines * lineH) + (badgeRowH > 0 and (badgeRowH + 8) or 0) + 10

    -- Smart auto-clamp inside virtual viewport
    local tx = x - w * 0.5
    local ty = y - h - 14
    if ty < 12 then
        ty = y + 18
    end
    tx = clamp(tx, 10, screenW - w - 10)
    ty = clamp(ty, 10, screenH - h - 10)

    -- Shadow + dark outer slate card
    lg.setColor(0, 0, 0, 0.55)
    lg.rectangle("fill", tx + 3, ty + 6, w, h, 10, 10)

    UI.drawPanel(tx, ty, w, h, { 0.09, 0.11, 0.14, 0.96 }, { 0.92, 0.94, 0.96, 0.92 }, 10, 4)

    -- Colored header banner
    if title and title ~= "" then
        lg.setColor(accentColor[1], accentColor[2], accentColor[3], 0.95)
        lg.rectangle("fill", tx + 3, ty + 3, w - 6, headerH - 3, 7, 7)
        lg.rectangle("fill", tx + 3, ty + headerH - 7, w - 6, 7)
        if titleFont then lg.setFont(titleFont) end
        local tStr = tostring(title)
        local ttw = titleFont and titleFont:getWidth(tStr) or 0
        local tth = titleFont and titleFont:getHeight() or 16
        local titleX = tx + (w - ttw) * 0.5
        local titleY = ty + 3 + (headerH - 3 - tth) * 0.5 - 1
        lg.setColor(0, 0, 0, 0.45)
        lg.print(tStr, titleX, titleY + 1.5)
        lg.setColor(1, 1, 1, 1)
        lg.print(tStr, titleX, titleY)
        lg.print(tStr, titleX + 0.5, titleY)
    end

    -- Inner light parchment/slate description box
    local innerY = ty + headerH + 4
    local innerH = math_max(20, #renderedLines * lineH + 10)
    lg.setColor(0.95, 0.94, 0.90, 0.96)
    lg.rectangle("fill", tx + 6, innerY, w - 12, innerH, 6, 6)

    if bodyFont then lg.setFont(bodyFont) end
    local curY = innerY + 5
    for i = 1, #renderedLines do
        local rl = renderedLines[i]
        if rl.segments then
            local sx = tx + (w - rl.w) * 0.5
            for s = 1, #rl.segments do
                local seg = rl.segments[s]
                local stxt = tostring(seg.text or seg[1] or "")
                local scol = seg.color or seg[2] or { 0.14, 0.17, 0.20, 1 }
                lg.setColor(scol[1], scol[2], scol[3], scol[4] or 1)
                lg.print(stxt, sx, curY)
                sx = sx + (bodyFont and bodyFont:getWidth(stxt) or 0)
            end
        else
            local lw = bodyFont and bodyFont:getWidth(rl.text) or 0
            local lx = tx + (w - lw) * 0.5
            local c = rl.color or { 0.15, 0.17, 0.20, 1 }
            -- Ensure light-on-dark colors still read sharply on warm ivory box
            if c == UI.COLORS.cream or (c[1] > 0.85 and c[2] > 0.85 and c[3] > 0.85) then
                c = { 0.14, 0.17, 0.21, 1 }
            end
            lg.setColor(c[1], c[2], c[3], c[4] or 1)
            lg.print(rl.text, lx, curY)
        end
        curY = curY + lineH
    end

    -- Badges row
    if #badgeItems > 0 then
        local totalW = 0
        for i = 1, #badgeItems do
            totalW = totalW + badgeItems[i].w + (i > 1 and badgeGap or 0)
        end
        local bx = tx + (w - totalW) * 0.5
        local by = innerY + innerH + 6
        for i = 1, #badgeItems do
            local b = badgeItems[i]
            UI.drawPill(bx, by, b.w, 18, b.label, b.color, b.textColor, 10, { shadowOffset = 2 })
            bx = bx + b.w + badgeGap
        end
    end

    if prevFont then lg.setFont(prevFont) end
    lg.setLineWidth(prevLw)
    lg.setColor(pr, pg, pb, pa)
end

-- Helper exposed for convenience
UI.drawBoldText = drawBoldText

return UI
