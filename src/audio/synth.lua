local Synth = {}

local RATE = 44100
local PI2 = math.pi * 2
local math_sin = math.sin
local math_exp = math.exp
local math_floor = math.floor
local math_min = math.min
local math_max = math.max
local math_abs = math.abs

local sfxEnabled = true
local musicEnabled = true
local sfxVolume = 0.72
local musicVolume = 0.34
local currentMusicGain = 0
local initialized = false

local soundDataCache = {}
local activePools = {}
local bgmSource = nil
local MAX_VOICES = 8

-- Deterministic LCG so synthesis never perturbs global RNG
local rngState = 2463534242
local function noise()
    rngState = (rngState * 1664525 + 1013904223) % 4294967296
    return (rngState / 2147483648) - 1
end

local function clamp(x, lo, hi)
    if x < lo then return lo end
    if x > hi then return hi end
    return x
end

local function softClip(x)
    -- Smooth analog saturation
    if x > 0 then
        return x / (1 + 0.18 * x)
    end
    return x / (1 - 0.18 * x)
end

local function tri(phase)
    local p = phase % 1
    if p < 0.25 then return p * 4 end
    if p < 0.75 then return 2 - p * 4 end
    return p * 4 - 4
end

local function saw(phase)
    return (phase % 1) * 2 - 1
end

local function midiToFreq(m)
    return 440 * (2 ^ ((m - 69) / 12))
end

local function makeSoundData(duration, fn)
    if not (love and love.sound and love.sound.newSoundData) then
        return nil
    end
    local samples = math_max(1, math_floor(duration * RATE))
    local ok, sd = pcall(love.sound.newSoundData, samples, RATE, 16, 1)
    if not ok or not sd then
        return nil
    end
    for i = 0, samples - 1 do
        local t = i / RATE
        local s = fn(t, i, samples) or 0
        s = clamp(softClip(s), -0.98, 0.98)
        sd:setSample(i, s)
    end
    return sd
end

local function buildCardHover()
    local lp = 0
    return makeSoundData(0.045, function(t)
        local env = math_exp(-t * 110) * math_min(1, t / 0.002)
        local n = noise()
        lp = lp + 0.35 * (n - lp)
        local papery = (n - lp) * 0.45
        local tick = math_sin(PI2 * (1350 - t * 4000) * t) * 0.16 * math_exp(-t * 180)
        return (papery + tick) * env * 0.52
    end)
end

local function buildCardSelect()
    local phase = 0
    local lp = 0
    return makeSoundData(0.085, function(t)
        local freq = 420 + 680 * (1 - math_exp(-t * 42))
        phase = phase + freq / RATE
        local env = math_exp(-t * 48) * math_min(1, t / 0.002)
        local snap = math_sin(PI2 * phase) * 0.46 + math_sin(PI2 * phase * 2.02) * 0.15
        local n = noise()
        lp = lp + 0.42 * (n - lp)
        local click = (n - lp) * math_exp(-t * 180) * 0.42
        return (snap + click) * env * 0.65
    end)
end

local function buildCardDeselect()
    local phase = 0
    local lp = 0
    return makeSoundData(0.075, function(t)
        local freq = 700 - 360 * (1 - math_exp(-t * 36))
        phase = phase + freq / RATE
        local env = math_exp(-t * 54) * math_min(1, t / 0.002)
        local body = math_sin(PI2 * phase) * 0.40
        local n = noise()
        lp = lp + 0.28 * (n - lp)
        local click = (n - lp) * math_exp(-t * 150) * 0.30
        return (body + click) * env * 0.56
    end)
end

local function buildCardDeal()
    local lp1, lp2 = 0, 0
    return makeSoundData(0.145, function(t)
        local u = t / 0.145
        local env = math_sin(u * math.pi) * math_exp(-u * 1.4)
        local n = noise()
        local cutoff = 0.08 + 0.32 * math_sin(u * math.pi)
        lp1 = lp1 + cutoff * (n - lp1)
        lp2 = lp2 + (cutoff * 0.35) * (lp1 - lp2)
        local airy = (lp1 - lp2) * 1.85
        local snap = math_sin(PI2 * (900 - u * 420) * t) * math_exp(-t * 85) * 0.12
        return (airy + snap) * env * 0.58
    end)
