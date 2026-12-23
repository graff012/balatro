-- Game Controller: live app state, input, drag-to-reorder, scoring choreography, audio & saves
local rng = require("src.engine.rng")
local constants = require("src.engine.constants")
local data = require("src.engine.data")
local jokersMod = require("src.engine.jokers")
local poker = require("src.engine.poker")
local scoring = require("src.engine.scoring")
local stateMod = require("src.engine.state")
local saveMod = require("src.engine.save")

local Synth = require("src.audio.synth")
local Tween = require("src.gfx.tween")
local UI = require("src.gfx.ui_widgets")
local Tutorial = require("src.game.tutorial")

local Controller = {}
Controller.__index = Controller

Controller.VIRTUAL_W = 1280
Controller.VIRTUAL_H = 720

local SAVE_RUN_FILE = "save_run.lua"
local SAVE_SETTINGS_FILE = "save_settings.lua"
local DRAG_THRESHOLD = 8

local DEFAULT_SETTINGS = {
    speed = 1,
    resolution = "1080p",
    crtEnabled = false,
    sfxEnabled = true,
    musicEnabled = true,
    sfxVolume = 0.72,
    musicVolume = 0.34,
    highContrastSuits = false,
    tutorialCompleted = false,
}

local RESOLUTION_PRESETS = {
    ["720p"]  = { w = 1280, h = 720,  fullscreen = false },
    ["1080p"] = { w = 1920, h = 1080, fullscreen = false },
    ["1440p"] = { w = 2560, h = 1440, fullscreen = false },
    ["full"]  = { w = 1920, h = 1080, fullscreen = true  },
}

local function clamp(v, lo, hi)
    if v < lo then return lo end
    if v > hi then return hi end
    return v
end

local function copySettings(src)
    local out = {}
    for k, v in pairs(DEFAULT_SETTINGS) do
        if src and src[k] ~= nil then
            out[k] = src[k]
        else
            out[k] = v
        end
    end
    return out
end

local function hasFS()
    return love and love.filesystem and love.filesystem.write and love.filesystem.read
end

local function fsExists(filename)
    if not (love and love.filesystem) then
        return false
    end
    if love.filesystem.getInfo then
        local ok, info = pcall(love.filesystem.getInfo, filename)
        return ok and info ~= nil
    end
    if love.filesystem.exists then
        local ok, ex = pcall(love.filesystem.exists, filename)
        return ok and ex
    end
    return false
end

local function fsRead(filename)
    if not hasFS() or not fsExists(filename) then
        return nil
    end
    local ok, content = pcall(love.filesystem.read, filename)
    if ok and type(content) == "string" then
        return content
    end
    return nil
end

local function fsWrite(filename, content)
    if not hasFS() then
        return false
    end
    local ok = pcall(love.filesystem.write, filename, content)
    return ok
end

local function fsRemove(filename)
    if love and love.filesystem and love.filesystem.remove and fsExists(filename) then
        pcall(love.filesystem.remove, filename)
    end
end

function Controller.new()
    local self = setmetatable({}, Controller)

    self.screen = "menu" -- "menu" | "game"
    self.modal = nil     -- nil | "run_info" | "deck_view" | "options" | "deck_select"
    self.runInfoTab = "hands" -- "hands" | "blinds" | "guide"
    self.selectedDeckId = "red"
    self.seedInput = ""
    self.seedFocused = false
    self.tutorial = nil

    self.state = nil
    self.hasSave = false
    self.savePreview = nil

    self.settings = copySettings(nil)
    self.mouseX = Controller.VIRTUAL_W * 0.5
    self.mouseY = Controller.VIRTUAL_H * 0.5
    self.mouseDown = false

    self.hovered = nil
    self.lastHoveredId = nil
    self.selectedJokerId = nil
    self.selectedConsId = nil

    self.time = 0
    self.toast = nil
    self.hitboxes = {}

    self.displayRoundScore = 0
    self.displayChips = 0
    self.displayMult = 0
    self.displayHandScore = 0
    self.displayHandName = ""
    self.displayHandLevel = 1

    self.anim = {
        cards = {},
        jokers = {},
        played = {},
        chipsPulse = 0,
        multPulse = 0,
        handScorePulse = 0,
        roundScorePulse = 0,
        flameIntensity = 0,
        titleBounce = 0,
    }

    self.drag = {
        kind = nil,
        id = nil,
        startIdx = nil,
        curIdx = nil,
        startX = 0,
        startY = 0,
        curX = 0,
        curY = 0,
        active = false,
    }

    self.scoringAnim = {
        active = false,
        events = {},
        index = 0,
        timer = 0,
        holdTimer = 0,
        phase = "idle", -- "idle" | "events" | "hold"
        baseRoundScore = 0,
        targetChips = 0,
        targetMult = 0,
        targetHandScore = 0,
        pitchStep = 0,
        activeSourceType = nil,
        activeSourceId = nil,
        activeLabel = nil,
        activeKind = nil,
        activeEventText = nil,
        ignitedFlame = false,
        shatteredMap = {},
    }

    -- Showcase cards for Main Menu floating fan
    self.menuShowcase = {
        { kind = "joker", defId = "blueprint", edition = "foil",        baseAngle = -0.34, ox = -390, oy = 34,  phase = 0.2 },
        { kind = "joker", defId = "baron",     edition = "holographic", baseAngle = -0.17, ox = -220, oy = -26, phase = 1.4 },
        { kind = "card",  suit = "spades",     rank = 14, enhancement = "glass", edition = "polychrome", seal = "red", baseAngle = 0.0, ox = 0, oy = -42, phase = 2.6 },
        { kind = "joker", defId = "triboulet", edition = "polychrome",  baseAngle = 0.17,  ox = 220,  oy = -26, phase = 3.9 },
        { kind = "joker", defId = "joker",     edition = nil,           baseAngle = 0.34,  ox = 390,  oy = 34,  phase = 5.1 },
    }

    self.juice = Tween.Juice
    self:loadSettings()
    self:applyAudioSettings()
    self:checkSavedRun()

    return self
end

function Controller:applyDisplaySettings()
    if not (love and love.window) then return end
    local preset = RESOLUTION_PRESETS[self.settings.resolution]
    if not preset then return end
    if preset.fullscreen then
        if love.window.setFullscreen then
            pcall(love.window.setFullscreen, true, "desktop")
        end
    else
        if love.window.setFullscreen then
            pcall(love.window.setFullscreen, false)
        end
        if love.window.setMode then
            pcall(love.window.setMode, preset.w, preset.h, {
                resizable = true,
                vsync = 1,
                msaa = 4,
                highdpi = true,
                usedpiscale = true,
                minwidth = 960,
                minheight = 540,
            })
        end
    end
end

function Controller:applyAudioSettings()
    Synth.setSfxEnabled(self.settings.sfxEnabled)
    Synth.setMusicEnabled(self.settings.musicEnabled)
    Synth.setSfxVolume(self.settings.sfxVolume)
    Synth.setMusicVolume(self.settings.musicVolume)
end

