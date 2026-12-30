--[[
    NEO MENU v1.0 (viet lai tu dau) - menu executor cho Delta
    --------------------------------------------------------------------------------
    Ban nay duoc viet moi hoan toan, gon va chac hon ban truoc:
      - Cua so 540x340 giong khung chinh cua Banana Cat (script.js), tu kep
        lai trong man hinh neu dien thoai nho hon.
      - 3 tab: Editor (nhap code/link, dat ten + luu script), Saved (danh sach
        script da luu: Chay/Mo/Xoa), Hub (script mau chay 1 cham).
      - Nut noi tron keo tha duoc, cham de mo/an menu.
      - Chay duoc script DAI: tai tu URL/file thi giu nguyen trong bo nho,
        o nhap chi hien ban xem truoc; che do chunked cat script thanh manh
        roi ghep + loadstring luc chay.
      - Chay duoc script DA MA HOA: boc toi da 8 lop loadstring(HttpGet),
        loadstring("..."), string.char(...), escape \xHH/\DDD, base64, hex.
        Boc khong chac chan thi quay ve chay ban goc.

    Cach chay tren Delta:
      loadstring(game:HttpGet("https://raw.githubusercontent.com/mncuadaigmailcom/taodepzai/arena/b3039411-taodepzai/arceus-x-neo-menu.lua"))()

    Test khong can vao game:  python3 tests/neo_menu_core_test.py  (can: pip install lupa)
    Khong co moi truong Roblox thi file chi dinh nghia Core roi return.
]]

local NEO_CONFIG = {
    VERSION = "1.0-new.1",
    CHUNK_THRESHOLD = 100000,
    CHUNK_SIZE = 8000,
    MAX_UNWRAP = 8,
    SCRIPT_HUB = {
        { ten = "taodepzai Hub (script.js)", game = "Script chinh cua repo nay - file dai ~600KB",
          link = "https://raw.githubusercontent.com/mncuadaigmailcom/taodepzai/main/script.js" },
        { ten = "Demo chay tai cho", game = "Demo - khong can mang",
          code = "print('[Neo Menu v1.0] Demo script da chay!')" },
        -- Them script cua ban o day:
        -- { ten = "Ten script", game = "Ten game", link = "https://raw.githubusercontent.com/.../x.lua" },
    },
}

-- ============================================================================
-- CORE thuan Lua (test duoc khong can Roblox): xu ly script dai + da ma hoa
-- ============================================================================
local Core = { config = NEO_CONFIG, version = NEO_CONFIG.VERSION }

local function Trim(s)
    return (s:gsub("^%s+", ""):gsub("%s+$", ""))
end
Core.Trim = Trim

local function Normalize(s)
    if type(s) ~= "string" then return nil end
    if s:sub(1, 3) == "\239\187\191" then s = s:sub(4) end
    return Trim(s:gsub("\r\n", "\n"):gsub("\r", "\n"))
end
Core.Normalize = Normalize

local function Utf8Encode(cp)
    if type(cp) ~= "number" or cp < 0 or cp > 0x10FFFF then return nil end
    if cp < 0x80 then return string.char(cp)
    elseif cp < 0x800 then return string.char(0xC0 + math.floor(cp / 64), 0x80 + cp % 64)
    elseif cp < 0x10000 then
        return string.char(0xE0 + math.floor(cp / 4096), 0x80 + math.floor(cp / 64) % 64, 0x80 + cp % 64)
    end
    return string.char(0xF0 + math.floor(cp / 262144), 0x80 + math.floor(cp / 4096) % 64,
        0x80 + math.floor(cp / 64) % 64, 0x80 + cp % 64)
end