end

local function buildChipHit()
    -- Bright metallic poker-chip clink + crisp harmonic ping
    local lp = 0
    return makeSoundData(0.20, function(t)
        local env = math_exp(-t * 24) * math_min(1, t / 0.0015)
        local ping =
            math_sin(PI2 * 1046.5 * t) * 0.38 +
            math_sin(PI2 * 1568.0 * t) * 0.24 * math_exp(-t * 12) +
            math_sin(PI2 * 2637.0 * t) * 0.18 * math_exp(-t * 28) +
            math_sin(PI2 * 3840.0 * t) * 0.12 * math_exp(-t * 48)
        local n = noise()
        lp = lp + 0.45 * (n - lp)
        local clink = (n - lp) * math_exp(-t * 210) * 0.55
        return (ping + clink) * env * 0.72
    end)
end

local function buildMultHit()
    -- Punchy warm bassy synth thump + fifth chord tone
    local phase = 0
    return makeSoundData(0.26, function(t)
        local f = 148 + 185 * math_exp(-t * 36)
        phase = phase + f / RATE
        local subEnv = math_exp(-t * 14) * math_min(1, t / 0.002)
        local body = math_sin(PI2 * phase) * 0.58 * subEnv
        local chordEnv = math_exp(-t * 16) * math_min(1, t / 0.003)
        local tone = (
            tri(293.66 * t) * 0.26 +
            math_sin(PI2 * 440.0 * t) * 0.22 +
            tri(587.33 * t) * 0.14
        ) * chordEnv
        local transient = noise() * math_exp(-t * 240) * 0.25
        return (body + tone + transient) * 0.78
    end)
end

local function buildXMultHit()
    -- Dramatic high-energy harmonic laser/bell swell
    local ph1, ph2 = 0, 0
    return makeSoundData(0.42, function(t)
        local u = t / 0.42
        local f1 = 330 * (1 + 1.0 * (1 - math_exp(-t * 14)))
        local f2 = f1 * 1.498
        ph1 = ph1 + f1 / RATE
        ph2 = ph2 + f2 / RATE
        local env = math_min(1, t / 0.008) * math_exp(-t * 6.5)
        local sweep = (saw(ph1) * 0.24 + tri(ph2) * 0.22) * (0.55 + 0.45 * (1 - u))
        local shimmer = (
            math_sin(PI2 * 880 * t) * 0.24 +
            math_sin(PI2 * 1318.5 * t) * 0.20 +
            math_sin(PI2 * 1760 * t) * 0.14 * (0.5 + 0.5 * math_sin(PI2 * 18 * t))
        ) * math_exp(-t * 5.8)
        local punch = math_sin(PI2 * (120 + 220 * math_exp(-t * 28)) * t) * math_exp(-t * 18) * 0.36
        return (sweep + shimmer + punch) * env * 0.72
    end)
end

local function buildCoin()
    return makeSoundData(0.36, function(t)
        if t < 0.075 then
            local env = math_min(1, t / 0.002) * math_exp(-t * 18)
            return (math_sin(PI2 * 987.77 * t) * 0.55 + math_sin(PI2 * 1975.53 * t) * 0.18) * env * 0.65
        else
            local dt = t - 0.075
            local env = math_min(1, dt / 0.002) * math_exp(-dt * 11)
            return (
                math_sin(PI2 * 1318.51 * dt) * 0.52 +
                math_sin(PI2 * 2637.02 * dt) * 0.20 +
                math_sin(PI2 * 3955.53 * dt) * 0.08
            ) * env * 0.68
        end
    end)
end

local function buildButton()
    local lp = 0
    local ph = 0
    return makeSoundData(0.065, function(t)
        local f = 260 + 220 * math_exp(-t * 70)
        ph = ph + f / RATE
        local env = math_exp(-t * 72) * math_min(1, t / 0.0015)
        local thock = math_sin(PI2 * ph) * 0.52
        local n = noise()
        lp = lp + 0.5 * (n - lp)
        local snap = (n - lp) * math_exp(-t * 220) * 0.38
        return (thock + snap) * env * 0.68
    end)
