-- Headless LÖVE 11.5 Integration & UI Smoke Test Suite
package.path = "./?.lua;./?/init.lua;" .. package.path

local T = require("tests.helpers")
T.reset()

local t0 = os.clock()

-- ===================== 1. BYTECODE CHECK ALL LUA FILES =====================
T.group("Bytecode check")

local function listLuaFiles(dir)
    local out = {}
    local p = io.popen("find " .. dir .. " -name '*.lua' | sort")
    if p then
        for line in p:lines() do
            out[#out + 1] = line
        end
        p:close()
    end
    return out
end

local allFiles = { "conf.lua", "main.lua" }
for _, f in ipairs(listLuaFiles("src")) do
    allFiles[#allFiles + 1] = f
end

for _, path in ipairs(allFiles) do
    T.test("loadfile " .. path, function()
        local chunk, err = loadfile(path)
        T.assert(chunk ~= nil, "Failed to compile " .. path .. ": " .. tostring(err))
    end)
end

-- ===================== 2. LÖVE 11.5 MOCK =====================
local gfxState = {
    pushCount = 0,
    popCount = 0,
    color = { 1, 1, 1, 1 },
    lineWidth = 1,
    shader = nil,
    canvas = nil,
    font = nil,
    winW = 1280,
    winH = 720,
    stencilCalls = 0,
    canvasCreates = 0,
    shaderCreates = 0,
    soundSamplesChecked = 0,
    badSamples = 0,
    quitCalled = false,
}

local fsStore = {}
local mouseState = { x = 640, y = 360, down = false }

local function makeFont(sz)
    sz = sz or 14
    return {
        _size = sz,
        setFilter = function() end,
        getHeight = function() return math.max(8, math.floor(sz * 1.15)) end,
        getWidth = function(_, text)
            return #tostring(text or "") * math.max(5, sz * 0.56)
        end,
        getWrap = function(self, text, wrapLimit)
            local s = tostring(text or "")
            local maxChars = math.max(1, math.floor((wrapLimit or 200) / math.max(5, sz * 0.56)))
            local lines = {}
            local cur = ""
            for word in s:gmatch("%S+") do
                if cur == "" then
                    cur = word
                elseif #cur + 1 + #word <= maxChars then
                    cur = cur .. " " .. word
                else
                    lines[#lines + 1] = cur
                    cur = word
                end
            end
            if cur ~= "" then lines[#lines + 1] = cur end
            if #lines == 0 then lines[1] = "" end
            return wrapLimit, lines
        end,
    }
end

gfxState.font = makeFont(14)

local function makeCanvas(w, h)
    gfxState.canvasCreates = gfxState.canvasCreates + 1
    return {
        _w = w, _h = h,
        getWidth = function(self) return self._w end,
        getHeight = function(self) return self._h end,
        setFilter = function() end,
    }
end

local function makeImage(w, h)
    return {
        _w = w, _h = h,
        getWidth = function(self) return self._w end,
        getHeight = function(self) return self._h end,
        setFilter = function() end,
    }
end

local function makeShader()
    gfxState.shaderCreates = gfxState.shaderCreates + 1
    return {
        hasUniform = function() return true end,
        send = function() end,
    }
end

local function makeSource()
    local playing = false
    return {
        _loop = false,
        _vol = 1,
        _pitch = 1,
        setLooping = function(self, b) self._loop = b end,
        setVolume = function(self, v) self._vol = v end,
        setPitch = function(self, p) self._pitch = p end,
        seek = function() end,
        play = function() playing = true end,
        pause = function() playing = false end,
        stop = function() playing = false end,
        isPlaying = function() return playing end,
    }
end

local function makeSoundData(samples, rate, bits, channels)
    local sd = {
        _samples = samples,
        _rate = rate,
        _bits = bits,
        _channels = channels,
        setSample = function(_, idx, val)
            gfxState.soundSamplesChecked = gfxState.soundSamplesChecked + 1
            if type(val) ~= "number" or val ~= val or val < -1.0 or val > 1.0 then
                gfxState.badSamples = gfxState.badSamples + 1
            end
        end,
        getSampleCount = function(self) return self._samples end,
    }
    return sd
end

local function noop() end

love = {
    graphics = {
        setDefaultFilter = noop,
        setBackgroundColor = noop,
        getDimensions = function() return gfxState.winW, gfxState.winH end,
        getWidth = function() return gfxState.winW end,
        getHeight = function() return gfxState.winH end,
        newCanvas = makeCanvas,
        setCanvas = function(cv) gfxState.canvas = cv end,
        clear = noop,
        newShader = makeShader,
        setShader = function(sh) gfxState.shader = sh end,
        getShader = function() return gfxState.shader end,
        newFont = makeFont,
        setFont = function(f) gfxState.font = f end,
        getFont = function() return gfxState.font end,
        newImage = function(data)
            if type(data) == "table" and data._w then
                return makeImage(data._w, data._h)
            end
            return makeImage(1, 1)
        end,
        push = function() gfxState.pushCount = gfxState.pushCount + 1 end,
        pop = function()
            gfxState.popCount = gfxState.popCount + 1
            assert(gfxState.popCount <= gfxState.pushCount, "Unbalanced love.graphics.pop()!")
        end,
        translate = noop,
        rotate = noop,
        scale = noop,
        setColor = function(r, g, b, a)
            if type(r) == "table" then
                gfxState.color = { r[1] or 1, r[2] or 1, r[3] or 1, r[4] or 1 }
            else
                gfxState.color = { r or 1, g or 1, b or 1, a or 1 }
            end
        end,
        getColor = function()
            return gfxState.color[1], gfxState.color[2], gfxState.color[3], gfxState.color[4]
        end,
        setLineWidth = function(w) gfxState.lineWidth = w or 1 end,
        getLineWidth = function() return gfxState.lineWidth end,
        rectangle = noop,
        circle = noop,
        ellipse = noop,
        arc = noop,
        polygon = noop,
        line = noop,
        print = noop,
        draw = noop,
        stencil = function(fn)
            gfxState.stencilCalls = gfxState.stencilCalls + 1
            if type(fn) == "function" then fn() end
        end,
        setStencilTest = noop,
    },
    image = {
        newImageData = function(w, h)
            return {
                _w = w, _h = h,
                setPixel = noop,
            }
        end,
    },
    sound = {
        newSoundData = makeSoundData,
    },
    audio = {
        newSource = function() return makeSource() end,
    },
    filesystem = {
        getInfo = function(name)
            if fsStore[name] ~= nil then return { type = "file", size = #fsStore[name] } end
            return nil
        end,
        exists = function(name) return fsStore[name] ~= nil end,
        read = function(name) return fsStore[name] end,
        write = function(name, content)
            fsStore[name] = tostring(content)
            return true
        end,
        remove = function(name)
            fsStore[name] = nil
            return true
        end,
    },
    keyboard = {
        setKeyRepeat = noop,
    },
    mouse = {
        getPosition = function() return mouseState.x, mouseState.y end,
        isDown = function(b) return b == 1 and mouseState.down end,
    },
    event = {
        quit = function() gfxState.quitCalled = true end,
    },
}

-- ===================== 3. LOAD & HOOK CONTROLLER =====================
local Controller = require("src.game.controller")
local origNew = Controller.new
local liveApp = nil
Controller.new = function(...)
    liveApp = origNew(...)
    return liveApp
end

require("conf")
local confTable = { window = {} }
love.conf(confTable)
require("main")

local function frame(dt)
    dt = dt or (1 / 60)
    love.update(dt)
    love.draw()
    T.eq(gfxState.pushCount, gfxState.popCount,
        "Unbalanced push/pop after love.draw(): push=" .. gfxState.pushCount .. " pop=" .. gfxState.popCount)
end

-- Convert virtual (1280x720) coordinates to window coordinates (matches updateViewport in main.lua)
local function toWindow(vx, vy)
    local sx = gfxState.winW / Controller.VIRTUAL_W
    local sy = gfxState.winH / Controller.VIRTUAL_H
    local scale = math.min(sx, sy)
    local offX = (gfxState.winW - Controller.VIRTUAL_W * scale) * 0.5
    local offY = (gfxState.winH - Controller.VIRTUAL_H * scale) * 0.5
    return offX + vx * scale, offY + vy * scale
end

local function findHitbox(kind, id)
    for i = #liveApp.hitboxes, 1, -1 do
        local hb = liveApp.hitboxes[i]
        if hb.kind == kind and (id == nil or hb.id == id) then
            return hb
        end
    end
    return nil
end

local function hitboxCenter(hb)
    return hb.rect.x + hb.rect.w * 0.5, hb.rect.y + hb.rect.h * 0.5
end

local function clickVirtual(vx, vy, button)
    button = button or 1
    local wx, wy = toWindow(vx, vy)
    mouseState.x, mouseState.y = wx, wy
    love.mousemoved(wx, wy)
    mouseState.down = (button == 1)
    love.mousepressed(wx, wy, button)
    love.mousereleased(wx, wy, button)
    mouseState.down = false
    frame()
end

local function clickHitbox(kind, id)
    local hb = findHitbox(kind, id)
    T.assert(hb ~= nil, "Hitbox not found: " .. tostring(kind) .. (id and (":" .. tostring(id)) or ""))
    local cx, cy = hitboxCenter(hb)
    clickVirtual(cx, cy, 1)
    return hb
end

-- ===================== 4. FULL UI FLOW SMOKE TESTS =====================
T.group("Headless LÖVE 11.5 UI Smoke")

T.test("boot, resize(1600,900), audio sample bounds, and initial menu draw", function()
    love.load()
    T.assert(liveApp ~= nil, "Controller instance not captured")
    T.assert(gfxState.soundSamplesChecked > 10000, "expected synth audio generation")
    T.eq(gfxState.badSamples, 0, "Synth generated out-of-range or NaN audio samples!")
    T.assert(gfxState.shaderCreates >= 4, "expected 4 shaders created")
    T.assert(gfxState.canvasCreates >= 1, "expected offscreen canvas created")

    gfxState.winW, gfxState.winH = 1600, 900
    love.resize(1600, 900)
    frame()
    frame()
    T.eq(liveApp.screen, "menu")
    T.assert(gfxState.stencilCalls > 0, "expected card stencil callbacks to be executed")
end)

T.test("Main Menu -> Options modal (speed, CRT, HC, SFX, music) -> close", function()
    clickHitbox("menu_options")
    T.eq(liveApp.modal, "options")

    local prevCRT = liveApp.settings.crtEnabled
    local prevHC = liveApp.settings.highContrastSuits
    local prevSFX = liveApp.settings.sfxEnabled
    local prevMusic = liveApp.settings.musicEnabled

    clickHitbox("opt_res", "720p")
    T.eq(liveApp.settings.resolution, "720p")
    clickHitbox("opt_res", "1080p")
    T.eq(liveApp.settings.resolution, "1080p")
    clickHitbox("opt_speed", 2)
    T.eq(liveApp.settings.speed, 2)
    clickHitbox("opt_speed", 4)
    T.eq(liveApp.settings.speed, 4)
    clickHitbox("opt_crt")
    T.eq(liveApp.settings.crtEnabled, not prevCRT)
    clickHitbox("opt_hc")
    T.eq(liveApp.settings.highContrastSuits, not prevHC)
    clickHitbox("opt_sfx")
    T.eq(liveApp.settings.sfxEnabled, not prevSFX)
    clickHitbox("opt_sfx")
    T.eq(liveApp.settings.sfxEnabled, prevSFX)
    clickHitbox("opt_music")
    T.eq(liveApp.settings.musicEnabled, not prevMusic)
    clickHitbox("opt_music")
    T.eq(liveApp.settings.musicEnabled, prevMusic)
    clickHitbox("modal_close")
    T.eq(liveApp.modal, nil)
end)

T.test("Deck Select modal (pick deck, type seed, randomize, Start Run)", function()
    clickHitbox("menu_play")
    T.eq(liveApp.modal, "deck_select")

    clickHitbox("deck_pick", "plasma")
    T.eq(liveApp.selectedDeckId, "plasma")

    clickHitbox("seed_input")
    love.textinput("ab12")
    frame()
    T.eq(liveApp.seedInput, "AB12")

    clickHitbox("seed_random")
    T.eq(#liveApp.seedInput, 8)
    local randSeed = liveApp.seedInput

    clickHitbox("start_run")
    T.eq(liveApp.screen, "game")
    T.eq(liveApp.modal, nil)
    T.eq(liveApp.state.deckId, "plasma")
    T.eq(liveApp.state.seed, randSeed)
    T.eq(liveApp.state.phase, "blind_select")
end)

T.test("Blind Select -> Skip Blind -> Select Blind", function()
    local prevKind = liveApp.state.currentBlindKind
    clickHitbox("blind_skip", prevKind)
    T.neq(liveApp.state.currentBlindKind, prevKind)
    T.eq(liveApp.state.stats.blindsSkipped, 1)

    clickHitbox("blind_select", liveApp.state.currentBlindKind)
    T.eq(liveApp.state.phase, "playing")
    T.eq(#liveApp.state.hand, 8)
end)

T.test("Playing: mouse click + keys 1-5, sort R/S, drag hand & jokers, discard, Run Info (both tabs), Deck View", function()
    local stateMod = require("src.engine.state")
    -- Add 2 jokers so we can test drag-to-reorder jokers too
    liveApp.state.jokers = {
        stateMod.makeJoker(liveApp.state, "joker"),
        stateMod.makeJoker(liveApp.state, "abstract_joker"),
    }
    -- Warm up card/joker animation positions across a few frames
    for _ = 1, 20 do frame(0.05) end

    -- Click first hand card to select
    local firstCardId = liveApp.state.hand[1].id
    clickHitbox("hand_card", firstCardId)
    T.eq(#liveApp.state.selectedCardIds, 1)

    -- Toggle off via mouse, then select via keys 1-5
    clickHitbox("hand_card", firstCardId)
    T.eq(#liveApp.state.selectedCardIds, 0)
    for k = 1, 5 do
        love.keypressed(tostring(k))
        frame()
    end
    T.eq(#liveApp.state.selectedCardIds, 5)

    -- Right-click deselects
    clickVirtual(640, 360, 2)
    T.eq(#liveApp.state.selectedCardIds, 0)

    -- Sort Rank / Suit via keyboard
    love.keypressed("s")
    frame()
    T.eq(liveApp.state.sortMode, "suit")
    love.keypressed("r")
    frame()
    T.eq(liveApp.state.sortMode, "rank")

    -- Drag-to-reorder hand card 1 across card 3
    for _ = 1, 20 do frame(0.05) end
    local h1 = findHitbox("hand_card", liveApp.state.hand[1].id)
    local h3 = findHitbox("hand_card", liveApp.state.hand[3].id)
    local movedCardId = liveApp.state.hand[1].id
    local sx, sy = toWindow(hitboxCenter(h1))
    local ex, ey = toWindow(hitboxCenter(h3))
    mouseState.x, mouseState.y, mouseState.down = sx, sy, true
    love.mousemoved(sx, sy)
    love.mousepressed(sx, sy, 1)
    love.mousemoved((sx + ex) * 0.5, sy)
    frame()
    love.mousemoved(ex + 25, ey)
    frame()
    love.mousereleased(ex + 25, ey, 1)
    mouseState.down = false
    frame()
    T.neq(liveApp.state.hand[1].id, movedCardId, "dragging hand card should reorder hand")

    -- Drag-to-reorder joker 1 across joker 2
    local j1 = findHitbox("joker", liveApp.state.jokers[1].id)
    local j2 = findHitbox("joker", liveApp.state.jokers[2].id)
    local movedJokerId = liveApp.state.jokers[1].id
    local jsx, jsy = toWindow(hitboxCenter(j1))
    local jex, jey = toWindow(hitboxCenter(j2))
    mouseState.x, mouseState.y, mouseState.down = jsx, jsy, true
    love.mousemoved(jsx, jsy)
    love.mousepressed(jsx, jsy, 1)
    love.mousemoved(jex + 30, jey)
    frame()
    love.mousereleased(jex + 30, jey, 1)
    mouseState.down = false
    frame()
    T.neq(liveApp.state.jokers[1].id, movedJokerId, "dragging joker should reorder jokers")

    -- Run Info modal (both tabs)
    clickHitbox("btn_run_info")
    T.eq(liveApp.modal, "run_info")
    clickHitbox("run_info_tab", "blinds")
    T.eq(liveApp.runInfoTab, "blinds")
    clickHitbox("run_info_tab", "hands")
    T.eq(liveApp.runInfoTab, "hands")
    clickHitbox("modal_close")
    T.eq(liveApp.modal, nil)

    -- Deck View modal
    clickHitbox("btn_deck_view")
    T.eq(liveApp.modal, "deck_view")
    clickHitbox("modal_close")
    T.eq(liveApp.modal, nil)

    -- Discard via D key
    love.keypressed("1")
    frame()
    local prevDisc = liveApp.state.discardsLeft
    love.keypressed("d")
    frame()
    T.eq(liveApp.state.discardsLeft, prevDisc - 1)
end)

T.test("Scoring animation, sidebar speed/CRT clicks during scoring, fast-forward, and Cashout", function()
    local stateMod = require("src.engine.state")
    -- Ensure plenty of score so this hand beats the blind
    liveApp.state.jokers = { stateMod.makeJoker(liveApp.state, "cavendish") }
    liveApp.state.roundTarget = 10
    love.keypressed("1")
    love.keypressed("2")
    frame()
    love.keypressed(" ") -- space plays hand (wait: check "space" key name!)
    if liveApp.state.phase == "playing" then
        love.keypressed("space")
    end
    frame()
    T.eq(liveApp.state.phase, "scoring")

    -- Click sidebar speed & CRT while scoring (must NOT fast-forward away prematurely)
    local prevSpd = liveApp.settings.speed
    clickHitbox("opt_speed")
    T.neq(liveApp.settings.speed, prevSpd)
    local prevCrt = liveApp.settings.crtEnabled
    clickHitbox("opt_crt")
    T.eq(liveApp.settings.crtEnabled, not prevCrt)

    -- Advance animation a bit, then fast-forward to cashout
    for _ = 1, 6 do frame(0.05) end
    local guard = 0
    while liveApp.state.phase == "scoring" and guard < 40 do
        love.keypressed("space")
        frame(0.05)
        guard = guard + 1
    end
    T.eq(liveApp.state.phase, "cashout")
    clickHitbox("btn_cashout")
    T.eq(liveApp.state.phase, "shop")
end)

T.test("Shop: hover, buy, buy&use with full tray, voucher, reroll, Arcana Pack hand_card priority, skip, leave", function()
    local stateMod = require("src.engine.state")
    local data = require("src.engine.data")
    local st = liveApp.state
    st.money = 200
    st.consumables = {
        stateMod.makeConsumable(st, "the_empress"),
        stateMod.makeConsumable(st, "the_sun"),
    }
    -- Put a joker, a planet (buy&use), a voucher, and an Arcana Pack in shop
    st.shop.items = {
        { id = "si_j_smoke", kind = "joker", joker = stateMod.makeJoker(st, "bull"), cost = 6, sold = false },
        { id = "si_p_smoke", kind = "consumable", consumable = stateMod.makeConsumable(st, "jupiter"), cost = 3, sold = false },
    }
    st.shop.packs = {
        { id = "pk_arc_smoke", defId = "arcana_normal", name = "Arcana Pack", kind = "arcana", choices = 3, picks = 1, cost = 4, sold = false },
    }
    frame()

    -- Hover over shop item, voucher, pack
    local hItem = findHitbox("shop_item_card", "si_j_smoke")
    T.assert(hItem ~= nil)
    local hwx, hwy = toWindow(hitboxCenter(hItem))
    mouseState.x, mouseState.y = hwx, hwy
    love.mousemoved(hwx, hwy)
    frame()

    if st.shop.voucher and not st.shop.voucher.sold then
        local hV = findHitbox("shop_voucher")
        T.assert(hV ~= nil)
        local vwx, vwy = toWindow(hitboxCenter(hV))
        mouseState.x, mouseState.y = vwx, vwy
        love.mousemoved(vwx, vwy)
        frame()
    end

    local hPk = findHitbox("shop_pack_card", "pk_arc_smoke")
    T.assert(hPk ~= nil)
    local pwx, pwy = toWindow(hitboxCenter(hPk))
    mouseState.x, mouseState.y = pwx, pwy
    love.mousemoved(pwx, pwy)
    frame()

    -- Buy joker
    local prevJ = #st.jokers
    clickHitbox("shop_buy_item", "si_j_smoke")
    T.eq(#st.jokers, prevJ + 1)

    -- Buy & Use planet when consumable tray is FULL
    local prevFlushLv = st.handLevels.flush.level
    clickHitbox("shop_buy_use", "si_p_smoke")
    T.eq(st.handLevels.flush.level, prevFlushLv + 1)

    -- Buy voucher if available
    if st.shop.voucher and not st.shop.voucher.sold then
        clickHitbox("shop_buy_voucher")
        T.eq(st.shop.voucher.sold, true)
    end

    -- Reroll
    local preReroll = st.shop.rerollCost
    clickHitbox("shop_reroll")
    T.assert(st.shop.rerollCost > preReroll)

    -- Open Arcana Pack and EXPLICITLY verify clicking a drawn hand card hits `hand_card`, NOT a shop item behind it!
    clickHitbox("shop_buy_pack", "pk_arc_smoke")
    T.assert(st.activePack ~= nil and st.tempHandActive == true)
    -- Let hand cards animate into position
    for _ = 1, 30 do frame(0.05) end

    local hc = findHitbox("hand_card", st.hand[1].id)
    T.assert(hc ~= nil, "hand_card hitbox missing inside Arcana Pack")
    local hcx, hcy = hitboxCenter(hc)
    local topHb = liveApp:findTopHitbox(hcx, hcy)
    T.assert(topHb ~= nil, "no top hitbox at hand card position inside Arcana Pack")
    T.eq(topHb.kind, "hand_card", "Arcana Pack hand card must outrank shop items/packs behind overlay!")

    -- Select that card via mouse click
    clickVirtual(hcx, hcy, 1)
    T.eq(#st.selectedCardIds, 1)

    -- Skip pack & leave shop
    clickHitbox("pack_skip")
    T.eq(st.activePack, nil)
    clickHitbox("shop_next_round")
    T.eq(st.phase, "blind_select")
end)

T.test("Victory screen -> Continue Endless, and Game Over screen -> New Run", function()
    local st = liveApp.state
    st.phase = "victory"
    st.ante = 8
    st.endlessMode = false
    frame()
    clickHitbox("btn_endless")
    T.eq(st.endlessMode, true)
    T.eq(st.ante, 9)
    T.eq(st.phase, "shop")

    st.phase = "game_over"
    frame()
    clickHitbox("btn_new_run")
    T.eq(liveApp.modal, "deck_select")
    clickHitbox("modal_close")
    frame()
end)

T.test("Mythic Trials Learning Path (all 5 mentors / 11 steps) & Mythic Guide tab", function()
    local Tutorial = require("src.game.tutorial")

    -- Return to main menu to verify LEARN button
    liveApp.screen = "menu"
    liveApp.modal = nil
    liveApp.settings.tutorialCompleted = false
    frame()

    -- Verify every creature draws cleanly across normal and blinking times
    for _, cid in ipairs(Tutorial.CREATURE_ORDER) do
        Tutorial.drawCreature(cid, 120, 120, 72, 0.25)
        Tutorial.drawCreature(cid, 120, 120, 72, 3.70)
    end
    T.eq(gfxState.pushCount, gfxState.popCount, "Unbalanced push/pop in Tutorial.drawCreature")

    -- 1. Click LEARN on Main Menu -> Trial 1 Step 1 (Jimbo)
    clickHitbox("menu_learn")
    T.eq(liveApp.screen, "game")
    T.eq(liveApp.state.seed, "MYTHIC01")
    T.eq(liveApp.state.money, 12)
    T.assert(liveApp.tutorial ~= nil and liveApp.tutorial.active)
    T.eq(liveApp.tutorial.stepIndex, 1)
    T.eq(Tutorial.getCurrentStep(liveApp).id, "welcome_blind")

    -- 2. Select Small Blind directly through tutorial overlay -> Step 2
    clickHitbox("blind_select", "small")
    T.eq(liveApp.state.phase, "playing")
    T.eq(liveApp.tutorial.stepIndex, 2)
    T.eq(Tutorial.getCurrentStep(liveApp).id, "explain_select")

    -- Let hand cards animate into place
    for _ = 1, 20 do frame(0.05) end

    -- 3. Select 2 hand cards -> Step 3
    clickHitbox("hand_card", liveApp.state.hand[1].id)
    T.eq(liveApp.tutorial.stepIndex, 2)
    clickHitbox("hand_card", liveApp.state.hand[2].id)
    T.eq(liveApp.tutorial.stepIndex, 3)
    T.eq(Tutorial.getCurrentStep(liveApp).id, "explain_score")

    -- 4. Play hand (keep target high so Sora's discard step plays out) -> Step 4
    liveApp.state.roundTarget = 99999
    clickHitbox("btn_play_hand")
    T.eq(liveApp.tutorial.stepIndex, 4)
    T.eq(Tutorial.getCurrentStep(liveApp).id, "kitsune_discard")
    local guard = 0
    while liveApp.state.phase == "scoring" and guard < 40 do
        love.keypressed("space")
        frame(0.05)
        guard = guard + 1
    end
    T.eq(liveApp.state.phase, "playing")
    T.eq(liveApp.tutorial.stepIndex, 4)

    -- 5. Select card & Discard -> Step 5
    for _ = 1, 20 do frame(0.05) end
    clickHitbox("hand_card", liveApp.state.hand[1].id)
    clickHitbox("btn_discard")
    T.eq(liveApp.tutorial.stepIndex, 5)
    T.eq(Tutorial.getCurrentStep(liveApp).id, "kitsune_finish")

    -- 6. Beat the blind -> Step 6 (Bramble Cashout)
    liveApp.state.roundTarget = 10
    for _ = 1, 15 do frame(0.05) end
    clickHitbox("hand_card", liveApp.state.hand[1].id)
    clickHitbox("hand_card", liveApp.state.hand[2].id)
    clickHitbox("btn_play_hand")
    guard = 0
    while liveApp.state.phase == "scoring" and guard < 40 do
        love.keypressed("space")
        frame(0.05)
        guard = guard + 1
    end
    T.eq(liveApp.state.phase, "cashout")
    T.eq(liveApp.tutorial.stepIndex, 6)
    T.eq(Tutorial.getCurrentStep(liveApp).id, "dragon_cashout")

    -- 7. Click CASH OUT -> Step 7 (Vesper Shop)
    clickHitbox("btn_cashout")
    T.eq(liveApp.state.phase, "shop")
    T.eq(liveApp.tutorial.stepIndex, 7)
    T.eq(Tutorial.getCurrentStep(liveApp).id, "owl_shop")

    -- Verify curated tutorial shop has affordable +Mult & ×Mult Jokers
    local jollyItem, duoItem
    for _, it in ipairs(liveApp.state.shop.items) do
        if it.id == "si_tut_jolly" then jollyItem = it end
        if it.id == "si_tut_duo" then duoItem = it end
    end
    T.assert(jollyItem ~= nil and jollyItem.cost == 3, "tutorial shop missing affordable Jolly Joker")
    T.assert(duoItem ~= nil and duoItem.cost == 4, "tutorial shop missing discounted The Duo")

    -- 8. Buy Jolly Joker -> Step 8 (Order of Power) + bonus gift Joker granted!
    clickHitbox("shop_buy_item", "si_tut_jolly")
    T.eq(liveApp.tutorial.stepIndex, 8)
    T.eq(Tutorial.getCurrentStep(liveApp).id, "owl_order")
    T.eq(#liveApp.state.jokers, 2, "expected gift Joker so player sees 2 Jokers side-by-side")
    T.eq(liveApp.state.jokers[1].defId, "jolly_joker")
    T.eq(liveApp.state.jokers[2].defId, "the_duo")

    -- 9. Click NEXT -> Step 9 (Leave Shop)
    clickHitbox("tutorial_next")
    T.eq(liveApp.tutorial.stepIndex, 9)
    T.eq(Tutorial.getCurrentStep(liveApp).id, "owl_leave")

    -- 10. Click Next Round -> Step 10 (Kronos Boss & Skip Tags)
    clickHitbox("shop_next_round")
    T.eq(liveApp.state.phase, "blind_select")
    T.eq(liveApp.tutorial.stepIndex, 10)
    T.eq(Tutorial.getCurrentStep(liveApp).id, "sphinx_mastery")

    -- 11. Click NEXT -> Step 11 (Graduation) -> Click ONWARD!
    clickHitbox("tutorial_next")
    T.eq(liveApp.tutorial.stepIndex, 11)
    T.eq(Tutorial.getCurrentStep(liveApp).id, "graduate")
    clickHitbox("tutorial_finish")
    T.eq(liveApp.tutorial, nil)
    T.eq(liveApp.settings.tutorialCompleted, true)
    T.eq(#liveApp.state.jokers, 2, "player keeps starter Jokers after graduating")

    -- Verify Mythic Guide tab in Run Info modal renders cleanly with balanced push/pop
    clickHitbox("btn_run_info")
    T.eq(liveApp.modal, "run_info")
    clickHitbox("run_info_tab", "guide")
    T.eq(liveApp.runInfoTab, "guide")
    for _ = 1, 5 do frame(0.05) end
    clickHitbox("modal_close")
    T.eq(liveApp.modal, nil)

    -- Bonus: verify beating blind on hand 1 auto-skips Trial 2 straight to Trial 3, and SKIP PATH works
    liveApp.screen = "menu"
    frame()
    clickHitbox("menu_learn")
    clickHitbox("blind_select", "small")
    for _ = 1, 15 do frame(0.05) end
    liveApp.state.roundTarget = 10
    clickHitbox("hand_card", liveApp.state.hand[1].id)
    clickHitbox("hand_card", liveApp.state.hand[2].id)
    clickHitbox("btn_play_hand")
    guard = 0
    while liveApp.state.phase == "scoring" and guard < 40 do
        love.keypressed("space")
        frame(0.05)
        guard = guard + 1
    end
    T.eq(liveApp.tutorial.stepIndex, 6, "beating blind on hand 1 should skip Trial 2 to Trial 3 cashout")
    clickHitbox("tutorial_skip")
    T.eq(liveApp.tutorial, nil)

    -- Regression: UTF-8 safe typewriter prefix never splits multi-byte characters (e.g. — or ×)
    local function isValidUTF8(s)
        local i, n = 1, #s
        while i <= n do
            local b = s:byte(i)
            if b < 0x80 then
                i = i + 1
            elseif b >= 0xC2 and b < 0xE0 then
                if i + 1 > n then return false end
                local b2 = s:byte(i + 1)
                if b2 < 0x80 or b2 >= 0xC0 then return false end
                i = i + 2
            elseif b >= 0xE0 and b < 0xF0 then
                if i + 2 > n then return false end
                local b2, b3 = s:byte(i + 1), s:byte(i + 2)
                if b2 < 0x80 or b2 >= 0xC0 or b3 < 0x80 or b3 >= 0xC0 then return false end
                i = i + 3
            elseif b >= 0xF0 and b <= 0xF4 then
                if i + 3 > n then return false end
                local b2, b3, b4 = s:byte(i + 1), s:byte(i + 2), s:byte(i + 3)
                if b2 < 0x80 or b2 >= 0xC0 or b3 < 0x80 or b3 >= 0xC0 or b4 < 0x80 or b4 >= 0xC0 then return false end
                i = i + 4
            else
                return false
            end
        end
        return true
    end
    for _, step in ipairs(Tutorial.STEPS) do
        for k = 0, #step.text + 2 do
            local pref = Tutorial.utf8Prefix(step.text, k)
            T.assert(isValidUTF8(pref), "Invalid UTF-8 prefix at step=" .. step.id .. " k=" .. tostring(k))
        end
    end
end)

T.test("love.quit cleans up safely", function()
    love.quit()
    T.assert(fsStore["save_settings.lua"] ~= nil)
end)

local elapsed = os.clock() - t0
local ok = T.summary("LOVE SMOKE TESTS", elapsed)
if not ok then
    os.exit(1)
end