-- Giai escape kieu Lua trong chuoi: \DDD, \xHH, \u{...}, \n \t \\ \" \' \| \z
local function DecodeEscapes(s)
    if type(s) ~= "string" then return nil end
    local simple = { n = "\n", t = "\t", r = "\r", a = "\a", b = "\b", f = "\f", v = "\v",
        ["\\"] = "\\", ['"'] = '"', ["'"] = "'", ["\n"] = "\n" }
    local out, i, n = {}, 1, #s
    while i <= n do
        local c = s:sub(i, i)
        if c ~= "\\" then
            out[#out + 1] = c; i = i + 1
        else
            local d = s:sub(i + 1, i + 1)
            if d == "" then return nil end
            if d:match("^%d$") then
                local j, digits = i + 1, ""
                while j <= n and #digits < 3 and s:sub(j, j):match("^%d$") do
                    digits = digits .. s:sub(j, j); j = j + 1
                end
                local v = tonumber(digits)
                if not v or v > 255 then return nil end
                out[#out + 1] = string.char(v); i = j
            elseif d == "x" or d == "X" then
                local hex = s:sub(i + 2, i + 3)
                if #hex < 2 or not hex:match("^%x%x$") then return nil end
                out[#out + 1] = string.char(tonumber(hex, 16)); i = i + 4
            elseif d == "u" then
                if s:sub(i + 2, i + 2) ~= "{" then return nil end
                local dong = s:find("}", i + 3, true)
                if not dong then return nil end
                local hex = s:sub(i + 3, dong - 1)
                if #hex == 0 or not hex:match("^%x+$") then return nil end
                local enc = Utf8Encode(tonumber(hex, 16))
                if not enc then return nil end
                out[#out + 1] = enc; i = dong + 1
            elseif d == "z" then
                local j = i + 2
                while j <= n and s:sub(j, j):match("^%s$") do j = j + 1 end
                i = j
            else
                local v = simple[d]
                if v == nil then return nil end
                out[#out + 1] = v; i = i + 2
            end
        end
    end
    return table.concat(out)
end
Core.DecodeEscapes = DecodeEscapes

-- Tao literal chuoi Lua an toan tu chuoi bat ky (cho chunked loader)
local function LuaQuote(s)
    if type(s) ~= "string" then return nil end
    local out = { '"' }
    for i = 1, #s do
        local c, b = s:sub(i, i), s:byte(i)
        if c == '"' then out[#out + 1] = '\\"'
        elseif c == "\\" then out[#out + 1] = "\\\\"
        elseif c == "\n" then out[#out + 1] = "\\n"
        elseif c == "\r" then out[#out + 1] = "\\r"
        elseif c == "\t" then out[#out + 1] = "\\t"
        elseif b >= 32 and b <= 126 then out[#out + 1] = c
        else out[#out + 1] = string.format("\\%03d", b) end
    end
    out[#out + 1] = '"'
    return table.concat(out)
end
Core.LuaQuote = LuaQuote

-- Doc literal chuoi ("...", '...', [[...]]) tai pos; tra ve noi dung + sau literal
local function ParseLiteral(s, pos)
    local q = s:sub(pos, pos)
    if q == '"' or q == "'" then
        local raw, i = {}, pos + 1
        while i <= #s do
            local c = s:sub(i, i)
            if c == "\\" then
                raw[#raw + 1] = c
                if i + 1 <= #s then raw[#raw + 1] = s:sub(i + 1, i + 1) end
                i = i + 2
            elseif c == q then
                local decoded = DecodeEscapes(table.concat(raw))
                if decoded == nil then return nil end
                return decoded, i + 1
            elseif c == "\n" then
                return nil
            else
                raw[#raw + 1] = c; i = i + 1
            end
        end
        return nil
    elseif q == "[" then
        local j, level = pos + 1, 0
        while s:sub(j, j) == "=" do level = level + 1; j = j + 1 end
        if s:sub(j, j) ~= "[" then return nil end
        local close = "]" .. string.rep("=", level) .. "]"
        local at = s:find(close, j + 1, true)
        if not at then return nil end
        local content = s:sub(j + 1, at - 1)
        if content:sub(1, 1) == "\n" then content = content:sub(2) end
        return content, at + #close
    end
    return nil
end
Core.ParseLiteral = ParseLiteral

local B64VAL = {}
do
    local bang = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
    for i = 1, #bang do B64VAL[bang:sub(i, i)] = i - 1 end
    B64VAL["-"] = 62; B64VAL["_"] = 63
end

local function Base64Decode(s)
    if type(s) ~= "string" then return nil end
    s = s:gsub("%s+", "")
    if s == "" then return nil end
    local pad = 0
    while s:sub(-1) == "=" do pad = pad + 1; s = s:sub(1, -2) end
    if pad > 2 or #s % 4 == 1 then return nil end
    for i = 1, #s do if B64VAL[s:sub(i, i)] == nil then return nil end end
    while #s % 4 ~= 0 do s = s .. "=" end
    local out = {}
    for i = 1, #s, 4 do
        local c1, c2, c3, c4 = s:sub(i, i), s:sub(i + 1, i + 1), s:sub(i + 2, i + 2), s:sub(i + 3, i + 3)
        local n = (B64VAL[c1] or 0) * 262144 + (B64VAL[c2] or 0) * 4096
            + (B64VAL[c3] or 0) * 64 + (B64VAL[c4] or 0)
        out[#out + 1] = string.char(math.floor(n / 65536) % 256)
        if c3 ~= "=" then out[#out + 1] = string.char(math.floor(n / 256) % 256) end
        if c4 ~= "=" then out[#out + 1] = string.char(n % 256) end
    end
    return table.concat(out)
end
Core.Base64Decode = Base64Decode

local function Base64Encode(s)
    if type(s) ~= "string" then return nil end
    local bang = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
    local out = {}
    for i = 1, #s, 3 do
        local a, b, c = s:byte(i), s:byte(i + 1), s:byte(i + 2)
        local n = a * 65536 + (b or 0) * 256 + (c or 0)
        out[#out + 1] = bang:sub(math.floor(n / 262144) % 64 + 1, math.floor(n / 262144) % 64 + 1)
        out[#out + 1] = bang:sub(math.floor(n / 4096) % 64 + 1, math.floor(n / 4096) % 64 + 1)
        out[#out + 1] = b and bang:sub(math.floor(n / 64) % 64 + 1, math.floor(n / 64) % 64 + 1) or "="
        out[#out + 1] = c and bang:sub(n % 64 + 1, n % 64 + 1) or "="
    end
    return table.concat(out)
end
Core.Base64Encode = Base64Encode

local function HexDecode(s)
    if type(s) ~= "string" then return nil end
    s = s:gsub("%s+", "")
    if s == "" or #s % 2 ~= 0 or not s:match("^%x+$") then return nil end
    local out = {}
    for i = 1, #s, 2 do out[#out + 1] = string.char(tonumber(s:sub(i, i + 1), 16)) end
    return table.concat(out)
end
Core.HexDecode = HexDecode

local KEYWORDS = { "local", "function", "end", "if", "then", "else", "for", "while", "do",
    "return", "game", "workspace", "Instance", "print", "task", "math", "string", "table",
    "pairs", "ipairs", "loadstring", "HttpGet", "and", "or", "not", "nil", "true", "false" }
local function IsPlausibleLua(s)
    if type(s) ~= "string" or s == "" then return false end
    local bad = 0
    for i = 1, #s do
        local b = s:byte(i)
        if b < 9 or (b > 13 and b < 32) or b == 127 then bad = bad + 1 end
    end
    if bad / #s > 0.02 then return false end
    local padded, score = " " .. s .. " ", 0
    for _, kw in ipairs(KEYWORDS) do
        if padded:find("%W" .. kw .. "%W") then score = score + 1 end
    end
    if s:find("=", 1, true) then score = score + 1 end
    if s:find("(", 1, true) then score = score + 1 end
    return score >= 2
end
Core.IsPlausibleLua = IsPlausibleLua

local function SplitChunks(s, chunkSize)
    if type(s) ~= "string" then return {} end
    chunkSize = math.floor(tonumber(chunkSize) or 8000)
    if chunkSize < 1 then chunkSize = 1 end
    if s == "" then return { "" } end
    local chunks, i, n = {}, 1, #s
    while i <= n do
        if n - i + 1 <= chunkSize then
            chunks[#chunks + 1] = s:sub(i); break
        end
        local endWin, cut = i + chunkSize - 1, i + chunkSize - 1
        for j = endWin, i, -1 do
            if s:byte(j) == 10 then cut = j; break end
        end
        chunks[#chunks + 1] = s:sub(i, cut)
        i = cut + 1
    end
    return chunks
end
Core.SplitChunks = SplitChunks

local function BuildChunkedLoader(s, chunkSize)
    if type(s) ~= "string" then return nil, 0 end
    local chunks = SplitChunks(s, chunkSize or NEO_CONFIG.CHUNK_SIZE)
    local parts = {}
    for i, ch in ipairs(chunks) do parts[i] = LuaQuote(ch) end
    local loader = "local __src = " .. table.concat(parts, " .. ")
        .. "; local __fn, __err = (loadstring or load)(__src)"
        .. "; if not __fn then error(__err) end; return __fn()"
    return loader, #chunks
end
Core.BuildChunkedLoader = BuildChunkedLoader

local function CountLines(s)
    if type(s) ~= "string" or s == "" then return 0 end
    local _, cnt = s:gsub("\n", "")
    return cnt + 1
end
Core.CountLines = CountLines

local function Preview(s, maxLen)
    if type(s) ~= "string" then return "", false end
    maxLen = math.floor(tonumber(maxLen) or 4000)
    if maxLen < 1 then maxLen = 1 end
    if #s <= maxLen then return s, false end
    local cut = maxLen
    for j = maxLen, math.floor(maxLen * 0.5), -1 do
        if s:byte(j) == 10 then cut = j; break end
    end
    return s:sub(1, cut) .. "\n...[con " .. (#s - cut) .. " ky tu nua - Execute dung ban day du]", true
end
Core.Preview = Preview

-- Ten script ng dung go -> ten file an toan (chi chu/so/-/_ , toi da 48 ky tu)
local function SanitizeName(name)
    if type(name) ~= "string" then return nil end
    local out = {}
    local t = Trim(name)
    for i = 1, #t do
        local b = t:byte(i)
        local keep = (b >= 48 and b <= 57) or (b >= 65 and b <= 90) or (b >= 97 and b <= 122)
            or b == 45 or b == 95
        out[#out + 1] = keep and string.char(b) or "_"
    end
    local s = (table.concat(out):gsub("__+", "_"):gsub("^[-_]+", ""):gsub("[-_]+$", ""))
    if s == "" then return nil end
    if #s > 48 then s = (s:sub(1, 48):gsub("[-_]+$", "")) end
    if s == "" then return nil end
    return s
end
Core.SanitizeName = SanitizeName
Core.SanitizeScriptName = SanitizeName

-- ---------- Boc tung lop ma hoa (chi boc khi ca script la wrapper) ----------
local function Compact(s) return (s:gsub("%s+", "")) end

local function SuffixIsWrapper(suffix)
    local t = Compact(suffix):gsub(";", "")
    for i = 1, #t do
        local c = t:sub(i, i)
        if c ~= "(" and c ~= ")" then return false end
    end
    return true
end

local function PrefixCharsOk(t)
    for i = 1, #t do
        local c = t:sub(i, i)
        if not (c:match("^%w$") or c == "_" or c == ":" or c == "(" or c == ")") then
            return false
        end
    end
    return true
end

local function PrefixIsLoadstring(prefix)
    local t = Compact(prefix)
    if t == "" or not PrefixCharsOk(t) then return false end
    if not t:find("loadstring", 1, true) then return false end
    local last = t:sub(-1)
    return last == "(" or t == "loadstring" or t == "returnloadstring"
end

local function PeelHttpGet(s, opts)
    local pos = s:find("HttpGet", 1, true)
    if not pos then return nil, nil, nil, false end
    local q1, q2 = s:find('"', pos, true), s:find("'", pos, true)
    local qpos = q1
    if q2 and (not qpos or q2 < qpos) then qpos = q2 end
    if not qpos then return nil, nil, nil, false end
    local url, after = ParseLiteral(s, qpos)
    if not url or url == "" or not after then return nil, nil, nil, false end
    local prefix = Compact(s:sub(1, pos - 1))
    local okPrefix = prefix == "game:" or prefix == "returngame:"
        or (prefix:find("loadstring", 1, true) ~= nil and prefix:sub(-1) == ":" and PrefixCharsOk(prefix))
    if not okPrefix then return nil, nil, nil, false end
    if not SuffixIsWrapper(s:sub(after)) then return nil, nil, nil, false end
    local mid = Compact(s:sub(pos + 7, qpos - 1))
    if mid ~= "" and mid ~= "(" and mid ~= "Async" and mid ~= "Async(" then
        return nil, nil, nil, false
    end
    if type(opts) ~= "table" or type(opts.fetch) ~= "function" then
        return nil, nil, nil, true
    end
    local okFetch, content = pcall(opts.fetch, url)
    if not okFetch or type(content) ~= "string" or content == "" then
        return nil, nil, nil, true
    end
    return content, "httpget", url, true
end

local function PeelStringChar(s)
    local pos = s:find("string.char", 1, true)
    if not pos then return nil end
    local prefix = Compact(s:sub(1, pos - 1))
    if prefix ~= "" and prefix ~= "return" and not PrefixIsLoadstring(s:sub(1, pos - 1)) then
        return nil
    end
    local open = s:find("(", pos + 11, true)
    if not open or Compact(s:sub(pos + 11, open - 1)) ~= "" then return nil end
    local close = s:find(")", open, true)
    if not close then return nil end
    local inside = s:sub(open + 1, close - 1)
    if inside == "" or inside:find("[^%d,%s]") then return nil end
    if not SuffixIsWrapper(s:sub(close + 1)) then return nil end
    local out = {}
    for num in inside:gmatch("%d+") do
        local v = tonumber(num)
        if not v or v > 255 then return nil end
        out[#out + 1] = string.char(v)
    end
    if #out == 0 then return nil end
    return table.concat(out), "string-char"
end

local function PeelLiteral(s)
    local starts = {}
    for _, p in ipairs({ s:find('"', 1, true), s:find("'", 1, true), s:find("[[", 1, true) }) do
        if p then starts[#starts + 1] = p end
    end
    if #starts == 0 then return nil end
    table.sort(starts)
    local decoded, after = ParseLiteral(s, starts[1])
    if not decoded or decoded == "" or not after then return nil end
    local prefix = Compact(s:sub(1, starts[1] - 1))
    if not (prefix == "" or prefix == "(" or PrefixIsLoadstring(s:sub(1, starts[1] - 1))) then
        return nil
    end
    if not SuffixIsWrapper(s:sub(after)) then return nil end
    return decoded, "string-literal"
end

local function PeelEscapedBlob(s)
    local t = Compact(s)
    if t:sub(1, 2) == "\\x" or t:sub(1, 2) == "\\X" then
        if (t:gsub("\\x%x%x", ""):gsub("\\X%x%x", "")) == "" then
            local d = DecodeEscapes(t)
            if d then return d, "hex-escape" end
        end
        return nil
    end
    if t:sub(1, 1) == "\\" and t:sub(2, 2):match("^%d$") then
        if t:gsub("\\%d%d%d", ""):gsub("\\%d%d", ""):gsub("\\%d", "") == "" then
            local d = DecodeEscapes(t)
            if d then return d, "decimal-escape" end
        end
    end
    return nil
end

local function PeelPlainHex(s)
    local t = Compact(s)
    if #t < 32 or #t % 2 ~= 0 or not t:match("^%x+$") then return nil end
    local d = HexDecode(t)
    if d and IsPlausibleLua(d) then return d, "hex" end
    return nil
end

local function PeelBase64(s, opts)
    if type(opts) == "table" and opts.allowBase64 == false then return nil end
    local t = Compact(s)
    if #t < 16 then return nil end
    for i = 1, #t do
        local c = t:sub(i, i)
        if not (c:match("^%w$") or c == "+" or c == "/" or c == "-" or c == "_" or c == "=") then
            return nil
        end
    end
    local d = Base64Decode(t)
    if d and d ~= s and IsPlausibleLua(d) then return d, "base64" end
    return nil
end

function Core.PeelOne(source, opts)
    opts = opts or {}
    if type(source) ~= "string" then return nil end
    local s = Normalize(source)
    if not s or s == "" then return nil end
    local r, kind, detail, detected = PeelHttpGet(s, opts)
    if r then return r, kind, detail end
    if detected then return nil end
    r, kind = PeelStringChar(s); if r then return r, kind end
    r, kind = PeelLiteral(s); if r then return r, kind end
    r, kind = PeelEscapedBlob(s); if r then return r, kind end
    r, kind = PeelPlainHex(s); if r then return r, kind end
    r, kind = PeelBase64(s, opts); if r then return r, kind end
    return nil
end

function Core.UnwrapAll(source, opts)
    opts = opts or {}
    local steps = {}
    local candidate = Normalize(source)
    if not candidate then return nil, steps end
    local maxLayers = math.floor(tonumber(opts.maxUnwrap) or NEO_CONFIG.MAX_UNWRAP)
    if maxLayers < 0 then maxLayers = 0 end
    for _ = 1, maxLayers do
        local okP, peeled, kind, detail = pcall(Core.PeelOne, candidate, opts)
        if not okP or not peeled then break end
        steps[#steps + 1] = "peel:" .. tostring(kind) .. (detail and ("(" .. tostring(detail) .. ")") or "")
        candidate = Normalize(peeled) or peeled
        if candidate == "" then break end
    end
    return candidate, steps
end

local function CompileFn(opts)
    if type(opts) == "table" and type(opts.loadstring) == "function" then return opts.loadstring end
    if type(loadstring) == "function" then return loadstring end
    if type(load) == "function" then return load end
    return nil
end

function Core.CompileCheck(source, opts)
    local fn = CompileFn(opts)
    if not fn then return nil, "khong co loadstring/load" end
    if type(source) ~= "string" then return nil, "source khong phai string" end
    local ok, res, err = pcall(fn, source)
    if not ok then return nil, tostring(res) end
    if type(res) ~= "function" then return nil, tostring(err or "loadstring tra ve nil") end
    return res, nil
end

local function ExecuteFn(fn)
    local ok, err
    if debug and debug.traceback then ok, err = xpcall(fn, debug.traceback)
    else ok, err = pcall(fn) end
    if ok then return true, nil end
    return false, tostring(err)
end

function Core.RunSource(source, opts)
    opts = opts or {}
    local steps = {}
    local normalized = Normalize(source)
    if not normalized or normalized == "" then
        return false, "script rong", steps, { bytes = 0 }
    end
    local candidate, peelSteps = Core.UnwrapAll(normalized, opts)
    for _, st in ipairs(peelSteps or {}) do steps[#steps + 1] = st end
    if not candidate or candidate == "" then
        return false, "script rong sau khi boc", steps, { bytes = 0 }
    end
    local info = { bytes = #candidate }
    local fn, compileErr = Core.CompileCheck(candidate, opts)
    if fn then
        local threshold = tonumber(opts.chunkThreshold) or NEO_CONFIG.CHUNK_THRESHOLD
        if opts.useChunks and #candidate > threshold then
            local loader, nChunks = Core.BuildChunkedLoader(candidate, opts.chunkSize or NEO_CONFIG.CHUNK_SIZE)
            local loaderFn = loader and Core.CompileCheck(loader, opts) or nil
            if loaderFn then
                steps[#steps + 1] = "chunked:" .. nChunks .. " manh"
                info.chunks = nChunks
                local ok, err = ExecuteFn(loaderFn)
                return ok, err, steps, info
            end
            steps[#steps + 1] = "chunked:loi-loader-chay-thang"
        end
        steps[#steps + 1] = "compile:ok"
        local ok, err = ExecuteFn(fn)
        return ok, err, steps, info
    end
    if candidate ~= normalized then
        local fnOrig, errOrig = Core.CompileCheck(normalized, opts)
        if fnOrig then
            steps[#steps + 1] = "fallback:original"
            local ok, err = ExecuteFn(fnOrig)
            return ok, err, steps, info
        end
        return false, "compile loi: " .. tostring(compileErr) .. " | goc: " .. tostring(errOrig), steps, info
    end
    return false, "compile loi: " .. tostring(compileErr), steps, info
end
Core.Execute = Core.RunSource

function Core.FetchAndRun(url, opts)
    opts = opts or {}
    local steps = {}
    if type(opts.fetch) ~= "function" then
        return false, "chua co ham fetch", steps, { bytes = 0 }
    end
    local okFetch, content, fetchErr = pcall(opts.fetch, url)
    if not okFetch then return false, "fetch loi: " .. tostring(content), steps, { bytes = 0 } end
    if type(content) ~= "string" or content == "" then
        return false, "fetch rong/loi: " .. tostring(fetchErr), steps, { bytes = 0 }
    end
    steps[#steps + 1] = "fetch:" .. tostring(url) .. " (" .. #content .. " bytes)"
    local ok, err, restSteps, info = Core.RunSource(content, opts)
    for _, st in ipairs(restSteps or {}) do steps[#steps + 1] = st end
    return ok, err, steps, info
end

function Core.DetectFeatures(env)
    env = env or _G
    local names = { "loadstring", "setclipboard", "toclipboard", "getclipboard", "readfile",
        "writefile", "listfiles", "delfile", "makefolder", "queue_on_teleport", "gethui",
        "identifyexecutor", "setfpscap" }
    local out = {}
    for _, name in ipairs(names) do
        out[#out + 1] = { name = name, ok = type(env[name]) == "function" }
    end
    return out
end

-- ============================================================================
-- GUI Roblox (chi dung khi co moi truong Roblox that)
-- ============================================================================
if not (game and Instance and Enum and UDim2 and Color3 and typeof) then
    return Core
end
if _G.__NEO_MENU_NO_GUI then return Core end

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local HttpService = game:GetService("HttpService")
local player = Players and Players.LocalPlayer
if not player then return Core end

local function EnvTable()
    if type(getgenv) == "function" then
        local ok, e = pcall(getgenv)
        if ok and type(e) == "table" then return e end
    end
    return _G
end
local function EnvFn(name)
    local e = EnvTable()
    if e and type(e[name]) == "function" then return e[name] end
    if type(_G[name]) == "function" then return _G[name] end
    return nil
end

local function FetchRaw(url)
    local errs = {}
    local ok, res = pcall(function() return game:HttpGet(url) end)
    if ok and type(res) == "string" and res ~= "" then return res end
    errs[#errs + 1] = "HttpGet: " .. tostring(res)
    local ok2, res2 = pcall(function() return HttpService:GetAsync(url) end)
    if ok2 and type(res2) == "string" and res2 ~= "" then return res2 end
    errs[#errs + 1] = "GetAsync: " .. tostring(res2)
    return nil, table.concat(errs, " | ")
end

local function CopyText(text)
    for _, name in ipairs({ "setclipboard", "toclipboard" }) do
        local f = EnvFn(name)
        if f and pcall(f, text) then return true end
    end
    return false
end

local targetGui = player:WaitForChild("PlayerGui", 10) or player:FindFirstChild("PlayerGui")
do
    local okHui, hui = pcall(function()
        local f = EnvFn("gethui")
        return f and f() or nil
    end)
    if okHui and hui then targetGui = hui end
end
if type(_G.__NeoMenuDestroy) == "function" then pcall(_G.__NeoMenuDestroy) end
pcall(function()
    local cu = targetGui and targetGui:FindFirstChild("NeoMenuGui")
    if cu then cu:Destroy() end
end)

local Conns = {}
local function Track(conn)
    if conn then Conns[#Conns + 1] = conn end
    return conn
end

local ACCENT = Color3.fromRGB(124, 77, 255)
local ACCENT2 = Color3.fromRGB(59, 130, 246)
local C = {
    BG = Color3.fromRGB(13, 14, 22), PANEL = Color3.fromRGB(20, 21, 34),
    SURFACE = Color3.fromRGB(28, 29, 46), SURFACE2 = Color3.fromRGB(38, 39, 60),
    WHITE = Color3.fromRGB(255, 255, 255), TEXT = Color3.fromRGB(238, 240, 248),
    MUTED = Color3.fromRGB(156, 161, 184),
    OK = Color3.fromRGB(64, 214, 152), ERR = Color3.fromRGB(240, 106, 106),
    WARN = Color3.fromRGB(250, 204, 102),
}

local function New(cls, props, parent)
    local obj = Instance.new(cls)
    if props then
        for k, v in pairs(props) do pcall(function() obj[k] = v end) end
    end
    if parent then obj.Parent = parent end
    return obj
end
local function Corner(parent, r)
    return New("UICorner", { CornerRadius = UDim.new(0, r or 8) }, parent)
end
local function Stroke(parent)
    return New("UIStroke", { Color = ACCENT, Thickness = 1, Transparency = 0.3 }, parent)
end
local function clampNum(v, lo, hi)
    if v < lo then return lo end
    if v > hi then return hi end
    return v
end

local camera = nil
pcall(function() camera = workspace.CurrentCamera end)
if not camera then pcall(function() camera = game:GetService("Workspace").CurrentCamera end) end
local vp = (camera and camera.ViewportSize) or Vector2.new(800, 600)

-- Kich thuoc giong Banana Cat: 540x340, kep trong man hinh
local function MenuSize(v)
    local w = math.min(540, math.max(280, (v and v.X or 540) - 16))
    local h = math.min(340, math.max(240, (v and v.Y or 340) - 16))
    return w, h
end
local menuW, menuH = MenuSize(vp)

local Gui = New("ScreenGui", { Name = "NeoMenuGui", ResetOnSpawn = false,
    DisplayOrder = 999, ZIndexBehavior = Enum.ZIndexBehavior.Global }, targetGui)
_G.__NeoMenuGui = Gui
if not Gui.Parent then
    pcall(function()
        local f = EnvFn("gethui")
        if f then Gui.Parent = f() end
    end)
end
if not Gui.Parent then
    pcall(function() Gui.Parent = player:WaitForChild("PlayerGui", 5) end)
end

-- Dung toan bo GUI trong pcall: loi o dau thi hien hop do bao loi, khong im lang.
local __buildOk, __buildErr = pcall(function()

local Main = New("Frame", { Name = "Main", Size = UDim2.fromOffset(menuW, menuH),
    Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0.5),
    BackgroundColor3 = C.BG, BorderSizePixel = 0, ClipsDescendants = true, ZIndex = 10 }, Gui)
Corner(Main, 16)
Stroke(Main)

local Header = New("Frame", { Name = "Header", Size = UDim2.new(1, 0, 0, 40),
    BackgroundColor3 = C.PANEL, BorderSizePixel = 0, ZIndex = 11 }, Main)
New("UIGradient", { Color = ColorSequence.new(ColorKeypoint.new(0, ACCENT),
    ColorKeypoint.new(1, ACCENT2)), Rotation = 45,
    Transparency = NumberSequence.new(0.45, 0.7) }, Header)
local DragHandle = New("Frame", { Name = "DragHandle", Size = UDim2.new(0.7, 0, 1, 0),
    BackgroundTransparency = 1, Active = true, ZIndex = 15 }, Header)
New("TextLabel", { Size = UDim2.new(1, -110, 0, 20), Position = UDim2.new(0, 12, 0, 2),
    BackgroundTransparency = 1, Font = Enum.Font.GothamBold, TextSize = 15,
    TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = C.WHITE, ZIndex = 13,
    Text = "NEO MENU" }, Header)
New("TextLabel", { Size = UDim2.new(1, -110, 0, 14), Position = UDim2.new(0, 12, 0, 22),
    BackgroundTransparency = 1, Font = Enum.Font.Gotham, TextSize = 10,
    TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = C.WHITE, ZIndex = 13,
    Text = "ban moi viet lai - v" .. Core.version }, Header)

local function HeaderBtn(text, xOff, cb)
    local b = New("TextButton", { Size = UDim2.fromOffset(32, 28),
        Position = UDim2.new(1, -xOff, 0, 6), BackgroundColor3 = C.SURFACE2, Text = text,
        Font = Enum.Font.GothamBold, TextSize = 14, TextColor3 = C.WHITE,
        BorderSizePixel = 0, ZIndex = 16, AutoButtonColor = true }, Header)
    Corner(b, 8)
    Track(b.Activated:Connect(cb))
    return b
end

local Sidebar = New("Frame", { Name = "Sidebar", Position = UDim2.new(0, 0, 0, 40),
    Size = UDim2.new(0, 64, 1, -40), BackgroundColor3 = C.PANEL, BorderSizePixel = 0, ZIndex = 11 }, Main)
New("Frame", { Size = UDim2.new(0, 1, 1, 0), Position = UDim2.new(0, 63, 0, 40),
    BackgroundColor3 = C.SURFACE2, BorderSizePixel = 0, ZIndex = 6 }, Main)

local Content = New("Frame", { Name = "Content", Position = UDim2.new(0, 64, 0, 40),
    Size = UDim2.new(1, -64, 1, -40), BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 5 }, Main)

local function MakePage(name, scrollable)
    local props = { Name = name, Size = UDim2.new(1, 0, 1, 0), BackgroundTransparency = 1,
        BorderSizePixel = 0, Visible = false, ZIndex = 5 }
    if scrollable then
        props.ScrollBarThickness = 3
        props.AutomaticCanvasSize = Enum.AutomaticSize.Y
        props.CanvasSize = UDim2.new(0, 0, 0, 0)
    end
    return New(scrollable and "ScrollingFrame" or "Frame", props, Content)
end
local PageEditor = MakePage("Editor", true)
local PageSaved = MakePage("Saved", false)
local PageHub = MakePage("Hub", false)

local Tabs = {}
local CurrentPage = nil
local function SwitchPage(page)
    CurrentPage = page
    for _, tab in ipairs(Tabs) do
        local active = tab.page == page
        tab.page.Visible = active
        tab.button.BackgroundColor3 = active and ACCENT or C.SURFACE
        tab.button.TextColor3 = active and C.WHITE or C.MUTED
    end
end
local function MakeTab(icon, label, page)
    local b = New("TextButton", { Size = UDim2.new(1, -10, 0, 52),
        Position = UDim2.new(0, 5, 0, 8 + #Tabs * 58), BackgroundColor3 = C.SURFACE,
        Text = icon .. "\n" .. label, Font = Enum.Font.GothamBold, TextSize = 12,
        TextColor3 = C.MUTED, BorderSizePixel = 0, ZIndex = 12, AutoButtonColor = true }, Sidebar)
    Corner(b, 10)
    local tab = { button = b, page = page }
    Tabs[#Tabs + 1] = tab
    Track(b.Activated:Connect(function() SwitchPage(page) end))
    return tab
end
MakeTab("✎", "Editor", PageEditor)
MakeTab("📁", "Saved", PageSaved)
MakeTab("📜", "Hub", PageHub)
SwitchPage(PageEditor) -- hien Editor ngay, ke ca neu cac phan duoi co loi

local function Btn(parent, text, pos, size, accent, cb)
    local b = New("TextButton", { Position = pos, Size = size,
        BackgroundColor3 = accent and ACCENT or C.SURFACE, Text = text,
        Font = Enum.Font.GothamBold, TextSize = 13, TextColor3 = C.WHITE,
        BorderSizePixel = 0, ZIndex = 8, AutoButtonColor = true }, parent)
    Corner(b, 8)
    if accent then Stroke(b) end
    Track(b.Activated:Connect(function()
        if cb then
            local okCb, errCb = pcall(cb)
            if not okCb then warn("[Neo Menu] loi nut: " .. tostring(errCb)) end
        end
    end))
    return b
end

local function MakeToggle(parent, text, initial, y, cb)
    local hold = New("Frame", { Size = UDim2.new(1, -16, 0, 26), Position = UDim2.new(0, 8, 0, y),
        BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 7 }, parent)
    New("TextLabel", { Size = UDim2.new(1, -58, 1, 0), BackgroundTransparency = 1,
        Font = Enum.Font.Gotham, TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left,
        TextColor3 = C.TEXT, Text = text, ZIndex = 8 }, hold)
    local sw = New("TextButton", { Size = UDim2.fromOffset(44, 22),
        Position = UDim2.new(1, -48, 0.5, 0), AnchorPoint = Vector2.new(0, 0.5),
        BackgroundColor3 = initial and ACCENT or C.SURFACE2, Text = "", BorderSizePixel = 0,
        ZIndex = 8, AutoButtonColor = false }, hold)
    Corner(sw, 11)
    local knob = New("Frame", { Size = UDim2.fromOffset(16, 16),
        Position = initial and UDim2.new(1, -19, 0.5, 0) or UDim2.new(0, 3, 0.5, 0),
        AnchorPoint = Vector2.new(0, 0.5), BackgroundColor3 = C.WHITE, BorderSizePixel = 0, ZIndex = 9 }, sw)
    Corner(knob, 8)
    local state = initial and true or false
    local api = {}
    local function set(v, fire)
        state = v and true or false
        sw.BackgroundColor3 = state and ACCENT or C.SURFACE2
        knob.Position = state and UDim2.new(1, -19, 0.5, 0) or UDim2.new(0, 3, 0.5, 0)
        if fire and cb then pcall(cb, state) end
    end
    function api.Get() return state end
    function api.Set(v, fire) set(v, fire) end
    Track(sw.Activated:Connect(function() set(not state, true) end))
    return api
end

local function MakeDraggable(frame, handle, onTap, onDragEnd)
    handle = handle or frame
    local dragging, dragInput, startPos, startFrame, moved = false, nil, nil, nil, 0
    Track(handle.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1
            or input.UserInputType == Enum.UserInputType.Touch then
            dragging, dragInput = true, input
            startPos, startFrame, moved = input.Position, frame.Position, 0
            Track(input.Changed:Connect(function()
                if input.UserInputState == Enum.UserInputState.End then
                    dragging = false
                    if onTap and moved < 10 then pcall(onTap) end
                    if onDragEnd then pcall(onDragEnd, moved) end
                end
            end))
        end
    end))
    Track(UserInputService.InputChanged:Connect(function(input)
        if dragging and input == dragInput then
            local delta = input.Position - startPos
            moved = math.max(moved, math.abs(delta.X) + math.abs(delta.Y))
            frame.Position = UDim2.new(startFrame.X.Scale, startFrame.X.Offset + delta.X,
                startFrame.Y.Scale, startFrame.Y.Offset + delta.Y)
        end
    end))
end

-- ---------- Log ----------
local LogFrame = New("ScrollingFrame", { Name = "Log", Position = UDim2.new(0, 8, 0, 336),
    Size = UDim2.new(1, -16, 0, 84), BackgroundColor3 = Color3.fromRGB(9, 10, 16),
    BorderSizePixel = 0, ScrollBarThickness = 4, AutomaticCanvasSize = Enum.AutomaticSize.Y,
    CanvasSize = UDim2.new(0, 0, 0, 0), ZIndex = 6 }, PageEditor)
Corner(LogFrame, 8)
New("UIListLayout", { Padding = UDim.new(0, 2), SortOrder = Enum.SortOrder.LayoutOrder }, LogFrame)
New("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8),
    PaddingTop = UDim.new(0, 6), PaddingBottom = UDim.new(0, 6) }, LogFrame)
local LogLines, logSeq = {}, 0
local function Log(msg, kind)
    local color = C.TEXT
    if kind == "ok" then color = C.OK elseif kind == "err" then color = C.ERR
    elseif kind == "warn" then color = C.WARN end
    logSeq = logSeq + 1
    local lbl = New("TextLabel", { Size = UDim2.new(1, 0, 0, 16), BackgroundTransparency = 1,
        Font = Enum.Font.Code, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left,
        AutomaticSize = Enum.AutomaticSize.Y, TextColor3 = color, Text = tostring(msg),
        LayoutOrder = logSeq, ZIndex = 7 }, LogFrame)
    LogLines[#LogLines + 1] = lbl
    while #LogLines > 100 do
        local old = table.remove(LogLines, 1)
        if old then pcall(function() old:Destroy() end) end
    end
    task.defer(function()
        pcall(function() LogFrame.CanvasPosition = Vector2.new(0, LogFrame.AbsoluteCanvasSize.Y) end)
    end)
end

-- ---------- Editor widgets ----------
local UrlBox = New("TextBox", { Position = UDim2.new(0, 8, 0, 6), Size = UDim2.new(1, -16, 0, 28),
    BackgroundColor3 = C.SURFACE, PlaceholderText = "Dan link raw .lua (de trong = chay code o duoi)...",
    Font = Enum.Font.Code, TextSize = 13, TextColor3 = C.TEXT, PlaceholderColor3 = C.MUTED,
    TextXAlignment = Enum.TextXAlignment.Left, BorderSizePixel = 0, ClearTextOnFocus = false, ZIndex = 7 }, PageEditor)
Corner(UrlBox, 8); Stroke(UrlBox)

local CodeBox = New("TextBox", { Position = UDim2.new(0, 8, 0, 40), Size = UDim2.new(1, -16, 0, 104),
    BackgroundColor3 = Color3.fromRGB(9, 10, 16), MultiLine = true, TextWrapped = true,
    PlaceholderText = "-- Dan script vao day...\n-- Script dai tai tu URL chi hien xem truoc, Execute van dung ban day du.",
    Font = Enum.Font.Code, TextSize = 13, TextColor3 = C.TEXT, PlaceholderColor3 = C.MUTED,
    TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top,
    BorderSizePixel = 0, ClearTextOnFocus = false, ZIndex = 7 }, PageEditor)
Corner(CodeBox, 8); Stroke(CodeBox)

local CounterLabel = New("TextLabel", { Position = UDim2.new(0, 8, 0, 148),
    Size = UDim2.new(1, -16, 0, 14), BackgroundTransparency = 1, Font = Enum.Font.Code,
    TextSize = 11, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = C.MUTED,
    Text = "0 ky tu", ZIndex = 7 }, PageEditor)

local FullSource, FullPreview = nil, nil
local function EditorSource()
    local box = CodeBox.Text or ""
    if FullSource ~= nil and box == FullPreview then return FullSource end
    return box
end
local function UpdateCounter()
    local src = EditorSource()
    CounterLabel.Text = string.format("%d ky tu • %d dong%s", #src, Core.CountLines(src),
        (#src > #(CodeBox.Text or "")) and " (ban day du)" or "")
end
local function LoadIntoEditor(src, origin)
    src = Core.Normalize(src) or ""
    FullSource = src
    local preview, cut = Core.Preview(src, 4000)
    FullPreview = preview
    CodeBox.Text = preview
    UpdateCounter()
    Log(string.format("Da nap (%s): %d ky tu, %d dong%s", origin or "editor", #src,
        Core.CountLines(src), cut and " - o nhap chi hien xem truoc" or ""))
end
Track(CodeBox.FocusLost:Connect(function() pcall(UpdateCounter) end))

-- ---------- Chay script ----------
local OptBocMaHoa = true
local OptChunked = true
local function RunOpts()
    return { fetch = FetchRaw, maxUnwrap = OptBocMaHoa and NEO_CONFIG.MAX_UNWRAP or 0,
        useChunks = OptChunked, chunkThreshold = NEO_CONFIG.CHUNK_THRESHOLD,
        chunkSize = NEO_CONFIG.CHUNK_SIZE }
end
local function RunSourceUI(src, label)
    if type(src) ~= "string" or Trim(src) == "" then
        Log("Chua co script de chay. Dan code hoac dien link truoc da.", "err")
        return
    end
    Log("Dang chay [" .. tostring(label or "editor") .. "] (" .. #src .. " bytes)...")
    local t0 = os.clock()
    local ok, err, steps = Core.RunSource(src, RunOpts())
    local ms = math.floor((os.clock() - t0) * 1000)
    if ok then
        Log(string.format("OK (%d ms) [%s]", ms, table.concat(steps or {}, " -> ")), "ok")
    else
        Log(string.format("LOI (%d ms): %s [%s]", ms, tostring(err),
            table.concat(steps or {}, " -> ")), "err")
    end
end

local NameBox -- tao o duoi; nut Xoa o tren dung bien nay qua closure
Btn(PageEditor, "▶ Execute", UDim2.new(0, 8, 0, 166), UDim2.new(0.34, -12, 0, 32), true, function()
    RunSourceUI(EditorSource(), "editor")
end)
Btn(PageEditor, "⚡ Execute URL", UDim2.new(0.34, 4, 0, 166), UDim2.new(0.34, -12, 0, 32), true, function()
    local url = Trim(UrlBox.Text or "")
    if url == "" then Log("Chua dien link o o URL phia tren.", "err"); return end
    task.spawn(function()
        Log("Dang tai: " .. url)
        local content, err = FetchRaw(url)
        if not content then Log("Tai that bai: " .. tostring(err), "err"); return end
        LoadIntoEditor(content, "URL")
        RunSourceUI(content, "URL")
    end)
end)
Btn(PageEditor, "🗑 Xoa", UDim2.new(0.68, 8, 0, 166), UDim2.new(0.32, -16, 0, 32), false, function()
    FullSource, FullPreview = nil, nil
    CodeBox.Text = ""; UrlBox.Text = ""; NameBox.Text = ""
    UpdateCounter()
    Log("Da xoa editor.")
end)

-- ---------- O nhap ten + luu script ----------
NameBox = New("TextBox", { Position = UDim2.new(0, 8, 0, 204), Size = UDim2.new(0.62, -14, 0, 30),
    BackgroundColor3 = C.SURFACE, PlaceholderText = "Ten script de luu (vd: hub_blox_fruit)...",
    Font = Enum.Font.Gotham, TextSize = 13, TextColor3 = C.TEXT, PlaceholderColor3 = C.MUTED,
    TextXAlignment = Enum.TextXAlignment.Left, BorderSizePixel = 0, ClearTextOnFocus = false, ZIndex = 7 }, PageEditor)
Corner(NameBox, 8); Stroke(NameBox)

local LuuScriptTheoTen -- dinh nghia o phan Saved phia duoi; khai bao som de nut nay nhin thay
Btn(PageEditor, "💾 Luu kem ten", UDim2.new(0.62, 2, 0, 204), UDim2.new(0.38, -14, 0, 30), true, function()
    LuuScriptTheoTen()
end)

Btn(PageEditor, "🌐 Tai URL", UDim2.new(0, 8, 0, 240), UDim2.new(0.34, -12, 0, 28), false, function()
    local url = Trim(UrlBox.Text or "")
    if url == "" then Log("Chua dien link o o URL.", "err"); return end
    task.spawn(function()
        local content, err = FetchRaw(url)
        if not content then Log("Tai that bai: " .. tostring(err), "err"); return end
        LoadIntoEditor(content, "URL")
    end)
end)
Btn(PageEditor, "🔓 Boc ma hoa", UDim2.new(0.34, 4, 0, 240), UDim2.new(0.33, -12, 0, 28), false, function()
    task.spawn(function()
        local src = EditorSource()
        if Trim(src) == "" then Log("Chua co script.", "err"); return end
        local candidate, steps = Core.UnwrapAll(src, RunOpts())
        if candidate and candidate ~= Core.Normalize(src) then
            LoadIntoEditor(candidate, "sau khi boc ma hoa")
            Log("Da boc: " .. table.concat(steps, " -> "), "ok")
        else
            Log("Khong thay wrapper nao o lop ngoai cung (script ma hoa ben trong van chay binh thuong).", "warn")
        end
    end)
end)
Btn(PageEditor, "🌐 Test mang", UDim2.new(0.67, 8, 0, 240), UDim2.new(0.33, -16, 0, 28), false, function()
    task.spawn(function()
        local url = "https://raw.githubusercontent.com/mncuadaigmailcom/taodepzai/main/key-system.lua"
        local content, err = FetchRaw(url)
        if content then Log(string.format("Mang OK: tai duoc %d bytes.", #content), "ok")
        else Log("Mang loi: " .. tostring(err), "err") end
    end)
end)

local ToggleBoc = MakeToggle(PageEditor, "Tu dong boc ma hoa nhieu lop", OptBocMaHoa, 274, function(v)
    OptBocMaHoa = v
end)
local ToggleChunk = MakeToggle(PageEditor, "Script dai: chay theo chunked", OptChunked, 302, function(v)
    OptChunked = v
end)

-- ---------- Script da luu ----------
local THU_MUC = "neo-menu-scripts"
local SavedList = {}
local SavedRows = {}

New("TextLabel", { Position = UDim2.new(0, 8, 0, 8), Size = UDim2.new(1, -16, 0, 20),
    BackgroundTransparency = 1, Font = Enum.Font.GothamBold, TextSize = 14,
    TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = C.TEXT, ZIndex = 7,
    Text = "Script cua ban da luu" }, PageSaved)

local SavedFrame = New("ScrollingFrame", { Name = "SavedList", Position = UDim2.new(0, 8, 0, 34),
    Size = UDim2.new(1, -16, 1, -42), BackgroundColor3 = C.SURFACE, BorderSizePixel = 0,
    ScrollBarThickness = 4, AutomaticCanvasSize = Enum.AutomaticSize.Y,
    CanvasSize = UDim2.new(0, 0, 0, 0), ZIndex = 6 }, PageSaved)
Corner(SavedFrame, 8)
New("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, SavedFrame)
New("UIPadding", { PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6),
    PaddingTop = UDim.new(0, 6), PaddingBottom = UDim.new(0, 6) }, SavedFrame)

local MoScriptDaLuu, ChayScriptDaLuu, XoaScriptDaLuu
local function RefreshSavedUI()
    for _, row in ipairs(SavedRows) do pcall(function() row:Destroy() end) end
    SavedRows = {}
    if #SavedList == 0 then
        local lbl = New("TextLabel", { Size = UDim2.new(1, -4, 0, 34), BackgroundTransparency = 1,
            Font = Enum.Font.Gotham, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left,
            TextWrapped = true, TextColor3 = C.MUTED, LayoutOrder = 1, ZIndex = 7,
            Text = "Chua co script nao. Sang tab Editor, go ten o o \"Ten script de luu\" roi bam \"Luu kem ten\"." }, SavedFrame)
        SavedRows[#SavedRows + 1] = lbl
        return
    end
    for i, entry in ipairs(SavedList) do
        local row = New("Frame", { Size = UDim2.new(1, -4, 0, 40), BackgroundColor3 = C.SURFACE2,
            BorderSizePixel = 0, LayoutOrder = i, ZIndex = 7 }, SavedFrame)
        Corner(row, 8)
        SavedRows[#SavedRows + 1] = row
        New("TextLabel", { Position = UDim2.new(0, 10, 0, 0), Size = UDim2.new(1, -212, 1, 0),
            BackgroundTransparency = 1, Font = Enum.Font.GothamBold, TextSize = 13,
            TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = C.TEXT, ZIndex = 8,
            Text = tostring(entry.name) }, row)
        Btn(row, "Chay", UDim2.new(1, -198, 0, 6), UDim2.fromOffset(60, 28), true, function()
            ChayScriptDaLuu(entry)
        end)
        Btn(row, "Mo", UDim2.new(1, -132, 0, 6), UDim2.fromOffset(60, 28), false, function()
            MoScriptDaLuu(entry)
        end)
        Btn(row, "Xoa", UDim2.new(1, -66, 0, 6), UDim2.fromOffset(60, 28), false, function()
            XoaScriptDaLuu(entry)
        end)
    end
end

local function LaySourceEntry(entry)
    if type(entry.source) == "string" and entry.source ~= "" then return entry.source end
    local rf = EnvFn("readfile")
    if rf and entry.path then
        local okR, res = pcall(rf, entry.path)
        if okR and type(res) == "string" then
            entry.source = res
            return res
        end
    end
    return nil
end

MoScriptDaLuu = function(entry)
    local src = LaySourceEntry(entry)
    if not src then
        Log("Khong doc duoc '" .. tostring(entry.name) .. "' (thieu readfile hoac file da bi xoa).", "err")
        return nil
    end
    LoadIntoEditor(src, "da luu: " .. tostring(entry.name))
    NameBox.Text = entry.name
    SwitchPage(PageEditor)
    return src
end

ChayScriptDaLuu = function(entry)
    local src = MoScriptDaLuu(entry)
    if src then RunSourceUI(src, "da luu: " .. tostring(entry.name)) end
end

XoaScriptDaLuu = function(entry)
    local df = EnvFn("delfile")
    if df and entry.path then pcall(df, entry.path) end
    for i, e in ipairs(SavedList) do
        if e == entry then table.remove(SavedList, i) break end
    end
    RefreshSavedUI()
    Log("Da xoa '" .. tostring(entry.name) .. "'.")
end

LuuScriptTheoTen = function()
    local tenSan = Core.SanitizeName(NameBox.Text or "")
    if not tenSan then
        Log("Ten script khong hop le: nhap chu/so/gach_duoi, khong de trong.", "err")
        return
    end
    local src = EditorSource()
    if Trim(src) == "" then
        Log("Chua co script trong editor de luu.", "err")
        return
    end
    local path = THU_MUC .. "/" .. tenSan .. ".lua"
    local ghiDuoc = false
    local wf = EnvFn("writefile")
    if wf then
        pcall(function()
            local mf = EnvFn("makefolder")
            if mf then mf(THU_MUC) end
        end)
        local okW, errW = pcall(wf, path, src)
        ghiDuoc = okW and true or false
        if not okW then Log("Luu file loi: " .. tostring(errW), "err") end
    end
    local found = nil
    for _, e in ipairs(SavedList) do if e.name == tenSan then found = e end end
    if found then
        found.path, found.source = path, src
    else
        SavedList[#SavedList + 1] = { name = tenSan, path = path, source = src }
    end
    RefreshSavedUI()
    if ghiDuoc then
        Log("Da luu '" .. tenSan .. "' (" .. #src .. " bytes) vao " .. path, "ok")
    else
        Log("Da luu tam '" .. tenSan .. "' trong phien nay (executor khong co writefile).", "warn")
    end
    SwitchPage(PageSaved) -- hien danh sach ngay de thay ket qua
end

local function NapDanhSachDaLuu()
    task.spawn(function()
        local lf = EnvFn("listfiles")
        if lf then
            local okL, res = pcall(lf, THU_MUC)
            if okL and type(res) == "table" then
                local seen = {}
                for _, e in ipairs(SavedList) do seen[e.name] = true end
                for _, path in ipairs(res) do
                    if type(path) == "string" and path:sub(-4) == ".lua" then
                        local ten = path:match("([^/\\]+)%.lua$")
                        local san = ten and Core.SanitizeName(ten) or nil
                        if san and not seen[san] then
                            seen[san] = true
                            SavedList[#SavedList + 1] = { name = san, path = path, source = nil }
                        end
                    end
                end
            end
        end
        RefreshSavedUI()
        if #SavedList > 0 then
            Log("Tim thay " .. #SavedList .. " script da luu o tab Saved.", "ok")
        end
    end)
end

-- ---------- Hub ----------
local HubSearch = New("TextBox", { Position = UDim2.new(0, 8, 0, 8), Size = UDim2.new(1, -16, 0, 28),
    BackgroundColor3 = C.SURFACE, PlaceholderText = "Tim script theo ten/game (Enter de loc)...",
    Font = Enum.Font.Gotham, TextSize = 13, TextColor3 = C.TEXT, PlaceholderColor3 = C.MUTED,
    BorderSizePixel = 0, ClearTextOnFocus = false, ZIndex = 7 }, PageHub)
Corner(HubSearch, 8); Stroke(HubSearch)

local HubListFrame = New("ScrollingFrame", { Position = UDim2.new(0, 8, 0, 42),
    Size = UDim2.new(1, -16, 1, -50), BackgroundTransparency = 1, BorderSizePixel = 0,
    ScrollBarThickness = 4, AutomaticCanvasSize = Enum.AutomaticSize.Y,
    CanvasSize = UDim2.new(0, 0, 0, 0), ZIndex = 6 }, PageHub)
New("UIListLayout", { Padding = UDim.new(0, 7), SortOrder = Enum.SortOrder.LayoutOrder }, HubListFrame)
New("UIPadding", { PaddingBottom = UDim.new(0, 8) }, HubListFrame)

local HubRows = {}
for idx, entry in ipairs(NEO_CONFIG.SCRIPT_HUB) do
    local row = New("Frame", { Size = UDim2.new(1, -4, 0, 56), BackgroundColor3 = C.SURFACE,
        BorderSizePixel = 0, LayoutOrder = idx, ZIndex = 7 }, HubListFrame)
    Corner(row, 10); Stroke(row)
    New("TextLabel", { Position = UDim2.new(0, 10, 0, 5), Size = UDim2.new(1, -150, 0, 19),
        BackgroundTransparency = 1, Font = Enum.Font.GothamBold, TextSize = 13,
        TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = C.TEXT, ZIndex = 8,
        Text = tostring(entry.ten or ("Script " .. idx)) }, row)
    New("TextLabel", { Position = UDim2.new(0, 10, 0, 26), Size = UDim2.new(1, -150, 0, 24),
        BackgroundTransparency = 1, Font = Enum.Font.Gotham, TextSize = 11,
        TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = true, TextColor3 = C.MUTED,
        ZIndex = 8, Text = tostring(entry.game or "") }, row)
    Btn(row, "▶ Chay", UDim2.new(1, -70, 0, 7), UDim2.fromOffset(62, 42), true, function()
        SwitchPage(PageEditor)
        if type(entry.code) == "string" and entry.code ~= "" then
            LoadIntoEditor(entry.code, tostring(entry.ten))
            RunSourceUI(entry.code, tostring(entry.ten))
        elseif type(entry.link) == "string" and Trim(entry.link) ~= "" then
            task.spawn(function()
                local content, err = FetchRaw(Trim(entry.link))
                if not content then Log("Tai that bai: " .. tostring(err), "err"); return end
                LoadIntoEditor(content, tostring(entry.ten))
                RunSourceUI(content, tostring(entry.ten))
            end)
        else
            Log("Muc Hub nay chua co link/code. Sua SCRIPT_HUB o dau file.", "err")
        end
    end)
    Btn(row, "Copy", UDim2.new(1, -140, 0, 7), UDim2.fromOffset(62, 42), false, function()
        local text = (type(entry.code) == "string" and entry.code ~= "") and entry.code or entry.link
        if type(text) ~= "string" or text == "" then
            Log("Muc Hub nay khong co gi de copy.", "warn"); return
        end
        if CopyText(text) then
            Log("Da copy link/code cua muc Hub.", "ok")
        elseif entry.link then
            UrlBox.Text = entry.link
            Log("Khong co clipboard: da dien link vao o URL o tab Editor.", "warn")
        end
    end)
    HubRows[#HubRows + 1] = { row = row, entry = entry }
end
Track(HubSearch.FocusLost:Connect(function()
    local q = string.lower(Trim(HubSearch.Text or ""))
    for _, item in ipairs(HubRows) do
        local hay = string.lower(tostring(item.entry.ten or "") .. " " .. tostring(item.entry.game or ""))
        item.row.Visible = (q == "") or (hay:find(q, 1, true) ~= nil)
    end
end))

-- ---------- Nut noi + keo tha + dung lai ----------
local FloatBtn = New("TextButton", { Name = "NeoFloat", Size = UDim2.fromOffset(54, 54),
    Position = UDim2.new(1, -72, 1, -92), BackgroundColor3 = ACCENT, Text = "NEO",
    Font = Enum.Font.GothamBold, TextSize = 14, TextColor3 = C.WHITE, BorderSizePixel = 0,
    ZIndex = 20, AutoButtonColor = false }, Gui)
Corner(FloatBtn, 27); Stroke(FloatBtn)
New("UIGradient", { Color = ColorSequence.new(ColorKeypoint.new(0, ACCENT),
    ColorKeypoint.new(1, ACCENT2)), Rotation = 45 }, FloatBtn)

local FloatSuppUntil = 0
MakeDraggable(FloatBtn, FloatBtn, nil, function(moved)
    if moved >= 10 then FloatSuppUntil = os.clock() + 0.35 end
end)
Track(FloatBtn.Activated:Connect(function()
    if os.clock() < FloatSuppUntil then
        FloatSuppUntil = 0
        return
    end
    Main.Visible = not Main.Visible
    if Main.Visible then SwitchPage(CurrentPage or PageEditor) end
end))
MakeDraggable(Main, DragHandle, nil)

HeaderBtn("✖", 44, function() Main.Visible = false end)
HeaderBtn("—", 82, function() Main.Visible = false end)

if camera then
    Track(camera:GetPropertyChangedSignal("ViewportSize"):Connect(function()
        local v = camera.ViewportSize
        if v then
            local w, h = MenuSize(v)
            Main.Size = UDim2.fromOffset(w, h)
        end
    end))
end

local function XoaMenu()
    for _, c in ipairs(Conns) do pcall(function() c:Disconnect() end) end
    Conns = {}
    _G.__NeoMenuDestroy = nil
    _G.__NeoMenuGui = nil
    pcall(function() Gui:Destroy() end)
end
_G.__NeoMenuDestroy = XoaMenu

Btn(PageSaved, "✖ Xoa menu khoi game", UDim2.new(0, 8, 1, -38), UDim2.new(1, -16, 0, 30), false, function()
    XoaMenu()
end)

RefreshSavedUI()
UpdateCounter()
NapDanhSachDaLuu()
Log("Neo Menu v1.0 da san sang: dan script/link o tab Editor roi bam Execute.", "ok")

end) -- ket thuc pcall dung GUI

if not __buildOk then
    _G.__NeoMenuBuildError = tostring(__buildErr)
    warn("[Neo Menu] Loi dung GUI: " .. tostring(__buildErr))
    pcall(function()
        local hop = Instance.new("Frame")
        hop.Size = UDim2.fromOffset(420, 110)
        hop.Position = UDim2.fromScale(0.5, 0.5)
        hop.AnchorPoint = Vector2.new(0.5, 0.5)
        hop.BackgroundColor3 = Color3.fromRGB(180, 40, 40)
        hop.BorderSizePixel = 0
        hop.Parent = Gui
        local chu = Instance.new("TextLabel")
        chu.Size = UDim2.new(1, -16, 1, -16)
        chu.Position = UDim2.new(0, 8, 0, 8)
        chu.BackgroundTransparency = 1
        chu.TextColor3 = Color3.fromRGB(255, 255, 255)
        chu.Font = Enum.Font.GothamBold
        chu.TextSize = 14
        chu.TextWrapped = true
        chu.Text = "Neo Menu loi khi dung giao dien (v1.0):\n" .. tostring(__buildErr):sub(1, 300)
        chu.Parent = hop
    end)
end

return Core