end

local function buildShatter()
    local shards = {
        { t0 = 0.000, f = 2680, d = 19, a = 0.22 },
        { t0 = 0.015, f = 3510, d = 24, a = 0.20 },
        { t0 = 0.032, f = 4190, d = 22, a = 0.18 },
        { t0 = 0.055, f = 2120, d = 16, a = 0.17 },
        { t0 = 0.082, f = 4920, d = 28, a = 0.15 },
        { t0 = 0.115, f = 3180, d = 18, a = 0.15 },
        { t0 = 0.160, f = 5480, d = 26, a = 0.12 },
    }
    local lp = 0
    return makeSoundData(0.45, function(t)
        local n = noise()
        lp = lp + 0.35 * (n - lp)
        local burst = (n - lp) * math_exp(-t * 16) * 0.42
        local s = burst
        for i = 1, #shards do
            local sh = shards[i]
            if t >= sh.t0 then
                local dt = t - sh.t0
                s = s + math_sin(PI2 * sh.f * dt) * math_exp(-dt * sh.d) * sh.a
            end
        end
        return s * 0.78
    end)
end

local function buildNope()
    -- Comical descending brass/trombone "Nope!"
    local ph = 0
    local lp = 0
    return makeSoundData(0.48, function(t)
        local f
        local env
        if t < 0.16 then
            f = 246 - 42 * (t / 0.16)
            env = math_min(1, t / 0.012) * math_exp(-t * 5.2)
        else
            local dt = t - 0.16
            f = 196 - 68 * (dt / 0.32) + math_sin(PI2 * 11 * dt) * 4.5
            env = math_min(1, dt / 0.012) * math_exp(-dt * 4.8)
        end
        ph = ph + f / RATE
        local raw = saw(ph) * 0.48 + saw(ph * 1.006) * 0.25 + math_sin(PI2 * ph * 0.5) * 0.22
        lp = lp + 0.18 * (raw - lp)
        return lp * env * 0.72
    end)
end

local function buildFlame()
    local lp1, lp2 = 0, 0
    return makeSoundData(0.62, function(t)
        local u = t / 0.62
        local env = math_min(1, t / 0.045) * math_exp(-u * 2.7)
        local n = noise()
        local mod = 0.05 + 0.12 * (0.5 + 0.5 * math_sin(PI2 * 9.5 * t)) * (1 - u * 0.6)
        lp1 = lp1 + mod * (n - lp1)
        lp2 = lp2 + (mod * 0.6) * (lp1 - lp2)
        local rumble = math_sin(PI2 * (68 + 30 * math_exp(-t * 8)) * t) * 0.24 * math_exp(-u * 3.0)
        return (lp2 * 2.1 + rumble) * env * 0.80
    end)
end

local function buildLevelUp()
    -- Sparkling cosmic Lydian arpeggio
    local notes = { 60, 64, 67, 71, 74, 78, 84 } -- C4 E4 G4 B4 D5 F#5 C6
    return makeSoundData(0.74, function(t)
        local s = 0
        for i = 1, #notes do
            local t0 = (i - 1) * 0.058
            if t >= t0 then
                local dt = t - t0
                local f = midiToFreq(notes[i])
                local env = math_min(1, dt / 0.006) * math_exp(-dt * 6.5)
                s = s + (math_sin(PI2 * f * dt) * 0.22 + math_sin(PI2 * f * 2 * dt) * 0.09) * env
            end
        end
        return s * 0.78
    end)
end

