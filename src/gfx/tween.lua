local Tween = {}

local math_exp = math.exp
local math_sin = math.sin
local math_cos = math.cos
local math_pi = math.pi
local math_min = math.min
local math_max = math.max
local math_abs = math.abs
local math_random = math.random

function Tween.clamp(v, lo, hi)
    if v < lo then
        return lo
    elseif v > hi then
        return hi
    end
    return v
end

function Tween.lerp(a, b, t)
    return a + (b - a) * t
end

function Tween.damp(a, b, lambda, dt)
    return Tween.lerp(a, b, 1 - math_exp(-lambda * dt))
end

function Tween.easeOutCubic(t)
    t = Tween.clamp(t, 0, 1)
    local u = 1 - t
    return 1 - u * u * u
end

function Tween.easeOutQuad(t)
    t = Tween.clamp(t, 0, 1)
    local u = 1 - t
    return 1 - u * u
end

function Tween.easeInOutQuad(t)
    t = Tween.clamp(t, 0, 1)
    if t < 0.5 then
        return 2 * t * t
    end
    local u = -2 * t + 2
    return 1 - (u * u) * 0.5
end

function Tween.easeOutBack(t)
    t = Tween.clamp(t, 0, 1)
    local c1 = 1.70158
    local c3 = c1 + 1
    local u = t - 1
    return 1 + c3 * u * u * u + c1 * u * u
end

function Tween.easeOutElastic(t)
    t = Tween.clamp(t, 0, 1)
    if t == 0 or t == 1 then
        return t
    end
    local c4 = (2 * math_pi) / 3
    return (2 ^ (-10 * t)) * math_sin((t * 10 - 0.75) * c4) + 1
end

-- Spring physics class
local Spring = {}
Spring.__index = Spring

function Tween.newSpring(value, stiffness, damping)
    local v = value or 0
    return setmetatable({
        value = v,
        target = v,
        velocity = 0,
        stiffness = stiffness or 220,
        damping = damping or 18,
    }, Spring)
end

function Spring:setTarget(v)
    self.target = v
end

function Spring:setValue(v)
    self.value = v
    self.target = v
    self.velocity = 0
end

function Spring:impulse(v)
    self.velocity = self.velocity + v
end

function Spring:update(dt)
    if dt <= 0 then
        return self.value
    end
    -- Clamp & sub-step for rock-solid stability even on frame hitches
    local remaining = math_min(dt, 0.05)
    local step = 1 / 120
    local k = self.stiffness
    local c = self.damping
    local target = self.target
    local x = self.value
    local v = self.velocity

    while remaining > 0 do
        local h = remaining < step and remaining or step
        local force = (target - x) * k - v * c
        v = v + force * h
        x = x + v * h
        remaining = remaining - h
    end

    self.value = x
    self.velocity = v
    return x
end

function Spring:get()
    return self.value
end

function Spring:isSettled(eps)
    eps = eps or 0.001
    return math_abs(self.value - self.target) < eps and math_abs(self.velocity) < eps
end

-- Juice manager: screen shake, floating score popups, confetti/spark bursts
local Juice = {}
Juice.__index = Juice

function Tween.newJuice()
    return setmetatable({
        shake = 0,
        shakeTime = 0,
        shakeX = 0,
        shakeY = 0,
        popups = {},
        sparks = {},
        fontCache = {},
    }, Juice)
end

function Juice:clear()
    self.shake = 0
    self.shakeTime = 0
    self.shakeX = 0
    self.shakeY = 0
    self.popups = {}
    self.sparks = {}
end

function Juice:addShake(amount)
    self.shake = math_min(28, self.shake + (amount or 4))
end

function Juice:getShakeOffset()
    return self.shakeX, self.shakeY
end

function Juice:spawnPopup(x, y, text, color, scale)
    local c = color or { 1, 1, 1, 1 }
    self.popups[#self.popups + 1] = {
        x = x,
        y = y,
        vx = (math_random() - 0.5) * 26,
        vy = -68 - math_random() * 24,
        text = tostring(text),
        color = { c[1] or 1, c[2] or 1, c[3] or 1, c[4] or 1 },
        scale = scale or 1,
        age = 0,
        life = 0.88,
        rot = (math_random() - 0.5) * 0.22,
    }
end

function Juice:spawnSparks(x, y, color, count)
    local n = count or 12
    local base = color or { 1, 0.82, 0.22, 1 }
    for i = 1, n do
        local ang = (i / n) * math_pi * 2 + (math_random() - 0.5) * 0.65
        local spd = 75 + math_random() * 210
        local tint = 0.85 + math_random() * 0.3
        local shape = math_random(1, 3)
        self.sparks[#self.sparks + 1] = {
            x = x,
            y = y,
            vx = math_cos(ang) * spd,
            vy = math_sin(ang) * spd - 45,
            size = 3 + math_random() * 5,
            color = {
                math_min(1, (base[1] or 1) * tint),
                math_min(1, (base[2] or 1) * tint),
                math_min(1, (base[3] or 1) * tint),
                base[4] or 1,
            },
            rot = math_random() * math_pi * 2,
            vrot = (math_random() - 0.5) * 14,
            age = 0,
            life = 0.38 + math_random() * 0.38,
            gravity = 290 + math_random() * 140,
            shape = shape, -- 1=diamond, 2=rect confetti, 3=circle
        }
    end