function Controller:loadSettings()
    local raw = fsRead(SAVE_SETTINGS_FILE)
    if raw then
        local parsed = saveMod.deserialize(raw)
        if type(parsed) == "table" then
            self.settings = copySettings(parsed)
        end
    end
end

function Controller:saveSettings()
    fsWrite(SAVE_SETTINGS_FILE, saveMod.serialize(self.settings))
end

function Controller:checkSavedRun()
    self.hasSave = false
    self.savePreview = nil
    local raw = fsRead(SAVE_RUN_FILE)
    if not raw then
        return
    end
    local st = saveMod.deserialize(raw)
    if type(st) == "table" and st.phase and st.phase ~= "game_over" and st.fullDeck then
        self.hasSave = true
        local deckDef = data.DECKS[st.deckId] or data.DECKS.red
        self.savePreview = {
            deckName = deckDef and deckDef.name or "Red Deck",
            ante = st.ante or 1,
            round = st.round or 0,
            money = st.money or 0,
            seed = st.seed or "",
        }
    end
end

function Controller:saveRun()
    if not self.state then
        return
    end
    if self.state.phase == "game_over" then
        fsRemove(SAVE_RUN_FILE)
        self.hasSave = false
        self.savePreview = nil
        return
    end
    local ok = fsWrite(SAVE_RUN_FILE, saveMod.serialize(self.state))
    if ok then
        self.hasSave = true
        local deckDef = data.DECKS[self.state.deckId] or data.DECKS.red
        self.savePreview = {
            deckName = deckDef and deckDef.name or "Red Deck",
            ante = self.state.ante or 1,
            round = self.state.round or 0,
            money = self.state.money or 0,
            seed = self.state.seed or "",
        }
    end
end

function Controller:loadRun()
    local raw = fsRead(SAVE_RUN_FILE)
    if not raw then
        return false
    end
    local st = saveMod.deserialize(raw)
    if type(st) ~= "table" or not st.phase or not st.fullDeck then
        return false
    end
    self.state = st
    self.screen = "game"
    self.modal = nil
    self.selectedJokerId = nil
    self.selectedConsId = nil
    self.seedFocused = false
    self.displayRoundScore = st.roundScore or 0
    self.displayChips = 0
    self.displayMult = 0
    self.displayHandScore = 0
    self.anim.cards = {}
    self.anim.jokers = {}
    self.anim.played = {}
    self.juice:clear()

    -- If saved mid-scoring, safely finish or replay scoring
    if st.phase == "scoring" and st.pendingScoring then
        self:startScoringAnim(st.pendingScoring)
    else
        self.scoringAnim.active = false
        self.scoringAnim.phase = "idle"
    end
    self:showToast("Run continued!", UI.COLORS.green)
    return true
end

function Controller:startNewRun(deckId, seed)
    deckId = deckId or self.selectedDeckId or "red"
    local cleanSeed = nil
    if seed and type(seed) == "string" then
        cleanSeed = seed:gsub("^%s+", ""):gsub("%s+$", ""):upper()
        if cleanSeed == "" then cleanSeed = nil end
    end
    self.state = stateMod.createNewRun(deckId, cleanSeed)
    self.selectedDeckId = self.state.deckId
    self.screen = "game"
    self.modal = nil
    self.selectedJokerId = nil
    self.selectedConsId = nil
    self.seedFocused = false
    self.displayRoundScore = 0
    self.displayChips = 0
    self.displayMult = 0
    self.displayHandScore = 0
    self.displayHandName = ""
    self.displayHandLevel = 1
    self.anim.cards = {}
    self.anim.jokers = {}
    self.anim.played = {}
    self.anim.flameIntensity = 0
    self.scoringAnim.active = false
    self.scoringAnim.phase = "idle"
    self.juice:clear()
    Synth.play("card_deal", 1.0, 0.9)
    self:saveRun()
    self:showToast("Seed: " .. tostring(self.state.seed), UI.COLORS.gold)
end

function Controller:showToast(text, color, duration)
    if not text or text == "" then return end
    self.toast = {
        text = tostring(text),
        color = color or UI.COLORS.gold,
        timer = duration or 2.2,
        maxTimer = duration or 2.2,
    }
end

function Controller:getCardAnim(cardId, defaultX, defaultY, defaultRot, defaultScale)
    local a = self.anim.cards[cardId]
    if not a then
        a = {
            x = defaultX or 640,
            y = (defaultY or 500) + 120,
            rot = defaultRot or 0,
            scale = defaultScale or 0.75,
            targetX = defaultX or 640,
            targetY = defaultY or 500,
            targetRot = defaultRot or 0,
            targetScale = defaultScale or 1,
            bounce = 0,
            shake = 0,
        }
        self.anim.cards[cardId] = a
    end
    return a
end

function Controller:getPlayedAnim(cardId, defaultX, defaultY, defaultRot, defaultScale)
    local a = self.anim.played[cardId]
    if not a then
        a = {
            x = defaultX or 640,
            y = defaultY or 280,
            rot = defaultRot or 0,
            scale = defaultScale or 1,
            targetX = defaultX or 640,
            targetY = defaultY or 280,
            targetRot = defaultRot or 0,
            targetScale = defaultScale or 1,
            bounce = 0,
            shake = 0,
        }
        self.anim.played[cardId] = a
    end
    return a
end

function Controller:getJokerAnim(jokerId, defaultX, defaultY, defaultRot, defaultScale)
    local a = self.anim.jokers[jokerId]
    if not a then
        a = {
            x = defaultX or 600,
            y = (defaultY or 86) - 40,
            rot = defaultRot or 0,
            scale = defaultScale or 0.75,
            targetX = defaultX or 600,
            targetY = defaultY or 86,
            targetRot = defaultRot or 0,
            targetScale = defaultScale or 1,
            bounce = 0,
            shake = 0,
        }
        self.anim.jokers[jokerId] = a
    end
    return a
end

function Controller:pulseSource(sourceType, sourceId, amount)
    local a = amount or 1.0
    if sourceType == "joker" and sourceId then
        local ja = self.anim.jokers[sourceId]
        if ja then
            ja.bounce = math.min(1.6, ja.bounce + a)
            ja.shake = math.min(12, ja.shake + a * 4.5)
        end
    elseif sourceType == "card" and sourceId then
        local pa = self.anim.played[sourceId]
        if pa then
            pa.bounce = math.min(1.6, pa.bounce + a)
            pa.shake = math.min(12, pa.shake + a * 4.5)
        end
    elseif sourceType == "held_card" and sourceId then
        local ca = self.anim.cards[sourceId]
        if ca then
            ca.bounce = math.min(1.6, ca.bounce + a)
            ca.shake = math.min(12, ca.shake + a * 4.5)
        end
    end
end