local function buildTarot()
    -- Mystical shimmering celesta chord
    local notes = { 57, 64, 69, 71, 76, 81 } -- A3 E4 A4 B4 E5 A5
    return makeSoundData(0.66, function(t)
        local s = 0
        for i = 1, #notes do
            local t0 = (i - 1) * 0.032
            if t >= t0 then
                local dt = t - t0
                local f = midiToFreq(notes[i])
                local vib = 1 + 0.004 * math_sin(PI2 * 5.8 * dt)
                local env = math_min(1, dt / 0.014) * math_exp(-dt * 4.8)
                s = s + (math_sin(PI2 * f * vib * dt) * 0.19 + math_sin(PI2 * f * 2.002 * dt) * 0.07) * env
            end
        end
        return s * 0.76
    end)
end

local function buildVictory()
    -- Triumphant retro synth fanfare chord
    local hits = {
        { t0 = 0.00, notes = { 60, 64, 67 }, d = 6.2 },
        { t0 = 0.13, notes = { 64, 67, 72 }, d = 5.5 },
        { t0 = 0.26, notes = { 67, 71, 74, 79 }, d = 2.6 },
    }
    return makeSoundData(0.98, function(t)
        local s = 0
        for h = 1, #hits do
            local hit = hits[h]
            if t >= hit.t0 then
                local dt = t - hit.t0
                local env = math_min(1, dt / 0.010) * math_exp(-dt * hit.d)
                for i = 1, #hit.notes do
                    local f = midiToFreq(hit.notes[i])
                    s = s + (tri(f * dt) * 0.12 + math_sin(PI2 * f * dt) * 0.11 + saw(f * 1.003 * dt) * 0.04) * env
                end
            end
        end
        return s * 0.80
    end)
end

local function buildGameOver()
    -- Moody descending minor cadence
    local hits = {
        { t0 = 0.00, notes = { 57, 60, 64 }, d = 3.2 }, -- Am
        { t0 = 0.28, notes = { 55, 59, 62 }, d = 3.0 }, -- G
        { t0 = 0.56, notes = { 53, 56, 60 }, d = 2.4 }, -- Fm
        { t0 = 0.82, notes = { 52, 55, 59 }, d = 1.6 }, -- Em
    }
    return makeSoundData(1.38, function(t)
        local s = 0
        for h = 1, #hits do
            local hit = hits[h]
            if t >= hit.t0 then
                local dt = t - hit.t0
                local env = math_min(1, dt / 0.025) * math_exp(-dt * hit.d)
                for i = 1, #hit.notes do
                    local f = midiToFreq(hit.notes[i])
                    s = s + (math_sin(PI2 * f * dt) * 0.16 + tri(f * 0.999 * dt) * 0.06) * env
                end
            end
        end
        return s * 0.72
    end)
end

