-- Deterministic pure-Lua 5.1 / LuaJIT 2.1 seeded PRNG (no Lua 5.3 bitwise operators)
local rng = {}

local MOD = 4294967296 -- 2^32

-- Exact 32-bit unsigned multiplication avoiding double precision overflow (> 2^53)
local function mul32(a, b)
    a = a % MOD
    b = b % MOD
    local aLo = a % 65536
    local aHi = math.floor(a / 65536)
    local bLo = b % 65536
    local bHi = math.floor(b / 65536)
    return (aLo * bLo + ((aHi * bLo + aLo * bHi) % 65536) * 65536) % MOD
end

-- Pure-Lua 32-bit XOR (works identically across Lua 5.1, LuaJIT, 5.2+)
local XOR_NIBBLE = {
    [0] = { 0,1,2,3,4,5,6,7,8,9,10,11,12,13,14,15 },
    [1] = { 1,0,3,2,5,4,7,6,9,8,11,10,13,12,15,14 },
    [2] = { 2,3,0,1,6,7,4,5,10,11,8,9,14,15,12,13 },
    [3] = { 3,2,1,0,7,6,5,4,11,10,9,8,15,14,13,12 },
    [4] = { 4,5,6,7,0,1,2,3,12,13,14,15,8,9,10,11 },
    [5] = { 5,4,7,6,1,0,3,2,13,12,15,14,9,8,11,10 },
    [6] = { 6,7,4,5,2,3,0,1,14,15,12,13,10,11,8,9 },
    [7] = { 7,6,5,4,3,2,1,0,15,14,13,12,11,10,9,8 },
    [8] = { 8,9,10,11,12,13,14,15,0,1,2,3,4,5,6,7 },
    [9] = { 9,8,11,10,13,12,15,14,1,0,3,2,5,4,7,6 },
    [10] = { 10,11,8,9,14,15,12,13,2,3,0,1,6,7,4,5 },
    [11] = { 11,10,9,8,15,14,13,12,3,2,1,0,7,6,5,4 },
    [12] = { 12,13,14,15,8,9,10,11,4,5,6,7,0,1,2,3 },
    [13] = { 13,12,15,14,9,8,11,10,5,4,7,6,1,0,3,2 },
    [14] = { 14,15,12,13,10,11,8,9,6,7,4,5,2,3,0,1 },
    [15] = { 15,14,13,12,11,10,9,8,7,6,5,4,3,2,1,0 },
}

local function bxor32(a, b)
    a = a % MOD
    b = b % MOD
    local res = 0
    local mult = 1
    for _ = 1, 8 do
        local na = a % 16
        local nb = b % 16
        res = res + XOR_NIBBLE[na][nb + 1] * mult
        a = math.floor(a / 16)
        b = math.floor(b / 16)
        mult = mult * 16
    end
    return res
end

local function rshift(a, bits)
    return math.floor((a % MOD) / (2 ^ bits))
end

-- Mulberry32 step (returns uint32 output, next uint32 state)
local function mulberry32(state)
    local nextState = (math.floor(state or 1) + 0x6D2B79F5) % MOD
    if nextState == 0 then
        nextState = 0x6D2B79F5
    end
    local t = nextState
    t = mul32(bxor32(t, rshift(t, 15)), (t % 2 == 0) and (t + 1) or t)
    local t2 = mul32(bxor32(t, rshift(t, 7)), (t % 64) + (t - (t % 64)) + ((math.floor(t / 64) % 2 == 0) and 64 or 0))
    t = bxor32(t, (t + t2) % MOD)
    t = bxor32(t, rshift(t, 14))
    return t % MOD, nextState
end

-- FNV-1a 32-bit hash returning a positive 32-bit integer state
function rng.hashSeed(seedStr)
    local s = tostring(seedStr or "BALATRO")
    local h = 2166136261
    for i = 1, #s do
        h = bxor32(h, string.byte(s, i))
        h = mul32(h, 16777619)
    end
    h = h % MOD
    if h <= 0 then
        h = 1
    end
    return h
end

local ALPHABET = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
local seedCounter = 0

function rng.generateRandomSeed()
    seedCounter = seedCounter + 1
    local t = math.floor((os.time() or 0) * 1000 + (os.clock() or 0) * 100000) % MOD
    local addrStr = tostring({})
    local entropy = rng.hashSeed(addrStr .. ":" .. tostring(t) .. ":" .. tostring(seedCounter))
    local chars = {}
    local st = entropy
    for i = 1, 8 do
        local idx
        idx, st = rng.randomInt(st, 1, #ALPHABET)
        chars[i] = string.sub(ALPHABET, idx, idx)
    end
    return table.concat(chars)
end

-- Returns float in [0, 1) and nextState
function rng.nextFloat(state)
    local val, nextState = mulberry32(state)
    return val / MOD, nextState
end

-- Returns integer in [minVal, maxVal] inclusive and nextState
function rng.randomInt(state, minVal, maxVal)
    if maxVal <= minVal then
        local _, nextState = mulberry32(state)
        return minVal, nextState
    end
    local f, nextState = rng.nextFloat(state)
    local span = maxVal - minVal + 1
    local result = minVal + math.floor(f * span)
    if result > maxVal then result = maxVal end
    return result, nextState
end

-- Returns a randomly selected element from list (or nil if empty) and nextState
function rng.pickRandom(state, list)
    if not list or #list == 0 then
        return nil, state
    end
    local idx, nextState = rng.randomInt(state, 1, #list)
    return list[idx], nextState
end

-- Returns a new shuffled copy of list and nextState (Fisher-Yates)
function rng.shuffle(state, list)
    local out = {}
    for i = 1, #list do
        out[i] = list[i]
    end
    local st = state
    for i = #out, 2, -1 do
        local j
        j, st = rng.randomInt(st, 1, i)
        out[i], out[j] = out[j], out[i]
    end
    return out, st
end

return rng
