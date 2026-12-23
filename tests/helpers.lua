-- Shared test harness helpers for LuaJIT test suites
local T = {}

local passed = 0
local failed = 0
local failures = {}
local currentGroup = ""
local currentTest = ""

function T.reset()
    passed = 0
    failed = 0
    failures = {}
    currentGroup = ""
    currentTest = ""
end

function T.group(name)
    currentGroup = name
end

function T.test(name, fn)
    currentTest = name
    local ok, err = pcall(fn)
    if ok then
        passed = passed + 1
    else
        failed = failed + 1
        local label = (currentGroup ~= "" and (currentGroup .. " :: ") or "") .. name
        failures[#failures + 1] = { name = label, err = tostring(err) }
        io.write("FAIL: " .. label .. "\n  -> " .. tostring(err) .. "\n")
    end
end

function T.assert(cond, msg)
    if not cond then
        error(msg or "Assertion failed", 2)
    end
end

function T.eq(actual, expected, msg)
    if actual ~= expected then
        error((msg and (msg .. ": ") or "") .. "expected " .. tostring(expected) .. ", got " .. tostring(actual), 2)
    end
end

function T.neq(actual, unexpected, msg)
    if actual == unexpected then
        error((msg and (msg .. ": ") or "") .. "expected value ~= " .. tostring(unexpected), 2)
    end
end

function T.near(actual, expected, eps, msg)
    eps = eps or 1e-6
    if type(actual) ~= "number" or type(expected) ~= "number" or math.abs(actual - expected) > eps then
        error((msg and (msg .. ": ") or "") .. "expected ~" .. tostring(expected) .. " (±" .. tostring(eps) .. "), got " .. tostring(actual), 2)
    end
end

function T.contains(str, substr, msg)
    if type(str) ~= "string" or not string.find(str, substr, 1, true) then
        error((msg and (msg .. ": ") or "") .. "expected string " .. tostring(str) .. " to contain " .. tostring(substr), 2)
    end
end

local function deepEqInner(a, b, path, seen)
    if a == b then return true end
    local ta, tb = type(a), type(b)
    if ta ~= tb then
        return false, path .. ": type mismatch (" .. ta .. " vs " .. tb .. ")"
    end
    if ta ~= "table" then
        return false, path .. ": expected " .. tostring(b) .. ", got " .. tostring(a)
    end
    if seen[a] and seen[a] == b then return true end
    seen[a] = b
    for k, va in pairs(a) do
        local vb = b[k]
        local ok, err = deepEqInner(va, vb, path .. "[" .. tostring(k) .. "]", seen)
        if not ok then return false, err end
    end
    for k, vb in pairs(b) do
        if a[k] == nil then
            return false, path .. "[" .. tostring(k) .. "]: missing key (expected " .. tostring(vb) .. ")"
        end
    end
    return true
end

function T.deepEq(actual, expected, msg)
    local ok, err = deepEqInner(actual, expected, "root", {})
    if not ok then
        error((msg and (msg .. ": ") or "") .. err, 2)
    end
end

function T.counts()
    return passed, failed, failures
end

function T.summary(suiteName, elapsed)
    print(string.format("[%s] Passed: %d | Failed: %d | Total: %d | Time: %.4fs",
        suiteName, passed, failed, passed + failed, elapsed or 0))
    return failed == 0
end

-- Convenience card / joker builders for pure unit tests
local cardCounter = 0
function T.resetCardIds()
    cardCounter = 0
end

function T.card(suit, rank, opts)
    cardCounter = cardCounter + 1
    opts = opts or {}
    return {
        id = opts.id or ("tc_" .. tostring(cardCounter)),
        suit = suit,
        rank = rank,
        enhancement = opts.enhancement,
        edition = opts.edition,
        seal = opts.seal,
        bonusChips = opts.bonusChips or 0,
        debuffed = opts.debuffed or false,
        faceDown = opts.faceDown or false,
    }
end

return T