local function buildBGM()
    if not (love and love.sound and love.sound.newSoundData) then
        return nil
    end

    -- Balatro-inspired hypnotic 7/4 lounge electric-piano waltz!
    -- 4 bars * 7 beats = 28 beats at 105 BPM = EXACTLY 16.0 seconds seamless loop.
    local beatDur = 60 / 105
    local barDur = beatDur * 7
    local totalDur = barDur * 4
    local samples = math_floor(totalDur * RATE)

    local buf = {}
    for i = 0, samples - 1 do
        buf[i] = 0
    end

    -- Precompute MIDI chords: Dm9 -> G13 -> Cmaj9 -> A7alt
    local progression = {
        { bass = 50, chord = { 53, 57, 60, 64 }, lead = { { 0, 69 }, { 2.5, 67 }, { 4, 64 }, { 5.5, 62 } } },
        { bass = 43, chord = { 53, 57, 59, 64 }, lead = { { 0, 71 }, { 2.5, 69 }, { 4, 64 }, { 5.5, 65 } } },
        { bass = 48, chord = { 52, 55, 59, 62 }, lead = { { 0, 67 }, { 2.0, 71 }, { 4, 69 }, { 5.5, 67 } } },
        { bass = 45, chord = { 55, 58, 61, 64 }, lead = { { 0, 64 }, { 2.5, 67 }, { 4.5, 65 }, { 5.5, 64 } } },
    }

    local function addRhodesNote(startSec, durSec, midi, amp)
        local freq = midiToFreq(midi)
        local i0 = math_floor(startSec * RATE)
        local n = math_floor(durSec * RATE)
        local w1 = PI2 * freq
        local w2 = PI2 * freq * 2.0
        for j = 0, n - 1 do
            local idx = (i0 + j) % samples
            local t = j / RATE
            local atk = math_min(1, t / 0.018)
            local rel = 1
            if t > durSec - 0.14 then
                rel = math_max(0, (durSec - t) / 0.14)
            end
            local dec = math_exp(-t * 1.45)
            local trem = 0.88 + 0.12 * math_sin(PI2 * 3.2 * t)
            local tine = math_sin(w2 * t) * 0.24 * math_exp(-t * 5.2)
            local body = math_sin(w1 * t + 0.25 * math_sin(w1 * t) * math_exp(-t * 3.5))
            buf[idx] = buf[idx] + (body + tine) * atk * dec * rel * trem * amp
        end
    end

    local function addBassNote(startSec, durSec, midi, amp)
        local freq = midiToFreq(midi)
        local i0 = math_floor(startSec * RATE)
        local n = math_floor(durSec * RATE)
        local w = PI2 * freq
        for j = 0, n - 1 do
            local idx = (i0 + j) % samples
            local t = j / RATE
            local atk = math_min(1, t / 0.025)
            local rel = 1
            if t > durSec - 0.10 then
                rel = math_max(0, (durSec - t) / 0.10)
            end
            local dec = math_exp(-t * 1.9)
            local s = math_sin(w * t) * 0.84 + math_sin(w * 2 * t) * 0.16
            buf[idx] = buf[idx] + s * atk * dec * rel * amp
        end
    end

    local function addBrushTick(startSec, amp)
        local i0 = math_floor(startSec * RATE)
        local n = math_floor(0.055 * RATE)
        local prev = 0
        for j = 0, n - 1 do
            local idx = (i0 + j) % samples
            local t = j / RATE
            local env = math_exp(-t * 68)
            local rn = noise()
            local hp = rn - prev
            prev = prev + 0.28 * hp
            buf[idx] = buf[idx] + hp * env * amp
        end
    end

    for b = 1, 4 do
        local barStart = (b - 1) * barDur
        local bar = progression[b]

        -- Mellow pulsing Rhodes chord pads (beat 1 & beat 4.5 for authentic 7/4 groove)
        for i = 1, #bar.chord do
            addRhodesNote(barStart + (i - 1) * 0.022, beatDur * 3.8, bar.chord[i], 0.068)
            addRhodesNote(barStart + beatDur * 4 + (i - 1) * 0.020, beatDur * 3.1, bar.chord[i], 0.052)
        end

        -- Warm sub bass walking pulse on 1, 4, 6
        addBassNote(barStart, beatDur * 2.9, bar.bass, 0.20)
        addBassNote(barStart + beatDur * 3.5, beatDur * 1.9, bar.bass + 7, 0.13)
        addBassNote(barStart + beatDur * 5.5, beatDur * 1.4, bar.bass + (b == 4 and -2 or 5), 0.12)

        -- Hypnotic sparse lounge melody chimes
        for i = 1, #bar.lead do
            local evt = bar.lead[i]
            addRhodesNote(barStart + evt[1] * beatDur, beatDur * 2.2, evt[2], 0.056)
        end

        -- Soft brush shaker ticks on 7/4 feel
        addBrushTick(barStart + beatDur * 1.0, 0.024)
        addBrushTick(barStart + beatDur * 2.5, 0.018)
        addBrushTick(barStart + beatDur * 4.0, 0.025)
        addBrushTick(barStart + beatDur * 5.5, 0.018)
        addBrushTick(barStart + beatDur * 6.5, 0.015)
    end

    local ok, sd = pcall(love.sound.newSoundData, samples, RATE, 16, 1)
    if not ok or not sd then
        return nil
    end

    for i = 0, samples - 1 do
        local s = clamp(softClip(buf[i]), -0.95, 0.95)
        sd:setSample(i, s)
    end
    return sd
end