function Controller:getSourcePos(sourceType, sourceId)
    if sourceType == "joker" and sourceId then
        local ja = self.anim.jokers[sourceId]
        if ja then return ja.x, ja.y end
        return 610, 86
    elseif sourceType == "card" and sourceId then
        local pa = self.anim.played[sourceId]
        if pa then return pa.x, pa.y end
        return 760, 290
    elseif sourceType == "held_card" and sourceId then
        local ca = self.anim.cards[sourceId]
        if ca then return ca.x, ca.y end
        return 760, 495
    elseif sourceType == "deck" or sourceType == "boss" or sourceType == "base" then
        return 144, 345
    end
    return 760, 290
end

function Controller:getPreviewHand()
    local st = self.state
    if not st then return nil end
    if st.phase == "scoring" and st.pendingScoring then
        return {
            handType = st.pendingScoring.handType,
            displayName = st.pendingScoring.displayName,
            level = st.pendingScoring.level,
            chips = self.displayChips,
            mult = self.displayMult,
            estimated = self.displayHandScore,
            scoring = true,
        }
    end
    if st.phase ~= "playing" then
        return nil
    end
    local sel = stateMod.getSelectedCards(st)
    if #sel == 0 then
        return nil
    end
    local opts = scoring.getActivePokerOptions(st)
    local eval = poker.evaluateHand(sel, opts)
    local hl = st.handLevels and st.handLevels[eval.type]
    local baseChips, baseMult = data.getHandChipsAndMult(hl)
    if stateMod.isBossActive(st, "the_flint") then
        baseChips = math.max(1, math.floor(baseChips / 2))
        baseMult = math.max(1, math.floor(baseMult / 2))
    end
    local est = baseChips * baseMult
    -- Quick optimistic estimate including scored card base chips (for flame feedback)
    local estChips = baseChips
    for _, c in ipairs(sel) do
        if eval.scoringMap[c.id] and not c.debuffed and not c.faceDown then
            estChips = estChips + poker.getCardBaseChips(c) + (c.bonusChips or 0)
        end
    end
    if st.deckId == "plasma" then
        local avg = math.floor((estChips + baseMult) / 2)
        est = avg * avg
    else
        est = estChips * baseMult
    end
    return {
        handType = eval.type,
        displayName = eval.displayName,
        level = hl and hl.level or 1,
        chips = baseChips,
        mult = baseMult,
        estimated = est,
        scoring = false,
        scoringMap = eval.scoringMap,
    }
end

function Controller:startScoringAnim(res)
    local st = self.state
    if not st or not res then return end

    local hl = st.handLevels and st.handLevels[res.handType]
    local baseChips, baseMult = data.getHandChipsAndMult(hl)
    if stateMod.isBossActive(st, "the_flint") then
        baseChips = math.max(1, math.floor(baseChips / 2))
        baseMult = math.max(1, math.floor(baseMult / 2))
    end

    self.anim.played = {}
    self.scoringAnim = {
        active = true,
        events = res.events or {},
        index = 0,
        timer = 0.14 / self.settings.speed,
        holdTimer = 0.55 / self.settings.speed,
        phase = "events",
        baseRoundScore = st.roundScore or 0,
        targetChips = baseChips,
        targetMult = baseMult,
        targetHandScore = 0,
        pitchStep = 0,
        activeSourceType = nil,
        activeSourceId = nil,
        activeLabel = nil,
        activeKind = nil,
        activeEventText = res.displayName,
        ignitedFlame = false,
        shatteredMap = {},
    }

    self.displayChips = baseChips
    self.displayMult = baseMult
    self.displayHandScore = 0
    self.displayHandName = res.displayName or "Hand"
    self.displayHandLevel = res.level or 1
    self.displayRoundScore = st.roundScore or 0

    Synth.play("card_deal", 1.15, 0.75)
end

local function formatMultShort(v)
    if type(v) ~= "number" then return tostring(v) end
    if v == math.floor(v) then return tostring(math.floor(v)) end
    return string.format("%.2f", v):gsub("0+$", ""):gsub("%.$", "")
end

