-- Pure-Lua safe serializer and recursive-descent parser (no code execution / loadstring)
local save = {}

local function isValidIdentifier(s)
    return type(s) == "string" and s:match("^[%a_][%w_]*$") ~= nil and not ({
        ["and"] = true, ["break"] = true, ["do"] = true, ["else"] = true,
        ["elseif"] = true, ["end"] = true, ["false"] = true, ["for"] = true,
        ["function"] = true, ["goto"] = true, ["if"] = true, ["in"] = true,
        ["local"] = true, ["nil"] = true, ["not"] = true, ["or"] = true,
        ["repeat"] = true, ["return"] = true, ["then"] = true, ["true"] = true,
        ["until"] = true, ["while"] = true,
    })[s]
end

local function serializeValue(val, out, visited)
    local t = type(val)
    if val == nil then
        out[#out + 1] = "nil"
    elseif t == "boolean" then
        out[#out + 1] = val and "true" or "false"
    elseif t == "number" then
        if val ~= val then
            out[#out + 1] = "0"
        elseif val == math.huge then
            out[#out + 1] = "1e309"
        elseif val == -math.huge then
            out[#out + 1] = "-1e309"
        elseif val == math.floor(val) and math.abs(val) < 1e15 then
            out[#out + 1] = string.format("%.0f", val)
        else
            out[#out + 1] = string.format("%.17g", val)
        end
    elseif t == "string" then
        out[#out + 1] = string.format("%q", val)
    elseif t == "table" then
        if visited[val] then
            out[#out + 1] = "nil"
            return
        end
        visited[val] = true
        out[#out + 1] = "{"
        local first = true

        -- Emit contiguous array portion first
        local n = 0
        for i = 1, #val do
            if val[i] == nil then break end
            n = i
            if not first then out[#out + 1] = "," end
            first = false
            serializeValue(val[i], out, visited)
        end

        -- Emit remaining keys in deterministic sorted order
        local keys = {}
        for k in pairs(val) do
            local kt = type(k)
            if kt == "number" then
                if not (k >= 1 and k <= n and k == math.floor(k)) then
                    keys[#keys + 1] = k
                end
            elseif kt == "string" or kt == "boolean" then
                keys[#keys + 1] = k
            end
        end
        table.sort(keys, function(a, b)
            local ta, tb = type(a), type(b)
            if ta ~= tb then return ta < tb end
            if ta == "boolean" then return (a and 1 or 0) < (b and 1 or 0) end
            return a < b
        end)

        for _, k in ipairs(keys) do
            if not first then out[#out + 1] = "," end
            first = false
            if isValidIdentifier(k) then
                out[#out + 1] = k
                out[#out + 1] = "="
            else
                out[#out + 1] = "["
                serializeValue(k, out, visited)
                out[#out + 1] = "]="
            end
            serializeValue(val[k], out, visited)
        end

        out[#out + 1] = "}"
        visited[val] = nil
    else
        out[#out + 1] = "nil"
    end
end

function save.serialize(tbl)
    local out = { "return " }
    serializeValue(tbl, out, {})
    return table.concat(out)
end

-- Safe recursive-descent parser for serialized Lua values
local function makeParser(str)
    local p = { s = str, i = 1, len = #str }

    function p:skipWS()
        while self.i <= self.len do
            local c = string.sub(self.s, self.i, self.i)
            if c == " " or c == "\t" or c == "\n" or c == "\r" then
                self.i = self.i + 1
            elseif c == "-" and string.sub(self.s, self.i + 1, self.i + 1) == "-" then
                while self.i <= self.len and string.sub(self.s, self.i, self.i) ~= "\n" do
                    self.i = self.i + 1
                end
            else
                break
            end
        end
    end

    function p:peek()
        self:skipWS()
        if self.i > self.len then return nil end
        return string.sub(self.s, self.i, self.i)
    end

    function p:parseString()
        local quote = string.sub(self.s, self.i, self.i)
        self.i = self.i + 1
        local buf = {}
        while self.i <= self.len do
            local c = string.sub(self.s, self.i, self.i)
            self.i = self.i + 1
            if c == quote then
                return table.concat(buf)
            elseif c == "\\" then
                if self.i > self.len then error("Unterminated escape sequence") end
                local esc = string.sub(self.s, self.i, self.i)
                self.i = self.i + 1
                if esc == "n" or esc == "\n" then
                    buf[#buf + 1] = "\n"
                elseif esc == "r" then
                    buf[#buf + 1] = "\r"
                elseif esc == "t" then
                    buf[#buf + 1] = "\t"
                elseif esc == "a" then
                    buf[#buf + 1] = "\a"
                elseif esc == "b" then
                    buf[#buf + 1] = "\b"
                elseif esc == "f" then
                    buf[#buf + 1] = "\f"
                elseif esc == "v" then
                    buf[#buf + 1] = "\v"
                elseif esc == "\\" or esc == '"' or esc == "'" then
                    buf[#buf + 1] = esc
                elseif esc:match("%d") then
                    local digits = esc
                    for _ = 1, 2 do
                        local nx = string.sub(self.s, self.i, self.i)
                        if nx:match("%d") then
                            digits = digits .. nx
                            self.i = self.i + 1
                        else
                            break
                        end
                    end
                    local code = tonumber(digits)
                    if code and code >= 0 and code <= 255 then
                        buf[#buf + 1] = string.char(code)
                    end
                else
                    buf[#buf + 1] = esc
                end
            else
                buf[#buf + 1] = c
            end
        end
        error("Unterminated string literal")
    end

    function p:parseNumber()
        local start = self.i
        local sub = string.sub(self.s, start)
        local match = sub:match("^%-?%d+%.?%d*[eE]?[%+%-]?%d*")
        if not match or match == "" or match == "-" then
            error("Invalid number at position " .. self.i)
        end
        self.i = start + #match
        local num = tonumber(match)
        if num == nil then
            error("Failed to parse number: " .. match)
        end
        return num
    end

    function p:parseIdentifier()
        local sub = string.sub(self.s, self.i)
        local ident = sub:match("^[%a_][%w_]*")
        if not ident then
            error("Expected identifier at position " .. self.i)
        end
        self.i = self.i + #ident
        return ident
    end

    function p:parseTable()
        self.i = self.i + 1 -- consume '{'
        local tbl = {}
        local arrayIdx = 1
        while true do
            local ch = self:peek()
            if not ch then error("Unterminated table") end
            if ch == "}" then
                self.i = self.i + 1
                return tbl
            end

            if ch == "[" then
                self.i = self.i + 1
                local key = self:parseValue()
                if self:peek() ~= "]" then error("Expected ']' in table key") end
                self.i = self.i + 1
                if self:peek() ~= "=" then error("Expected '=' after table key") end
                self.i = self.i + 1
                local val = self:parseValue()
                if key ~= nil then
                    tbl[key] = val
                end
            else
                local savedI = self.i
                local isNamedKey = false
                if ch:match("[%a_]") then
                    local ident = self:parseIdentifier()
                    if self:peek() == "=" then
                        self.i = self.i + 1
                        local val = self:parseValue()
                        tbl[ident] = val
                        isNamedKey = true
                    else
                        self.i = savedI
                    end
                end
                if not isNamedKey then
                    local val = self:parseValue()
                    tbl[arrayIdx] = val
                    arrayIdx = arrayIdx + 1
                end
            end

            local sep = self:peek()
            if sep == "," or sep == ";" then
                self.i = self.i + 1
            elseif sep == "}" then
                -- will terminate on next iteration
            else
                error("Expected ',' or '}' in table at position " .. self.i)
            end
        end
    end

    function p:parseValue()
        local ch = self:peek()
        if not ch then error("Unexpected end of input") end
        if ch == "{" then
            return self:parseTable()
        elseif ch == '"' or ch == "'" then
            return self:parseString()
        elseif ch == "-" or ch:match("%d") then
            return self:parseNumber()
        elseif ch:match("[%a_]") then
            local ident = self:parseIdentifier()
            if ident == "true" then return true
            elseif ident == "false" then return false
            elseif ident == "nil" then return nil
            else error("Unexpected identifier: " .. ident) end
        else
            error("Unexpected character '" .. ch .. "' at position " .. self.i)
        end
    end

    return p
end

function save.deserialize(str)
    if type(str) ~= "string" then
        return nil, "Input must be a string"
    end
    local ok, result = pcall(function()
        local p = makeParser(str)
        p:skipWS()
        if string.sub(p.s, p.i, p.i + 5) == "return" then
            local nextCh = string.sub(p.s, p.i + 6, p.i + 6)
            if nextCh == "" or nextCh:match("[%s%{%-%d\"']") then
                p.i = p.i + 6
            end
        end
        local val = p:parseValue()
        p:skipWS()
        if p.i <= p.len then
            error("Unexpected trailing input at position " .. p.i)
        end
        return val
    end)
    if not ok then
        return nil, result
    end
    return result, nil
end

return save