function Synth.init()
    if initialized then
        return
    end
    initialized = true

    if not (love and love.sound and love.audio) then
        return
    end

    local builders = {
        card_hover = buildCardHover,
        card_select = buildCardSelect,
        card_deselect = buildCardDeselect,
        card_deal = buildCardDeal,
        chip_hit = buildChipHit,
        mult_hit = buildMultHit,
        xmult_hit = buildXMultHit,
        coin = buildCoin,
        button = buildButton,
        shatter = buildShatter,
        nope = buildNope,
        flame = buildFlame,
        level_up = buildLevelUp,
        tarot = buildTarot,
        victory = buildVictory,
        gameover = buildGameOver,
    }

    for name, fn in pairs(builders) do
        local ok, sd = pcall(fn)
        if ok and sd then
            soundDataCache[name] = sd
            activePools[name] = {}
        end
    end

    local ok, bgmData = pcall(buildBGM)
    if ok and bgmData then
        local okSrc, src = pcall(love.audio.newSource, bgmData, "static")
        if okSrc and src then
            pcall(function()
                src:setLooping(true)
                src:setVolume(0)
                if musicEnabled then
                    src:play()
                    currentMusicGain = musicVolume
                    src:setVolume(currentMusicGain)
                end
            end)
            bgmSource = src
        end
    end
end

function Synth.play(name, pitch, volume)
    if not sfxEnabled then
        return
    end
    if not initialized then
        Synth.init()
    end
    local sd = soundDataCache[name]
    if not sd or not (love and love.audio and love.audio.newSource) then
        return
    end

    local pool = activePools[name]
    if not pool then
        pool = {}
        activePools[name] = pool
    end

    -- Recycle finished voice from pool to avoid churn
    local src = nil
    for i = 1, #pool do
        local candidate = pool[i]
        local okPlaying, playing = pcall(candidate.isPlaying, candidate)
        if okPlaying and not playing then
            src = candidate
            break
        end
    end

    if not src then
        if #pool < MAX_VOICES then
            local okNew, newSrc = pcall(love.audio.newSource, sd, "static")
            if okNew and newSrc then
                src = newSrc
                pool[#pool + 1] = src
            end
        else
            src = pool[1]
            pcall(src.stop, src)
        end
    end

    if not src then
        return
    end

    local finalPitch = clamp(pitch or 1.0, 0.25, 4.0)
    local finalVol = clamp((volume or 1.0) * sfxVolume, 0.0, 1.0)
    pcall(function()
        src:setPitch(finalPitch)
        src:setVolume(finalVol)
        src:seek(0)
        src:play()
    end)
end

function Synth.setSfxEnabled(bool)
    sfxEnabled = not not bool
end

function Synth.isSfxEnabled()
    return sfxEnabled
end

function Synth.setMusicEnabled(bool)
    musicEnabled = not not bool
    if bgmSource and musicEnabled then
        pcall(function()
            if not bgmSource:isPlaying() then
                bgmSource:play()
            end
        end)
    end
end

function Synth.isMusicEnabled()
    return musicEnabled
end

function Synth.setSfxVolume(v)
    sfxVolume = clamp(v or 0.72, 0, 1)
end

function Synth.getSfxVolume()
    return sfxVolume
end

function Synth.setMusicVolume(v)
    musicVolume = clamp(v or 0.34, 0, 1)
end

function Synth.getMusicVolume()
    return musicVolume
end

function Synth.update(dt)
    if not bgmSource then
        return
    end
    dt = clamp(dt or 0, 0, 0.05)
    local target = musicEnabled and musicVolume or 0
    local diff = target - currentMusicGain
    if math_abs(diff) > 0.002 then
        currentMusicGain = currentMusicGain + diff * (1 - math_exp(-5.0 * dt))
    else
        currentMusicGain = target
    end

    pcall(function()
        bgmSource:setVolume(currentMusicGain)
        if musicEnabled and currentMusicGain > 0.001 and not bgmSource:isPlaying() then
            bgmSource:play()
        elseif not musicEnabled and currentMusicGain <= 0.002 and bgmSource:isPlaying() then
            bgmSource:pause()
        end
    end)
end

return Synth