function Controller:processNextScoringEvent()
    local sa = self.scoringAnim
    local st = self.state
    if not sa.active or not st then return end

    sa.index = sa.index + 1
    local ev = sa.events[sa.index]
    if not ev then
        -- Transition to hold phase: slam handScore into roundScore!
        local res = st.pendingScoring
        sa.phase = "hold"
        sa.activeSourceType = nil
        sa.activeSourceId = nil
        sa.activeKind = "hold"
        sa.targetChips = (res and res.finalChips) or sa.targetChips
        sa.targetMult = (res and res.finalMult) or sa.targetMult
        sa.targetHandScore = (res and res.handScore) or math.floor(sa.targetChips * sa.targetMult)
        sa.holdTimer = 0.62 / self.settings.speed
        self.anim.handScorePulse = 1.0
        self.anim.roundScorePulse = 1.0
        sa.activeEventText = UI.formatNumber(sa.targetHandScore)

        if sa.baseRoundScore + sa.targetHandScore >= (st.roundTarget or 1) then
            if not sa.ignitedFlame then
                sa.ignitedFlame = true
                Synth.play("flame", 1.0, 0.95)
                self.juice:addShake(9)
                self.juice:spawnSparks(144, 345, UI.COLORS.orange, 20)
                self.juice:spawnPopup(144, 315, "BLIND BEATEN!", UI.COLORS.gold, 1.15)
            end
        else
            Synth.play("chip_hit", 1.25, 0.8)
            self.juice:addShake(3.5)
        end
        return
    end

    sa.activeSourceType = ev.sourceType
    sa.activeSourceId = ev.sourceId
    sa.activeLabel = ev.label
    sa.activeKind = ev.kind
    sa.targetChips = ev.chipsAfter or sa.targetChips
    sa.targetMult = ev.multAfter or sa.targetMult

    local px, py = self:getSourcePos(ev.sourceType, ev.sourceId)
    local speed = self.settings.speed or 1
    local delay = 0.36 / speed

    if ev.kind == "chips" then
        sa.pitchStep = sa.pitchStep + 1
        local pitch = math.min(2.2, 0.95 + sa.pitchStep * 0.055)
        Synth.play("chip_hit", pitch, 0.9)
        self.juice:spawnPopup(px, py - 24, "+" .. UI.formatNumber(ev.value), UI.COLORS.blue, 1.02)
        self.juice:spawnSparks(px, py, UI.COLORS.blue, 7)
        self:pulseSource(ev.sourceType, ev.sourceId, 0.95)
        self.anim.chipsPulse = 1.0
        sa.activeEventText = "+" .. UI.formatNumber(ev.value) .. " Chips"
    elseif ev.kind == "mult" then
        sa.pitchStep = sa.pitchStep + 1
        local pitch = math.min(2.2, 0.95 + sa.pitchStep * 0.055)
        Synth.play("mult_hit", pitch, 0.95)
        self.juice:spawnPopup(px, py - 24, "+" .. formatMultShort(ev.value) .. " Mult", UI.COLORS.red, 1.08)
        self.juice:spawnSparks(px, py, UI.COLORS.red, 9)
        self:pulseSource(ev.sourceType, ev.sourceId, 1.05)
        self.anim.multPulse = 1.0
        sa.activeEventText = "+" .. formatMultShort(ev.value) .. " Mult"
    elseif ev.kind == "xmult" then
        sa.pitchStep = sa.pitchStep + 1
        local pitch = math.min(2.2, 1.0 + sa.pitchStep * 0.06)
        Synth.play("xmult_hit", pitch, 1.0)
        self.juice:spawnPopup(px, py - 26, "X" .. formatMultShort(ev.value) .. " Mult", UI.COLORS.red, 1.32)
        self.juice:spawnSparks(px, py, UI.COLORS.red, 16)
        self.juice:addShake(6.5)
        self:pulseSource(ev.sourceType, ev.sourceId, 1.45)
        self.anim.multPulse = 1.35
        sa.activeEventText = "X" .. formatMultShort(ev.value) .. " Mult"
        delay = 0.50 / speed
    elseif ev.kind == "money" then
        Synth.play("coin", 1.0 + math.min(0.4, sa.pitchStep * 0.03), 0.9)
        self.juice:spawnPopup(px, py - 24, "+$" .. tostring(ev.value), UI.COLORS.gold, 1.15)
        self.juice:spawnSparks(px, py, UI.COLORS.gold, 10)
        self:pulseSource(ev.sourceType, ev.sourceId, 0.9)
        sa.activeEventText = "+$" .. tostring(ev.value)
    elseif ev.kind == "retrigger" then
        Synth.play("card_select", 1.22, 0.85)
        self.juice:spawnPopup(px, py - 26, "Again!", UI.COLORS.orange, 1.1)
        self:pulseSource(ev.sourceType, ev.sourceId, 1.0)
        sa.activeEventText = "Again!"
        delay = 0.28 / speed
    elseif ev.kind == "shatter" then
        Synth.play("shatter", 1.0, 1.0)
        self.juice:addShake(10)
        self.juice:spawnSparks(px, py, UI.COLORS.cyan, 18)
        self.juice:spawnPopup(px, py - 22, "SHATTERED!", UI.COLORS.cyan, 1.18)
        if ev.sourceId then
            sa.shatteredMap[ev.sourceId] = true
        end
        sa.activeEventText = "Glass Shattered!"
        delay = 0.52 / speed
    elseif ev.kind == "balance" then
        Synth.play("xmult_hit", 1.32, 1.0)
        self.juice:addShake(8)
        self.juice:spawnSparks(144, 345, UI.COLORS.purple, 22)
        self.juice:spawnPopup(144, 315, "BALANCE!", UI.COLORS.purple, 1.35)
        self.anim.chipsPulse = 1.3
        self.anim.multPulse = 1.3
        sa.activeEventText = "Plasma Balance!"
        delay = 0.55 / speed
    elseif ev.kind == "debuff" then
        Synth.play("nope", 1.1, 0.75)
        self.juice:spawnPopup(px, py - 20, tostring(ev.label or "Debuffed"), UI.COLORS.muted, 0.95)
        sa.activeEventText = tostring(ev.label or "Debuffed")
        delay = 0.28 / speed
    else -- "info"
        if ev.sourceType ~= "base" then
            self:pulseSource(ev.sourceType, ev.sourceId, 0.7)
            self.juice:spawnPopup(px, py - 22, tostring(ev.label or ""), UI.COLORS.cream, 0.9)
        end
        sa.activeEventText = tostring(ev.label or "")
        delay = (ev.sourceType == "base" and 0.20 or 0.28) / speed
    end

    -- Check live ignition when running Chips * Mult crosses roundTarget!
    local liveEst = math.floor(sa.targetChips * sa.targetMult)
    if not sa.ignitedFlame and sa.baseRoundScore + liveEst >= (st.roundTarget or 1) and (st.roundTarget or 0) > 0 then
        sa.ignitedFlame = true
        Synth.play("flame", 1.0, 0.85)
        self.juice:addShake(5)
    end

    sa.timer = delay
end

function Controller:finishScoringNow()
    local st = self.state
    if not st or st.phase ~= "scoring" then
        self.scoringAnim.active = false
        self.scoringAnim.phase = "idle"
        return
    end
    local ok, outcome = stateMod.finishScoring(st)
    self.scoringAnim.active = false
    self.scoringAnim.phase = "idle"
    self.scoringAnim.activeSourceId = nil
    self.scoringAnim.activeSourceType = nil
    self.anim.played = {}

    if ok then
        self.displayRoundScore = st.roundScore or 0
        self.displayHandScore = 0
        self.displayChips = 0
        self.displayMult = 0
        if outcome == "cashout" then
            Synth.play("level_up", 1.08, 0.95)
            self.juice:spawnSparks(760, 320, UI.COLORS.gold, 26)
            Tutorial.onEvent(self, "cashout_ready")
        elseif outcome == "game_over" then
            Synth.play("gameover", 1.0, 0.95)
        else
            Synth.play("card_deal", 1.0, 0.75)
        end
        self:saveRun()
    end
end

function Controller:fastForwardScoring()
    if not self.scoringAnim.active then return end
    if self.scoringAnim.phase == "events" then
        self:processNextScoringEvent()
    elseif self.scoringAnim.phase == "hold" then
        self:finishScoringNow()
    end
end

function Controller:update(dt)
    dt = clamp(dt or 0, 0, 0.05)
    self.time = self.time + dt
    self.juice:update(dt)

    if self.toast then
        self.toast.timer = self.toast.timer - dt
        if self.toast.timer <= 0 then
            self.toast = nil
        end
    end

    -- Smooth HUD pulses
    self.anim.chipsPulse = math.max(0, self.anim.chipsPulse - dt * 4.5)
    self.anim.multPulse = math.max(0, self.anim.multPulse - dt * 4.5)
    self.anim.handScorePulse = math.max(0, self.anim.handScorePulse - dt * 3.5)
    self.anim.roundScorePulse = math.max(0, self.anim.roundScorePulse - dt * 3.5)
    self.anim.titleBounce = math.sin(self.time * 2.1)

    -- Update spring-damped card/joker transforms
    local function updateAnimMap(map)
        for _, a in pairs(map) do
            a.x = Tween.damp(a.x, a.targetX, 16, dt)
            a.y = Tween.damp(a.y, a.targetY, 16, dt)
            a.rot = Tween.damp(a.rot, a.targetRot, 14, dt)
            a.scale = Tween.damp(a.scale, a.targetScale, 18, dt)
            a.bounce = math.max(0, a.bounce - dt * 5.2)
            a.shake = math.max(0, a.shake - dt * 28.0)
        end
    end
    updateAnimMap(self.anim.cards)
    updateAnimMap(self.anim.jokers)
    updateAnimMap(self.anim.played)

    -- Scoring choreography tick
    local sa = self.scoringAnim
    local st = self.state
    if sa.active and st and st.phase == "scoring" then
        self.displayChips = Tween.damp(self.displayChips, sa.targetChips, 18, dt)
        self.displayMult = Tween.damp(self.displayMult, sa.targetMult, 18, dt)
        local targetHS = sa.phase == "hold" and sa.targetHandScore or math.floor(sa.targetChips * sa.targetMult)
        self.displayHandScore = Tween.damp(self.displayHandScore, targetHS, 18, dt)
        if sa.phase == "hold" then
            self.displayRoundScore = Tween.damp(self.displayRoundScore, sa.baseRoundScore + sa.targetHandScore, 14, dt)
            sa.holdTimer = sa.holdTimer - dt
            if sa.holdTimer <= 0 then
                self:finishScoringNow()
            end
        else
            sa.timer = sa.timer - dt
            if sa.timer <= 0 then
                self:processNextScoringEvent()
            end
        end
    elseif st then
        self.displayRoundScore = Tween.damp(self.displayRoundScore, st.roundScore or 0, 14, dt)
    end

    -- Flame intensity behind Chips × Mult
    local wantFlame = 0
    if st and (st.phase == "playing" or st.phase == "scoring") and (st.roundTarget or 0) > 0 then
        if sa.active and sa.ignitedFlame then
            wantFlame = 1.25
        else
            local preview = self:getPreviewHand()
            if preview and (st.roundScore or 0) + (preview.estimated or 0) >= st.roundTarget then
                wantFlame = 0.95
            end
        end
    end
    self.anim.flameIntensity = Tween.damp(self.anim.flameIntensity, wantFlame, 8, dt)

    -- Update hover detection from hitboxes collected last frame
    Tutorial.update(self, dt)
    self:updateHover()
