-- Pure LuaJIT Engine Test Suite runner
package.path = "./?.lua;./?/init.lua;" .. package.path

local T = require("tests.helpers")
T.reset()
T.resetCardIds()

local t0 = os.clock()
local suites = {
    require("tests.engine.test_rng_data"),
    require("tests.engine.test_poker"),
    require("tests.engine.test_scoring_jokers"),
    require("tests.engine.test_state_save"),
}

for _, suiteFn in ipairs(suites) do
    suiteFn(T)
end

local elapsed = os.clock() - t0
local ok = T.summary("ENGINE TESTS", elapsed)
if not ok then
    os.exit(1)
end
