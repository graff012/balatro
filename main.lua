-- LÖVE2D entry point for Balatro (Lua / LÖVE2D 11.5 Edition)
local Controller = require("src.game.controller")
local Renderer = require("src.game.renderer")
local Shaders = require("src.gfx.shaders")
local Synth = require("src.audio.synth")

local VW = Controller.VIRTUAL_W
local VH = Controller.VIRTUAL_H

local app = nil
local canvas = nil
local viewport = { x = 0, y = 0, w = VW, h = VH, scale = 1 }

local function updateViewport(winW, winH)
    winW = winW or VW
    winH = winH or VH
    local sx = winW / VW
    local sy = winH / VH
    local scale = math.min(sx, sy)
    if scale <= 0 then scale = 1 end
    local drawW = VW * scale
    local drawH = VH * scale
    viewport.scale = scale
    viewport.w = drawW
    viewport.h = drawH
    viewport.x = (winW - drawW) * 0.5
    viewport.y = (winH - drawH) * 0.5
end

local function toVirtual(wx, wy)
    local vx = (wx - viewport.x) / viewport.scale
    local vy = (wy - viewport.y) / viewport.scale
    if vx < 0 then vx = 0 elseif vx > VW then vx = VW end
    if vy < 0 then vy = 0 elseif vy > VH then vy = VH end
    return vx, vy
end

local function createCanvasSafe()
    if not (love and love.graphics and love.graphics.newCanvas) then
        return nil
    end
    local ok, cv = pcall(love.graphics.newCanvas, VW, VH)
    if ok and cv then
        pcall(function()
            cv:setFilter("linear", "linear")
        end)
        return cv
    end
    return nil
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
    canvas = createCanvasSafe()
    app = Controller.new()

    local winW, winH = VW, VH
    if love and love.graphics and love.graphics.getDimensions then
        winW, winH = love.graphics.getDimensions()
    end
    updateViewport(winW, winH)
end

function love.resize(w, h)
    updateViewport(w, h)
end

function love.update(dt)
    if not app then return end
    Shaders.update(dt)
    Synth.update(dt)
    app:update(dt)
end

function love.draw()
    if not (app and love and love.graphics) then
        return
    end
    local lg = love.graphics

    local drewToCanvas = false
    if canvas and lg.setCanvas then
        local ok = pcall(function()
            local okStencil = pcall(lg.setCanvas, { canvas, stencil = true })
            if not okStencil then
                lg.setCanvas(canvas)
            end
            lg.clear(0.05, 0.07, 0.09, 1)
            Renderer.draw(app)
            lg.setCanvas()
        end)
        drewToCanvas = ok
        if not ok then
            pcall(lg.setCanvas)
        end
    end

    if drewToCanvas then
        lg.clear(0.02, 0.03, 0.04, 1)
        lg.push()
        lg.translate(viewport.x, viewport.y)
        if app.settings.crtEnabled then
            Shaders.applyCRT(canvas, viewport.w, viewport.h, 0.75)
        else
            lg.setColor(1, 1, 1, 1)
            lg.draw(canvas, 0, 0, 0, viewport.scale, viewport.scale)
        end
        lg.pop()
    else
        -- Direct fallback if canvases are unavailable
        lg.clear(0.02, 0.03, 0.04, 1)
        lg.push()
        lg.translate(viewport.x, viewport.y)
        lg.scale(viewport.scale, viewport.scale)
        Renderer.draw(app)
        lg.pop()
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