end

function Controller:clearHitboxes()
    self.hitboxes = {}
end

function Controller:addHitbox(hb)
    if hb and hb.rect then
        self.hitboxes[#self.hitboxes + 1] = hb
    end
end

function Controller:findTopHitbox(x, y)
    local best = nil
    local bestPri = -1e9
    for i = #self.hitboxes, 1, -1 do
        local hb = self.hitboxes[i]
        local pri = hb.priority or 0
        if UI.pointInRect(x, y, hb.rect) then
            if pri > bestPri then
                best = hb
                bestPri = pri
            end
        end
    end
    return best
end

function Controller:updateHover()
    if self.drag.active then
        self.hovered = nil
        return
    end
    local hb = self:findTopHitbox(self.mouseX, self.mouseY)
    self.hovered = hb
    local hid = hb and (hb.kind .. ":" .. tostring(hb.id)) or nil
    if hid ~= self.lastHoveredId then
        if hb and (hb.kind == "hand_card" or hb.kind == "joker" or hb.kind == "consumable") then
            Synth.play("card_hover", 0.96 + (math.sin(self.time * 17) * 0.06), 0.38)
        end
        self.lastHoveredId = hid
    end
end

function Controller:mousemoved(x, y)
    self.mouseX = x
    self.mouseY = y

    if self.drag.kind and self.mouseDown then
        local dx = x - self.drag.startX
        local dy = y - self.drag.startY
        if not self.drag.active and (dx * dx + dy * dy) >= DRAG_THRESHOLD * DRAG_THRESHOLD then
            self.drag.active = true
            self.selectedJokerId = nil
            self.selectedConsId = nil
        end
        self.drag.curX = x
        self.drag.curY = y
        if self.drag.active and self.state then
            self:updateDragReorder()
        end
    end
end

function Controller:updateDragReorder()
    local st = self.state
    if not st then return end
    if self.drag.kind == "hand" then
        local list = st.hand or {}
        if #list <= 1 then return end
        local curIdx = nil
        for i, c in ipairs(list) do
            if c.id == self.drag.id then curIdx = i break end
        end
        if not curIdx then return end
        local targetIdx = curIdx
        for i, c in ipairs(list) do
            if i ~= curIdx then
                local a = self.anim.cards[c.id]
                if a then
                    if i < curIdx and self.mouseX < a.targetX then
                        targetIdx = math.min(targetIdx, i)
                    elseif i > curIdx and self.mouseX > a.targetX then
                        targetIdx = math.max(targetIdx, i)
                    end
                end
            end
        end
        if targetIdx ~= curIdx then
            if stateMod.reorderHand(st, curIdx, targetIdx) then
                self.drag.curIdx = targetIdx
                Synth.play("card_hover", 1.15, 0.55)
            end
        end
    elseif self.drag.kind == "joker" then
        local list = st.jokers or {}
        if #list <= 1 then return end
        local curIdx = nil
        for i, j in ipairs(list) do
            if j.id == self.drag.id then curIdx = i break end
        end
        if not curIdx then return end
        local targetIdx = curIdx
        for i, j in ipairs(list) do
            if i ~= curIdx then
                local a = self.anim.jokers[j.id]
                if a then
                    if i < curIdx and self.mouseX < a.targetX then
                        targetIdx = math.min(targetIdx, i)
                    elseif i > curIdx and self.mouseX > a.targetX then
                        targetIdx = math.max(targetIdx, i)
                    end
                end
            end
        end
        if targetIdx ~= curIdx then
            if stateMod.reorderJoker(st, curIdx, targetIdx) then
                self.drag.curIdx = targetIdx
                Synth.play("card_hover", 1.18, 0.55)
            end
        end
    end
end

function Controller:mousepressed(x, y, button)
    self.mouseX = x
    self.mouseY = y

    -- Right-click quickly deselects all cards in hand or closes selection popups
    if button == 2 then
        self.selectedJokerId = nil
        self.selectedConsId = nil
        if self.state and self.state.selectedCardIds and #self.state.selectedCardIds > 0 then
            self.state.selectedCardIds = {}
            Synth.play("card_deselect", 1.0, 0.7)
        end
        return
    end

    if button ~= 1 then return end
    self.mouseDown = true

    -- Fast-forward scoring animation when clicking during scoring (outside modals/sidebar controls)
    local hb = self:findTopHitbox(x, y)
    if self.screen == "game" and self.state and self.state.phase == "scoring" and not self.modal then
        if not hb or (hb.kind ~= "btn_run_info" and hb.kind ~= "btn_options" and hb.kind ~= "opt_speed" and hb.kind ~= "opt_crt") then
            self:fastForwardScoring()
            return
        end
    end

    if not hb then
        self.selectedJokerId = nil
        self.selectedConsId = nil
        self.seedFocused = false
        return
    end

    -- Handle draggable hand cards & jokers on press
    if hb.kind == "hand_card" and self.state then
        self.drag = {
            kind = "hand",
            id = hb.id,
            startIdx = hb.index,
            curIdx = hb.index,
            startX = x,
            startY = y,
            curX = x,
            curY = y,
            active = false,
        }
        return
    elseif hb.kind == "joker" and self.state then
        self.drag = {
            kind = "joker",
            id = hb.id,
            startIdx = hb.index,
            curIdx = hb.index,
            startX = x,
            startY = y,
            curX = x,
            curY = y,
            active = false,
        }
        return
    end

    self:handleClick(hb)
end

function Controller:mousereleased(x, y, button)
    self.mouseX = x
    self.mouseY = y
    if button ~= 1 then return end
    self.mouseDown = false

    if self.drag.kind then
        local wasDrag = self.drag.active
        local kind = self.drag.kind
        local id = self.drag.id
        self.drag.kind = nil
        self.drag.id = nil
        self.drag.active = false

        if not wasDrag and self.state then
            if kind == "hand" then
                local ok, selected = stateMod.toggleSelectCard(self.state, id)
                if ok then
                    Synth.play(selected and "card_select" or "card_deselect", selected and 1.05 or 0.96, 0.85)
                    local ca = self.anim.cards[id]
                    if ca then ca.bounce = 0.45 end
                    Tutorial.onEvent(self, "select_cards")
                else
                    Synth.play("nope", 1.15, 0.55)
                end
            elseif kind == "joker" then
                if self.selectedJokerId == id then
                    self.selectedJokerId = nil
                    Synth.play("card_deselect", 1.0, 0.65)
                else
                    self.selectedJokerId = id
                    self.selectedConsId = nil
                    Synth.play("card_select", 1.0, 0.7)
                end
            end
        elseif wasDrag then
            self:saveRun()
        end
    end
end

function Controller:buyAndUseShopItem(itemId)
    local st = self.state
    if not st or not st.shop then return end
    local target = nil
    for _, item in ipairs(st.shop.items) do
        if item.id == itemId and not item.sold then
            target = item
            break
        end
    end
    if not target or target.kind ~= "consumable" then
        self:handleClick({ kind = "shop_buy_item", id = itemId })
        return
    end
    local def = data.getConsumableDef(target.consumable.defId)
    if def and (def.minTargets or 0) > 0 then
        -- Needs card targets, so just buy to consumable tray
        local ok, res = stateMod.buyShopItem(st, itemId)
        if ok then
            Synth.play("coin", 1.0, 0.9)
            self:showToast("Bought " .. target.consumable.name .. " — use in a round!", UI.COLORS.purple)
            self:saveRun()
        else
            Synth.play("nope", 1.0, 0.8)
            self:showToast(res or "Cannot buy", UI.COLORS.red)
        end
        return
    end

    local okUse, msgUse, consKind = stateMod.buyAndUseShopItem(st, itemId)
    if okUse then
        if consKind == "planet" then
            Synth.play("level_up", 1.05, 0.9)
            self.juice:spawnSparks(760, 320, UI.COLORS.cyan, 18)
        else
            Synth.play("tarot", 1.0, 0.9)
            self.juice:spawnSparks(760, 320, UI.COLORS.purple, 16)
        end
        self:showToast(msgUse or "Used!", consKind == "planet" and UI.COLORS.cyan or UI.COLORS.purple)
        self:saveRun()
    else
        Synth.play("nope", 1.0, 0.8)
        self:showToast(msgUse or "Cannot buy & use", UI.COLORS.red)
    end
end

function Controller:handleClick(hb)
    local k = hb.kind
    local st = self.state

    -- Track seed focus
    if k ~= "seed_input" then
        self.seedFocused = false
    end

    -- Main Menu actions
    if k == "menu_play" then
        Synth.play("button", 1.05, 0.85)
        self.modal = "deck_select"
    elseif k == "menu_learn" then
        Synth.play("level_up", 1.05, 0.85)
        Tutorial.start(self)
    elseif k == "menu_continue" then
        Synth.play("button", 1.0, 0.85)
        if not self:loadRun() then
            Synth.play("nope", 1.0, 0.8)
            self:showToast("No saved run found", UI.COLORS.red)
        end
    elseif k == "menu_options" then
        Synth.play("button", 1.0, 0.85)
        self.modal = "options"
    elseif k == "menu_quit" then
        Synth.play("button", 0.9, 0.8)
        if love and love.event and love.event.quit then
            love.event.quit()
        end

    elseif k == "tutorial_next" then
        Tutorial.advanceNext(self)
    elseif k == "tutorial_skip" then
        Tutorial.skip(self)
    elseif k == "tutorial_finish" then
        Tutorial.finish(self)

    -- Modal controls
    elseif k == "modal_close" then
        Synth.play("button", 0.95, 0.75)
        self.modal = nil
        self.seedFocused = false
    elseif k == "deck_pick" then
        Synth.play("card_select", 1.05, 0.75)
        self.selectedDeckId = hb.id
    elseif k == "seed_input" then
        Synth.play("button", 1.1, 0.65)
        self.seedFocused = true
    elseif k == "seed_random" then
        Synth.play("card_deal", 1.15, 0.75)
        self.seedInput = rng.generateRandomSeed()
    elseif k == "seed_clear" then
        Synth.play("button", 0.9, 0.65)
        self.seedInput = ""
    elseif k == "start_run" then
        Synth.play("level_up", 1.0, 0.85)
        self:startNewRun(self.selectedDeckId, self.seedInput)
    elseif k == "run_info_tab" then
        Synth.play("button", 1.05, 0.7)
        self.runInfoTab = hb.id

    -- Options modal controls
    elseif k == "opt_res" then
        self.settings.resolution = hb.id
        self:applyDisplaySettings()
        Synth.play("button", 1.08, 0.8)
        self:saveSettings()
    elseif k == "opt_speed" then
        self.settings.speed = hb.id
        Synth.play("button", 0.9 + (hb.id == 4 and 0.35 or (hb.id == 2 and 0.15 or 0)), 0.75)
        self:saveSettings()
    elseif k == "opt_crt" then
        self.settings.crtEnabled = not self.settings.crtEnabled
        Synth.play("button", self.settings.crtEnabled and 1.12 or 0.92, 0.75)
        self:saveSettings()
    elseif k == "opt_hc" then
        self.settings.highContrastSuits = not self.settings.highContrastSuits
        Synth.play("button", self.settings.highContrastSuits and 1.12 or 0.92, 0.75)
        self:saveSettings()
    elseif k == "opt_sfx" then
        self.settings.sfxEnabled = not self.settings.sfxEnabled
        self:applyAudioSettings()
        if self.settings.sfxEnabled then Synth.play("button", 1.1, 0.8) end
        self:saveSettings()
    elseif k == "opt_music" then
        self.settings.musicEnabled = not self.settings.musicEnabled
        self:applyAudioSettings()
        Synth.play("button", 1.0, 0.75)
        self:saveSettings()
    elseif k == "opt_sfx_vol" then
        self.settings.sfxVolume = clamp(self.settings.sfxVolume + hb.id, 0, 1)
        self:applyAudioSettings()
        Synth.play("chip_hit", 1.0, 0.75)
        self:saveSettings()
    elseif k == "opt_music_vol" then
        self.settings.musicVolume = clamp(self.settings.musicVolume + hb.id, 0, 1)
        self:applyAudioSettings()
        Synth.play("button", 1.0, 0.6)
        self:saveSettings()
    elseif k == "opt_new_run" then
        Synth.play("button", 1.0, 0.85)
        self.tutorial = nil
        self.modal = "deck_select"
    elseif k == "opt_learn" then
        Synth.play("level_up", 1.05, 0.85)
        Tutorial.start(self)
    elseif k == "opt_main_menu" then
        Synth.play("button", 0.95, 0.8)
        self:saveRun()
        self.tutorial = nil
        self.modal = nil
        self.screen = "menu"
        self.selectedJokerId = nil
        self.selectedConsId = nil

    -- Sidebar buttons
    elseif k == "btn_run_info" then
        Synth.play("button", 1.05, 0.8)
        self.modal = (self.modal == "run_info") and nil or "run_info"
    elseif k == "btn_options" then
        Synth.play("button", 1.0, 0.8)
        self.modal = (self.modal == "options") and nil or "options"
    elseif k == "btn_deck_view" then
        Synth.play("card_deal", 1.05, 0.75)
        self.modal = (self.modal == "deck_view") and nil or "deck_view"

    -- Trays: Consumable select / Sell / Use
    elseif k == "consumable" and st then
        if self.selectedConsId == hb.id then
            self.selectedConsId = nil
            Synth.play("card_deselect", 1.0, 0.65)
        else
            self.selectedConsId = hb.id
            self.selectedJokerId = nil
            Synth.play("card_select", 1.05, 0.7)
        end
    elseif k == "sell_joker" and st then
        local ok, val = stateMod.sellJoker(st, hb.id)
        if ok then
            Synth.play("coin", 1.05, 0.95)
            self.selectedJokerId = nil
            self.juice:spawnPopup(self.mouseX, self.mouseY - 16, "+$" .. tostring(val), UI.COLORS.gold, 1.1)
            self:saveRun()
        else
            Synth.play("nope", 1.0, 0.8)
        end
    elseif k == "sell_cons" and st then
        local ok, val = stateMod.sellConsumable(st, hb.id)
        if ok then
            Synth.play("coin", 1.05, 0.95)
            self.selectedConsId = nil
            self.juice:spawnPopup(self.mouseX, self.mouseY - 16, "+$" .. tostring(val), UI.COLORS.gold, 1.1)
            self:saveRun()
        else
            Synth.play("nope", 1.0, 0.8)
        end
    elseif k == "use_cons" and st then
        local consKind = nil
        for _, c in ipairs(st.consumables or {}) do
            if c.id == hb.id then consKind = c.kind break end
        end
        local ok, msg = stateMod.useConsumable(st, hb.id)
        if ok then
            self.selectedConsId = nil
            if consKind == "planet" then
                Synth.play("level_up", 1.06, 0.95)
                self.juice:spawnSparks(760, 320, UI.COLORS.cyan, 18)
            else
                Synth.play("tarot", 1.0, 0.95)
                self.juice:spawnSparks(760, 320, UI.COLORS.purple, 16)
            end
            self:showToast(msg or "Used!", consKind == "planet" and UI.COLORS.cyan or UI.COLORS.purple)
            self:saveRun()
        else
            Synth.play("nope", 1.0, 0.8)
            self:showToast(msg or "Cannot use right now", UI.COLORS.red)
        end

    -- Blind Select
    elseif k == "blind_select" and st then
        local ok, err = stateMod.selectBlind(st)
        if ok then
            self.anim.cards = {}
            self.displayRoundScore = 0
            self.selectedJokerId = nil
            self.selectedConsId = nil
            Synth.play("card_deal", 1.0, 0.95)
            Tutorial.onEvent(self, "blind_select")
            self:saveRun()
        else
            Synth.play("nope", 1.0, 0.8)
            self:showToast(err, UI.COLORS.red)
        end
    elseif k == "blind_skip" and st then
        local ok, err = stateMod.skipBlind(st)
        if ok then
            Synth.play("coin", 1.12, 0.85)
            self:showToast(st.lastMessage or "Blind Skipped!", UI.COLORS.gold)
            self:saveRun()
        else
            Synth.play("nope", 1.0, 0.8)
            self:showToast(err, UI.COLORS.red)
        end

    -- Playing actions
    elseif k == "btn_play_hand" and st then
        local ok, res = stateMod.playSelectedHand(st)
        if ok then
            self.selectedJokerId = nil
            self.selectedConsId = nil
            Tutorial.onEvent(self, "play_hand")
            self:startScoringAnim(res)
        else
            Synth.play("nope", 1.0, 0.85)
            self:showToast(res or "Cannot play hand", UI.COLORS.red)
        end
    elseif k == "btn_discard" and st then
        local ok, err = stateMod.discardSelected(st)
        if ok then
            Synth.play("card_deal", 0.82, 0.85)
            Tutorial.onEvent(self, "discard")
            self:saveRun()
        else
            Synth.play("nope", 1.0, 0.85)
            self:showToast(err or "Cannot discard", UI.COLORS.red)
        end
    elseif k == "btn_sort_rank" and st then
        stateMod.sortHand(st, "rank")
        Synth.play("card_hover", 1.2, 0.7)
    elseif k == "btn_sort_suit" and st then
        stateMod.sortHand(st, "suit")
        Synth.play("card_hover", 1.05, 0.7)

    -- Cashout
    elseif k == "btn_cashout" and st then
        local total = st.cashout and st.cashout.total or 0
        local ok, outcome = stateMod.collectCashout(st)
        if ok then
            Synth.play("coin", 1.12, 1.0)
            self.juice:spawnPopup(760, 280, "+$" .. tostring(total), UI.COLORS.gold, 1.4)
            self.juice:spawnSparks(760, 280, UI.COLORS.gold, 22)
            if outcome == "victory" then
                Synth.play("victory", 1.0, 1.0)
            end
            Tutorial.onEvent(self, "cashout_collect")
            self:saveRun()
        end

    -- Shop
    elseif k == "shop_buy_item" and st then
        local ok, res = stateMod.buyShopItem(st, hb.id)
        if ok then
            Synth.play("coin", 1.05, 0.95)
            self.juice:spawnSparks(self.mouseX, self.mouseY, UI.COLORS.gold, 12)
            self:showToast(st.lastMessage or "Bought!", UI.COLORS.green)
            Tutorial.onEvent(self, "buy_joker")
            self:saveRun()
        else
            Synth.play("nope", 1.0, 0.85)
            self:showToast(res or "Cannot buy", UI.COLORS.red)
        end
    elseif k == "shop_buy_use" and st then
        self:buyAndUseShopItem(hb.id)
    elseif k == "shop_buy_voucher" and st then
        local ok, res = stateMod.buyVoucher(st)
        if ok then
            Synth.play("level_up", 1.12, 0.9)
            self.juice:spawnSparks(self.mouseX, self.mouseY, UI.COLORS.gold, 18)
            self:showToast(st.lastMessage or "Redeemed!", UI.COLORS.gold)
            self:saveRun()
        else
            Synth.play("nope", 1.0, 0.85)
            self:showToast(res or "Cannot buy voucher", UI.COLORS.red)
        end
    elseif k == "shop_buy_pack" and st then
        local ok, res = stateMod.buyPack(st, hb.id)
        if ok then
            self.selectedJokerId = nil
            self.selectedConsId = nil
            Synth.play("card_deal", 1.1, 0.95)
            self:saveRun()
        else
            Synth.play("nope", 1.0, 0.85)
            self:showToast(res or "Cannot open pack", UI.COLORS.red)
        end
    elseif k == "shop_reroll" and st then
        local ok, res = stateMod.rerollShop(st)
        if ok then
            Synth.play("card_deal", 1.25, 0.85)
            self:saveRun()
        else
            Synth.play("nope", 1.0, 0.85)
            self:showToast(res or "Cannot reroll", UI.COLORS.red)
        end
    elseif k == "shop_next_round" and st then
        local ok = stateMod.leaveShop(st)
        if ok then
            self.selectedJokerId = nil
            self.selectedConsId = nil
            Synth.play("button", 1.08, 0.85)
            Tutorial.onEvent(self, "leave_shop")
            self:saveRun()
        end

    -- Booster Pack overlay
    elseif k == "pack_pick" and st then
        local optKind = hb.optKind
        local ok, err = stateMod.pickPackOption(st, hb.id)
        if ok then
            if optKind == "consumable" then
                if hb.consKind == "planet" then
                    Synth.play("level_up", 1.08, 0.95)
                    self.juice:spawnSparks(self.mouseX, self.mouseY, UI.COLORS.cyan, 18)
                else
                    Synth.play("tarot", 1.05, 0.95)
                    self.juice:spawnSparks(self.mouseX, self.mouseY, UI.COLORS.purple, 16)
                end
            else
                Synth.play("card_select", 1.1, 0.9)
                self.juice:spawnSparks(self.mouseX, self.mouseY, UI.COLORS.gold, 14)
            end
            self:showToast(st.lastMessage or "Picked!", UI.COLORS.gold)
            self:saveRun()
        else
            Synth.play("nope", 1.0, 0.85)
            self:showToast(err or "Select target cards first!", UI.COLORS.red)
        end
    elseif k == "pack_skip" and st then
        if stateMod.skipPack(st) then
            Synth.play("button", 0.9, 0.75)
            self:saveRun()
        end

    -- Victory / Game Over
    elseif k == "btn_endless" and st then
        if stateMod.continueEndless(st) then
            Synth.play("level_up", 1.15, 0.95)
            self:showToast("ENDLESS MODE!", UI.COLORS.purple)
            self:saveRun()
        end
    elseif k == "btn_new_run" then
        Synth.play("button", 1.05, 0.85)
        self.modal = "deck_select"
    elseif k == "btn_main_menu" then
        Synth.play("button", 0.95, 0.8)
        self.modal = nil
        self.screen = "menu"
        self:checkSavedRun()
    end
end

function Controller:keypressed(key)
    -- Function keys always work
    if key == "f1" then
        local nxt = (self.settings.speed == 1) and 2 or ((self.settings.speed == 2) and 4 or 1)
        self.settings.speed = nxt
        self:saveSettings()
        Synth.play("button", 0.9 + nxt * 0.08, 0.75)
        self:showToast("Speed: " .. tostring(nxt) .. "X", UI.COLORS.orange)
        return
    elseif key == "f2" then
        self.settings.crtEnabled = not self.settings.crtEnabled
        self:saveSettings()
        Synth.play("button", self.settings.crtEnabled and 1.1 or 0.9, 0.75)
        self:showToast("CRT Shader: " .. (self.settings.crtEnabled and "ON" or "OFF"), UI.COLORS.cyan)
        return
    end

    -- Seed text editing when focused
    if self.modal == "deck_select" and self.seedFocused then
        if key == "backspace" then
            if #self.seedInput > 0 then
                self.seedInput = self.seedInput:sub(1, #self.seedInput - 1)
            end
            return
        elseif key == "return" or key == "kpenter" then
            self.seedFocused = false
            self:startNewRun(self.selectedDeckId, self.seedInput)
            return
        elseif key == "escape" then
            self.seedFocused = false
            return
        end
    end

    if key == "escape" then
        if self.modal then
            self.modal = nil
            Synth.play("button", 0.95, 0.7)
        elseif self.screen == "game" then
            self.modal = "options"
            Synth.play("button", 1.0, 0.75)
        end
        return
    end

    if key == "tab" and self.screen == "game" and self.state then
        self.modal = (self.modal == "run_info") and nil or "run_info"
        Synth.play("button", 1.05, 0.75)
        return
    end

    if self.modal then
        return
    end

    local st = self.state
    if self.screen ~= "game" or not st then
        if (key == "return" or key == "space") and self.screen == "menu" then
            self.modal = "deck_select"
            Synth.play("button", 1.05, 0.85)
        end
        return
    end

    if st.phase == "scoring" and (key == "space" or key == "return") then
        self:fastForwardScoring()
        return
    end

    if st.phase == "playing" then
        if key == "space" or key == "return" then
            self:handleClick({ kind = "btn_play_hand" })
        elseif key == "d" then
            self:handleClick({ kind = "btn_discard" })
        elseif key == "r" then
            self:handleClick({ kind = "btn_sort_rank" })
        elseif key == "s" then
            self:handleClick({ kind = "btn_sort_suit" })
        else
            local num = tonumber(key)
            if num and num >= 1 and num <= 9 and st.hand and st.hand[num] then
                local cid = st.hand[num].id
                local ok, sel = stateMod.toggleSelectCard(st, cid)
                if ok then
                    Synth.play(sel and "card_select" or "card_deselect", sel and 1.05 or 0.96, 0.8)
                    local ca = self.anim.cards[cid]
                    if ca then ca.bounce = 0.45 end
                    Tutorial.onEvent(self, "select_cards")
                else
                    Synth.play("nope", 1.15, 0.55)
                end
            end
        end
    elseif st.phase == "blind_select" then
        if key == "space" or key == "return" then
            self:handleClick({ kind = "blind_select" })
        end
    elseif st.phase == "cashout" then
        if key == "space" or key == "return" then
            self:handleClick({ kind = "btn_cashout" })
        end
    elseif st.phase == "shop" and not st.activePack then
        if key == "space" or key == "return" then
            self:handleClick({ kind = "shop_next_round" })
        elseif key == "r" then
            self:handleClick({ kind = "shop_reroll" })
        end
    elseif st.phase == "shop" and st.activePack and st.tempHandActive then
        local num = tonumber(key)
        if num and num >= 1 and num <= 9 and st.hand and st.hand[num] then
            local cid = st.hand[num].id
            local ok, sel = stateMod.toggleSelectCard(st, cid)
            if ok then
                Synth.play(sel and "card_select" or "card_deselect", sel and 1.05 or 0.96, 0.8)
            end
        end
    end
end

function Controller:textinput(text)
    if self.modal == "deck_select" and self.seedFocused and type(text) == "string" then
        local filtered = text:upper():gsub("[^A-Z0-9]", "")
        if filtered ~= "" and #self.seedInput < 8 then
            self.seedInput = (self.seedInput .. filtered):sub(1, 8)
            Synth.play("card_hover", 1.25, 0.45)
        end
    end
end

function Controller:quit()
    self:saveSettings()
    if self.state and self.state.phase ~= "game_over" then
        self:saveRun()
    end
end

return Controller