end

function Juice:update(dt)
    if dt <= 0 then
        return
    end
    local clampedDt = math_min(dt, 0.05)

    -- Update screen shake
    self.shakeTime = self.shakeTime + clampedDt
    if self.shake > 0.08 then
        self.shake = self.shake * math_exp(-10.5 * clampedDt)
        self.shakeX = math_sin(self.shakeTime * 73.1) * self.shake + (math_random() - 0.5) * self.shake * 0.5
        self.shakeY = math_cos(self.shakeTime * 61.7) * self.shake + (math_random() - 0.5) * self.shake * 0.5
    else
        self.shake = 0
        self.shakeX = 0
        self.shakeY = 0
    end

    -- Update sparks
    local sparks = self.sparks
    local si = 1
    while si <= #sparks do
        local p = sparks[si]
        p.age = p.age + clampedDt
        if p.age >= p.life then
            sparks[si] = sparks[#sparks]
            sparks[#sparks] = nil
        else
            p.vy = p.vy + p.gravity * clampedDt
            local drag = math_exp(-2.8 * clampedDt)
            p.vx = p.vx * drag
            p.x = p.x + p.vx * clampedDt
            p.y = p.y + p.vy * clampedDt
            p.rot = p.rot + p.vrot * clampedDt
            si = si + 1
        end
    end

    -- Update floating popups
    local popups = self.popups
    local pi = 1
    while pi <= #popups do
        local pop = popups[pi]
        pop.age = pop.age + clampedDt
        if pop.age >= pop.life then
            popups[pi] = popups[#popups]
            popups[#popups] = nil
        else
            pop.x = pop.x + pop.vx * clampedDt
            pop.y = pop.y + pop.vy * clampedDt
            pop.vy = pop.vy * math_exp(-3.4 * clampedDt)
            pop.vx = pop.vx * math_exp(-4.0 * clampedDt)
            pop.rot = pop.rot * math_exp(-3.0 * clampedDt)
            pi = pi + 1
        end
    end
end

function Juice:_getPopupFont(size)
    local key = math.floor(size + 0.5)
    local f = self.fontCache[key]
    if not f and love and love.graphics and love.graphics.newFont then
        f = love.graphics.newFont(key)
        self.fontCache[key] = f
    end
    return f
end

function Juice:draw()
    if not (love and love.graphics) then
        return
    end
    local lg = love.graphics
    local pr, pg, pb, pa = lg.getColor()
    local prevFont = lg.getFont()

    -- Draw sparks / confetti
    local sparks = self.sparks
    for i = 1, #sparks do
        local p = sparks[i]
        local t = p.age / p.life
        local alpha = (1 - t * t) * p.color[4]
        local s = p.size * (1 - 0.55 * t)
        lg.push()
        lg.translate(p.x, p.y)
        lg.rotate(p.rot)
        lg.setColor(p.color[1], p.color[2], p.color[3], alpha)
        if p.shape == 1 then
            lg.polygon("fill", 0, -s * 1.25, s * 0.85, 0, 0, s * 1.25, -s * 0.85, 0)
        elseif p.shape == 2 then
            lg.rectangle("fill", -s * 0.9, -s * 0.45, s * 1.8, s * 0.9)
        else
            lg.circle("fill", 0, 0, s * 0.72)
        end
        lg.pop()
    end

    -- Draw popups
    local popups = self.popups
    local baseFont = self:_getPopupFont(24)
    if baseFont then
        lg.setFont(baseFont)
    end
    for i = 1, #popups do
        local pop = popups[i]
        local t = pop.age / pop.life
        local popScale
        if t < 0.18 then
            popScale = Tween.easeOutBack(t / 0.18) * 1.15
        elseif t < 0.36 then
            popScale = Tween.lerp(1.15, 1.0, (t - 0.18) / 0.18)
        else
            popScale = Tween.lerp(1.0, 0.92, (t - 0.36) / 0.64)
        end
        local alpha = 1
        if t > 0.58 then
            alpha = 1 - Tween.easeOutQuad((t - 0.58) / 0.42)
        end
        alpha = alpha * pop.color[4]

        local font = baseFont or lg.getFont()
        local tw = font:getWidth(pop.text)
        local th = font:getHeight()
        local sc = pop.scale * popScale

        lg.push()
        lg.translate(pop.x, pop.y)
        lg.rotate(pop.rot)
        lg.scale(sc, sc)

        -- Chunky dark outline shadow for Balatro readability
        lg.setColor(0.06, 0.08, 0.10, alpha * 0.92)
        lg.print(pop.text, -tw * 0.5 + 2, -th * 0.5 + 3)
        lg.print(pop.text, -tw * 0.5 - 1.5, -th * 0.5)
        lg.print(pop.text, -tw * 0.5 + 1.5, -th * 0.5)
        lg.print(pop.text, -tw * 0.5, -th * 0.5 - 1.5)
        lg.print(pop.text, -tw * 0.5, -th * 0.5 + 1.5)

        lg.setColor(pop.color[1], pop.color[2], pop.color[3], alpha)
        lg.print(pop.text, -tw * 0.5, -th * 0.5)
        lg.pop()
    end

    if prevFont then
        lg.setFont(prevFont)
    end
    lg.setColor(pr, pg, pb, pa)
end

-- Default shared Juice instance
Tween.Juice = Tween.newJuice()

return Tween
