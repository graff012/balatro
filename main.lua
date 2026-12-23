-- LÖVE2D entry point for Balatro (Lua / LÖVE2D 11.5 Edition)
local Controller = require("src.game.controller")
local Renderer = require("src.game.renderer")
local Shaders = require("src.gfx.shaders")
local Synth = require("src.audio.synth")
local UI = require("src.gfx.ui_widgets")

local VW = Controller.VIRTUAL_W
local VH = Controller.VIRTUAL_H

local app = nil
local canvas = nil
local canvasW = 0
local canvasH = 0
local viewport = { winW = VW, winH = VH, x = 0, y = 0, w = VW, h = VH, scale = 1 }

local function updateViewport(winW, winH)
    winW = math.max(1, math.floor((winW or VW) + 0.5))
    winH = math.max(1, math.floor((winH or VH) + 0.5))
    local sx = winW / VW
    local sy = winH / VH
    local scale = math.min(sx, sy)
    if scale <= 0 then scale = 1 end
    local drawW = VW * scale
    local drawH = VH * scale
    viewport.winW = winW
    viewport.winH = winH
    viewport.scale = scale
    viewport.w = drawW
    viewport.h = drawH
    viewport.x = (winW - drawW) * 0.5
    viewport.y = (winH - drawH) * 0.5
    if UI and UI.setFontScale then
        local dpi = (love and love.graphics and love.graphics.getDPIScale and love.graphics.getDPIScale()) or 1
        UI.setFontScale(scale * dpi)
    end
end

local function syncViewport()
    if love and love.graphics and love.graphics.getDimensions then
        local winW, winH = love.graphics.getDimensions()
        if winW and winH and winW > 0 and winH > 0 then
            if winW ~= viewport.winW or winH ~= viewport.winH then
                updateViewport(winW, winH)
            end
        end
    end
end

local function toVirtual(wx, wy)
    syncViewport()
    local vx = (wx - viewport.x) / viewport.scale
    local vy = (wy - viewport.y) / viewport.scale
    if vx < 0 then vx = 0 elseif vx > VW then vx = VW end
    if vy < 0 then vy = 0 elseif vy > VH then vy = VH end
    return vx, vy
end

local function ensureCanvas(w, h)
    if not (love and love.graphics and love.graphics.newCanvas) then
        return nil
    end
    w = math.max(1, math.floor(w + 0.5))
    h = math.max(1, math.floor(h + 0.5))
    if canvas and canvasW == w and canvasH == h then
        return canvas
    end
    if canvas and canvas.release then
        pcall(canvas.release, canvas)
    end
    local ok, cv = pcall(love.graphics.newCanvas, w, h, { msaa = 4 })
    if not (ok and cv) then
        ok, cv = pcall(love.graphics.newCanvas, w, h)
    end
    if ok and cv then
        pcall(function()
            cv:setFilter("linear", "linear")
        end)
        canvas = cv
        canvasW = w
        canvasH = h
        return canvas
    end
    canvas = nil
    canvasW = 0
    canvasH = 0
    return nil
end

local function renderFullScene(lg)
    if Renderer.selectPalette then
        Renderer.selectPalette(app)
    end
    -- Fill entire window edge-to-edge with the animated Balatro swirl (no black letterbox bars!)
    Shaders.drawBackground(viewport.winW, viewport.winH)

    -- Center & scale the crisp 1280x720 virtual playfield cleanly inside the window
    lg.push()
    lg.translate(viewport.x, viewport.y)
    lg.scale(viewport.scale, viewport.scale)
    Renderer.draw(app, true)
    lg.pop()
end

function love.load()
    if love and love.graphics and love.graphics.setDefaultFilter then
        pcall(love.graphics.setDefaultFilter, "linear", "linear")
    end
    if love and love.graphics and love.graphics.setBackgroundColor then
        pcall(love.graphics.setBackgroundColor, 0.04, 0.05, 0.06, 1)
    end
    if love and love.keyboard and love.keyboard.setKeyRepeat then
        pcall(love.keyboard.setKeyRepeat, true)
    end

    Shaders.init()
    Synth.init()
    app = Controller.new()
    if app.settings.resolution and app.settings.resolution ~= "1080p" then
        app:applyDisplaySettings()
    end

    syncViewport()
    ensureCanvas(viewport.winW, viewport.winH)
end

function love.resize(w, h)
    updateViewport(w, h)
end

function love.update(dt)
    if not app then return end
    syncViewport()
    Shaders.update(dt)
    Synth.update(dt)
    app:update(dt)
end

function love.draw()
    if not (app and love and love.graphics) then
        return
    end
    local lg = love.graphics
    syncViewport()

    if not app.settings.crtEnabled then
        -- Direct native MSAA framebuffer draw: razor-sharp 1080p/1440p/4K with zero offscreen blur
        lg.clear(0.02, 0.03, 0.04, 1)
        renderFullScene(lg)
        return
    end

    local winW = viewport.winW
    local winH = viewport.winH
    local cv = ensureCanvas(winW, winH)

    local drewToCanvas = false
    if cv and lg.setCanvas then
        local ok = pcall(function()
            local okStencil = pcall(lg.setCanvas, { cv, stencil = true })
            if not okStencil then
                lg.setCanvas(cv)
            end
            lg.clear(0.04, 0.05, 0.07, 1)
            renderFullScene(lg)
            lg.setCanvas()
        end)
        drewToCanvas = ok
        if not ok then
            pcall(lg.setCanvas)
        end
    end

    if drewToCanvas then
        lg.clear(0.02, 0.03, 0.04, 1)
        if app.settings.crtEnabled then
            Shaders.applyCRT(cv, winW, winH, 0.75)
        else
            lg.setColor(1, 1, 1, 1)
            lg.draw(cv, 0, 0)
        end
    else
        -- Direct fallback if canvases are unavailable
        lg.clear(0.02, 0.03, 0.04, 1)
        renderFullScene(lg)
    end
end

function love.mousemoved(x, y)
    if not app then return end
    local vx, vy = toVirtual(x, y)
    app:mousemoved(vx, vy)
end

function love.mousepressed(x, y, button)
    if not app then return end
    local vx, vy = toVirtual(x, y)
    app:mousepressed(vx, vy, button)
end

function love.mousereleased(x, y, button)
    if not app then return end
    local vx, vy = toVirtual(x, y)
    app:mousereleased(vx, vy, button)
end

function love.keypressed(key)
    if key == "f11" and love and love.window and love.window.getFullscreen and love.window.setFullscreen then
        pcall(function()
            love.window.setFullscreen(not love.window.getFullscreen())
        end)
        syncViewport()
        return
    end
    if not app then return end
    app:keypressed(key)
end

function love.textinput(text)
    if not app then return end
    app:textinput(text)
end

function love.quit()
    if app then
        app:quit()
    end
end
