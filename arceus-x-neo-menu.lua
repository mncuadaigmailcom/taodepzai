--[[
    NEO MENU - menu executor kieu Arceus X Neo (clone UI viet lai tu dau)
    --------------------------------------------------------------------------------
    Day KHONG phai ban chinh thuc cua SPDM Team va khong dung logo/asset cua
    Arceus X. Day la menu tu viet cho executor ca nhan (Arceus X, Delta, Codex,
    tren Delta chi can loadstring + HttpGet), gom:
      - Nut noi keo tha (drag) mo/an menu, tab Home / Script Hub / Editor / Settings
      - Editor chay script dan tay, chay tu URL, luu/mo file neu executor co
        readfile/writefile, log loi co so dong trong 1 man hinh
      - Chay duoc script DAI: script tai tu URL/file duoc giu nguyen trong bien
        nho, o nhap chi hien ban xem truoc; che do Chunked cat script thanh
        nhieu manh roi ghep + loadstring o luc chay (xem Core.BuildChunkedLoader)
      - Chay duoc script DA MA HOA nhieu lop binh thuong gap: boc cac lop
        loadstring(game:HttpGet(url))(), loadstring("...")(), string.char(...),
        chuoi escape \xHH / \DDD / \u{...}, blob base64, blob hex bien, toi da
        8 lop. Neu boc loi hoac khong chac chan thi tu dong quay ve chay
        nguyen ban goc - khong am tham sua code roi chay sai.

    Cach chay trong game (executor):
      1) Dan toan bo file nay vao executor roi Execute, hoac
      2) loadstring(game:HttpGet("LINK_RAW_CUA_FILE_NAY"))()
         (dien LINK_RAW_CUA_FILE_NAY vao NEO_CONFIG.SELF_RAW_URL o duoi de
          nut Reload + nut Copy loadstring hoat dong)

    Test khong can Roblox:  python3 tests/neo_menu_core_test.py   (can: pip install lupa)
    Phan Core (thuan Lua) nam o tren; khong co moi truong Roblox thi file
    chi dinh nghia Core roi return, khong dung GUI - nho vay moi test duoc.
]]

-- ============================================================================
-- CAU HINH (sua o day)
-- ============================================================================
local NEO_CONFIG = {
    TEN_MENU = "ARCEUS X NEO",
    TEN_PHU = "Neo Menu clone - chay script dai & da ma hoa",
    VERSION = "2.3-clone.1",
    SELF_RAW_URL = "https://raw.githubusercontent.com/mncuadaigmailcom/taodepzai/main/arceus-x-neo-menu.lua",
    -- ^ LINK SCRIPT cho Delta: loadstring(game:HttpGet(SELF_RAW_URL))()
    --   (chi mo duoc sau khi file nay da nam tren nhanh main cua repo)
    TEST_URL = "https://raw.githubusercontent.com/mncuadaigmailcom/taodepzai/main/key-system.lua",
    CHUNK_THRESHOLD = 100000,          -- script dai hon nguong nay thi mac dinh di duong chunked
    CHUNK_SIZE = 8000,                 -- moi manh khi cat script dai
    MAX_UNWRAP = 8,                    -- so lop ma hoa boc duoc toi da
    MAX_LOG = 120,                     -- so dong log toi da giu trong menu
    EDITOR_PREVIEW = 6000,             -- do dai ban xem truoc hien trong o editor
    SCRIPT_HUB = {
        { ten = "taodepzai Hub (script.js)", game = "Script chinh cua repo nay - file dai ~600KB",
          link = "https://raw.githubusercontent.com/mncuadaigmailcom/taodepzai/main/script.js" },
        { ten = "Demo chay tai cho", game = "Demo - khong can mang",
          code = "print('[Neo Menu] Demo script da chay thanh cong!')" },
        -- Them script cua ban o day, vi du:
        -- { ten = "Ten script", game = "Ten game",
        --   link = "https://raw.githubusercontent.com/<user>/<repo>/<branch>/script.lua" },
        -- { ten = "Script dan san trong code", game = "Test", code = "print('hi')" },
    },
}

-- ============================================================================
-- CORE thuan Lua: xu ly/chay script dai + script da ma hoa. Khong dung Roblox API.
-- ============================================================================
local Core = { config = NEO_CONFIG, version = NEO_CONFIG.VERSION }
local unpackFn = table.unpack or unpack

local function Trim(s)
    return (s:gsub("^%s+", ""):gsub("%s+$", ""))
end
Core.Trim = Trim

local function Utf8Encode(cp)
    if type(cp) ~= "number" or cp < 0 or cp > 0x10FFFF then return nil end
    if cp < 0x80 then
        return string.char(cp)
    elseif cp < 0x800 then
        return string.char(0xC0 + math.floor(cp / 64), 0x80 + (cp % 64))
    elseif cp < 0x10000 then
        return string.char(0xE0 + math.floor(cp / 4096), 0x80 + (math.floor(cp / 64) % 64), 0x80 + (cp % 64))
    end
    return string.char(0xF0 + math.floor(cp / 262144), 0x80 + (math.floor(cp / 4096) % 64),
        0x80 + (math.floor(cp / 64) % 64), 0x80 + (cp % 64))
end

-- Giai cac escape kieu Lua: \DDD (1-3 chu so), \xHH, \u{...}, \n \t \\ \" \' \z...
-- Tra ve nil neu co escape la (de caller biet ma khong dung duoc, quay ve ban goc).
local function DecodeLuaEscapes(s)
    if type(s) ~= "string" then return nil end
    local out, i, n = {}, 1, #s
    local donGian = { n = "\n", t = "\t", r = "\r", a = "\a", b = "\b", f = "\f", v = "\v",
        ["\\"] = "\\", ['"'] = '"', ["'"] = "'", ["\n"] = "\n" }
    while i <= n do
        local c = s:sub(i, i)
        if c ~= "\\" then
            out[#out + 1] = c
            i = i + 1
        else
            local d = s:sub(i + 1, i + 1)
            if d == "" then return nil end
            if d:match("^%d$") then
                local j, digits = i + 1, ""
                while j <= n and #digits < 3 and s:sub(j, j):match("^%d$") do
                    digits = digits .. s:sub(j, j)
                    j = j + 1
                end
                local v = tonumber(digits)
                if not v or v > 255 then return nil end
                out[#out + 1] = string.char(v)
                i = j
            elseif d == "x" or d == "X" then
                local hex = s:sub(i + 2, i + 3)
                if #hex < 2 or not hex:match("^%x%x$") then return nil end
                out[#out + 1] = string.char(tonumber(hex, 16))
                i = i + 4
            elseif d == "u" then
                if s:sub(i + 2, i + 2) ~= "{" then return nil end
                local dong = s:find("}", i + 3, true)
                if not dong then return nil end
                local hex = s:sub(i + 3, dong - 1)
                if #hex == 0 or not hex:match("^%x+$") then return nil end
                local enc = Utf8Encode(tonumber(hex, 16))
                if not enc then return nil end
                out[#out + 1] = enc
                i = dong + 1
            elseif d == "z" then
                local j = i + 2
                while j <= n and s:sub(j, j):match("^%s$") do j = j + 1 end
                i = j
            else
                local v = donGian[d]
                if v == nil then return nil end
                out[#out + 1] = v
                i = i + 2
            end
        end
    end
    return table.concat(out)
end
Core.DecodeLuaEscapes = DecodeLuaEscapes

-- Tao 1 literal chuoi Lua an toan tu chuoi bat ky (dung cho chunked loader):
-- escape " \ va ky tu dieu khien/thua 127 thanh \DDD luon 3 chu so de byte
-- ke tiep la chu so khong bi " nuot" mat.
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

-- Doc 1 literal chuoi ("...", '...', [[...]]) tai vi tri pos.
-- Tra ve: noi dung da giai escape (long string thi nguyen ban), vi tri sau literal.
local function ParseStringLiteralAt(s, pos)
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
                local decoded = DecodeLuaEscapes(table.concat(raw))
                if decoded == nil then return nil end
                return decoded, i + 1
            elseif c == "\n" then
                return nil -- chuoi ngan chua xuong dong = chua dong hoa
            else
                raw[#raw + 1] = c
                i = i + 1
            end
        end
        return nil
    elseif q == "[" then
        local j, level = pos + 1, 0
        while s:sub(j, j) == "=" do level = level + 1; j = j + 1 end
        if s:sub(j, j) ~= "[" then return nil end
        local dong = "]" .. string.rep("=", level) .. "]"
        local batDau = j + 1
        local viTriDong = s:find(dong, batDau, true)
        if not viTriDong then return nil end
        local content = s:sub(batDau, viTriDong - 1)
        if content:sub(1, 1) == "\n" then content = content:sub(2) end -- Lua bo \n dau long string
        return content, viTriDong + #dong
    end
    return nil
end
Core.ParseStringLiteralAt = ParseStringLiteralAt

-- Base64 (chuan + url-safe, co/khong padding)
local B64_VAL = {}
do
    local bang = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
    for i = 1, #bang do B64_VAL[bang:sub(i, i)] = i - 1 end
    B64_VAL["-"] = 62
    B64_VAL["_"] = 63
end
local function Base64Decode(s)
    if type(s) ~= "string" then return nil end
    s = s:gsub("%s+", "")
    if s == "" then return nil end
    local pad = 0
    while s:sub(-1) == "=" do pad = pad + 1; s = s:sub(1, -2) end
    if pad > 2 or #s % 4 == 1 then return nil end
    for i = 1, #s do if B64_VAL[s:sub(i, i)] == nil then return nil end end
    while #s % 4 ~= 0 do s = s .. "=" end
    local out = {}
    for i = 1, #s, 4 do
        local c1, c2 = s:sub(i, i), s:sub(i + 1, i + 1)
        local c3, c4 = s:sub(i + 2, i + 2), s:sub(i + 3, i + 3)
        local v1, v2 = B64_VAL[c1] or 0, B64_VAL[c2] or 0
        local v3, v4 = B64_VAL[c3] or 0, B64_VAL[c4] or 0
        local n = v1 * 262144 + v2 * 4096 + v3 * 64 + v4
        out[#out + 1] = string.char(math.floor(n / 65536) % 256)
        if c3 ~= "=" then out[#out + 1] = string.char(math.floor(n / 256) % 256) end
        if c4 ~= "=" then out[#out + 1] = string.char(n % 256) end
    end
    if not unpackFn then return nil end
    local pack = { pcall(unpackFn, out) }
    if not pack[1] then return nil end
    table.remove(pack, 1)
    return table.concat(pack)
end
Core.Base64Decode = Base64Decode

local function Base64Encode(s)
    if type(s) ~= "string" then return nil end
    local bang = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
    local out = {}
    for i = 1, #s, 3 do
        local a = s:byte(i)
        local b, c = s:byte(i + 1), s:byte(i + 2)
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

local function Normalize(s)
    if type(s) ~= "string" then return nil end
    if s:sub(1, 3) == "\239\187\191" then s = s:sub(4) end -- BOM UTF-8 hay lam script dau tien loi
    s = s:gsub("\r\n", "\n"):gsub("\r", "\n")
    return Trim(s)
end
Core.Normalize = Normalize

local TU_KHOA = { "local", "function", "end", "if", "then", "else", "elseif", "for", "while",
    "do", "return", "game", "workspace", "script", "Instance", "Color3", "Vector3", "UDim2",
    "Enum", "print", "warn", "task", "math", "string", "table", "pairs", "ipairs", "loadstring",
    "HttpGet", "and", "or", "not", "nil", "true", "false", "in", "break", "repeat", "until" }
-- Doan da giai ma co trong giong Lua khong? Dung de chap nhan blob base64/hex:
-- diem >=2 (tu khoa + dau '=' / '(') va khong chua ky tu dieu khien la.
local function IsPlausibleLua(s)
    if type(s) ~= "string" or s == "" then return false end
    local xau = 0
    for i = 1, #s do
        local b = s:byte(i)
        if b < 9 or (b > 13 and b < 32) or b == 127 then xau = xau + 1 end
    end
    if xau / #s > 0.02 then return false end
    local dem = " " .. s .. " "
    local score = 0
    for _, kw in ipairs(TU_KHOA) do
        if dem:find("%W" .. kw .. "%W") then score = score + 1 end
    end
    if s:find("=", 1, true) then score = score + 1 end
    if s:find("(", 1, true) then score = score + 1 end
    return score >= 2
end
Core.IsPlausibleLua = IsPlausibleLua

-- Cat chuoi dai thanh nhieu manh <= chunkSize, uu tien cat o dau dong de de doc log.
-- Bao dam: table.concat(SplitChunks(s, n)) == s (ke ca khi 1 dong dai hon chunkSize
-- thi cat tho theo byte - ghep lai van nguyen ven tung byte UTF-8).
local function SplitChunks(s, chunkSize)
    if type(s) ~= "string" then return {} end
    chunkSize = math.floor(tonumber(chunkSize) or 8000)
    if chunkSize < 1 then chunkSize = 1 end
    local chunks, i, n = {}, 1, #s
    if n == 0 then return { "" } end
    while i <= n do
        if n - i + 1 <= chunkSize then
            chunks[#chunks + 1] = s:sub(i)
            break
        end
        local cuoiCuaSo = i + chunkSize - 1
        local catTai = cuoiCuaSo
        for j = cuoiCuaSo, i, -1 do
            if s:byte(j) == 10 then catTai = j; break end
        end
        chunks[#chunks + 1] = s:sub(i, catTai)
        i = catTai + 1
    end
    return chunks
end
Core.SplitChunks = SplitChunks

-- Dung 1 doan code loader: cat script thanh chunk literal nho, ghep lai trong
-- bo nho roi loadstring phan da ghep. Dung cho script dai khi executor/clipboard
-- ngat chuoi qua lon, va de mang trailer/kiem tra. Loader tu no cung nam duoc
-- trong Lua thuan (load) lan Luau (loadstring).
local function BuildChunkedLoader(s, chunkSize)
    if type(s) ~= "string" then return nil, 0 end
    local chunks = SplitChunks(s, chunkSize or NEO_CONFIG.CHUNK_SIZE)
    local parts = {}
    for i, ch in ipairs(chunks) do parts[i] = LuaQuote(ch) end
    local loader = "local __neo_src = " .. table.concat(parts, " .. ")
        .. "; local __neo_fn, __neo_err = (loadstring or load)(__neo_src)"
        .. "; if not __neo_fn then error(__neo_err) end; return __neo_fn()"
    return loader, #chunks
end
Core.BuildChunkedLoader = BuildChunkedLoader

local function CountLines(s)
    if type(s) ~= "string" or s == "" then return 0 end
    local _, dem = s:gsub("\n", "")
    return dem + 1
end
Core.CountLines = CountLines

local function Preview(s, maxLen)
    if type(s) ~= "string" then return "", false end
    maxLen = math.floor(tonumber(maxLen) or 6000)
    if maxLen < 1 then maxLen = 1 end
    if #s <= maxLen then return s, false end
    local cat = maxLen
    for j = maxLen, math.floor(maxLen * 0.5), -1 do
        if s:byte(j) == 10 then cat = j; break end
    end
    return s:sub(1, cat) .. "\n...[con " .. (#s - cat) .. " ky tu nua - bam Execute se dung ban day du]",
        true
end
Core.Preview = Preview

-- Lam sach ten script do nguoi dung go thanh ten file an toan: chi giu
-- chu/so/gach ngang/gach duoi, ky tu con lai (ke ca dau tieng Viet nhieu byte)
-- thanh "_", gon dau "_" lien tuc, bo dau/chuoi hai dau, toi da 48 ky tu.
local function SanitizeScriptName(name)
    if type(name) ~= "string" then return nil end
    local bai = {}
    local daCat = Trim(name)
    for i = 1, #daCat do
        local b = daCat:byte(i)
        local giu = (b >= 48 and b <= 57) or (b >= 65 and b <= 90) or (b >= 97 and b <= 122)
            or b == 45 or b == 95
        bai[#bai + 1] = giu and string.char(b) or "_"
    end
    local ten = (table.concat(bai):gsub("__+", "_"):gsub("^[-_]+", ""):gsub("[-_]+$", ""))
    if ten == "" then return nil end
    if #ten > 48 then ten = (ten:sub(1, 48):gsub("[-_]+$", "")) end
    if ten == "" then return nil end
    return ten
end
Core.SanitizeScriptName = SanitizeScriptName

-- ---------- Boc tung lop ma hoa (chi boc khi CHAC la wrapper ca script) ----------
local function Compact(s)
    return (s:gsub("%s+", ""))
end

local function ChiChuaKyTuWrapper(t, bang)
    if t == "" then return true end
    for i = 1, #t do
        local c = t:sub(i, i)
        local ok = false
        for _, k in ipairs(bang) do if c == k then ok = true; break end end
        if not ok and c:match("^%w$") then ok = true end
        if not ok then return false end
    end
    return true
end

local function HopSauLaWrapper(suffix)
    local t = Compact(suffix):gsub(";", "")
    if t == "" then return true end
    for i = 1, #t do
        local c = t:sub(i, i)
        if c ~= "(" and c ~= ")" then return false end
    end
    return true
end

local function HopTruocLoadstring(prefix)
    local t = Compact(prefix)
    if t == "" then return false end
    if not ChiChuaKyTuWrapper(t, { "(", ")", ":", "_" }) then return false end
    if t:find("loadstring", 1, true) then
        local cuoi = t:sub(-1)
        return cuoi == "(" or t == "loadstring" or t == "returnloadstring"
    end
    return false
end

local function FetchQuaOpts(opts, url)
    if type(opts) ~= "table" or type(opts.fetch) ~= "function" then return nil end
    local ok, res = pcall(opts.fetch, url)
    if ok and type(res) == "string" and res ~= "" then return res end
    return nil
end

-- loadstring(game:HttpGet("URL"))() / game:HttpGet("URL") lam ca script.
-- Tra ve them coHieu la "nhan ra wrapper nhung fetch khong duoc" de caller
-- DUNG boc lop khac (tranh boc nham cai URL thanh literal) ma quay ve ban goc.
local function PeelHttpGet(s, opts)
    local pos = s:find("HttpGet", 1, true)
    if not pos then return nil, nil, nil, false end
    local q1 = s:find('"', pos, true)
    local q2 = s:find("'", pos, true)
    local qpos = q1
    if q2 and (not qpos or q2 < qpos) then qpos = q2 end
    if not qpos then return nil, nil, nil, false end
    local url, sau = ParseStringLiteralAt(s, qpos)
    if not url or url == "" or not sau then return nil, nil, nil, false end
    local prefix = Compact(s:sub(1, pos - 1))
    local dungPrefix = prefix == "game:" or prefix == "returngame:"
        or ((prefix:find("loadstring", 1, true) ~= nil) and (prefix:sub(-1) == ":")
            and ChiChuaKyTuWrapper(prefix, { "(", ")", ":", "_" }))
    if not dungPrefix then return nil, nil, nil, false end
    if not HopSauLaWrapper(s:sub(sau)) then return nil, nil, nil, false end
    local doanGiua = Compact(s:sub(pos + 7, qpos - 1)) -- giua HttpGet va "(" cua URL
    if doanGiua ~= "" and doanGiua ~= "(" and doanGiua ~= "Async" and doanGiua ~= "Async(" then
        return nil, nil, nil, false
    end
    local noiDung = FetchQuaOpts(opts, url)
    if not noiDung then return nil, nil, nil, true end
    return noiDung, "httpget", url, true
end

local function PeelStringChar(s)
    local pos = s:find("string.char", 1, true)
    if not pos then return nil end
    local prefix = Compact(s:sub(1, pos - 1))
    if prefix ~= "" and not HopTruocLoadstring(s:sub(1, pos - 1)) and prefix ~= "return" then
        return nil
    end
    local mo = s:find("(", pos + 11, true)
    if not mo then return nil end
    if Compact(s:sub(pos + 11, mo - 1)) ~= "" then return nil end
    local dong = s:find(")", mo, true)
    if not dong then return nil end
    local trong = s:sub(mo + 1, dong - 1)
    if trong == "" or trong:find("[^%d,%s]") then return nil end
    if not HopSauLaWrapper(s:sub(dong + 1)) then return nil end
    local out = {}
    for so in trong:gmatch("%d+") do
        local v = tonumber(so)
        if not v or v > 255 then return nil end
        out[#out + 1] = string.char(v)
    end
    if #out == 0 then return nil end
    return table.concat(out), "string-char"
end

local function PeelLiteral(s)
    local viTri = {}
    local p1 = s:find('"', 1, true)
    local p2 = s:find("'", 1, true)
    local p3 = s:find("[[", 1, true)
    if p1 then viTri[#viTri + 1] = p1 end
    if p2 then viTri[#viTri + 1] = p2 end
    if p3 then viTri[#viTri + 1] = p3 end
    if #viTri == 0 then return nil end
    table.sort(viTri)
    local pos = viTri[1]
    local decoded, sau = ParseStringLiteralAt(s, pos)
    if not decoded or decoded == "" or not sau then return nil end
    local prefix = Compact(s:sub(1, pos - 1))
    local dungPrefix = prefix == "" or prefix == "("
        or HopTruocLoadstring(s:sub(1, pos - 1))
    if not dungPrefix then return nil end
    if not HopSauLaWrapper(s:sub(sau)) then return nil end
    return decoded, "string-literal"
end

local function PeelEscapedBlob(s)
    local t = Compact(s)
    if t == "" then return nil end
    local haiKyTuDau = t:sub(1, 2)
    if haiKyTuDau == "\\x" or haiKyTuDau == "\\X" then
        local conLai = (t:gsub("\\x%x%x", ""):gsub("\\X%x%x", ""))
        if conLai == "" then
            local d = DecodeLuaEscapes(t)
            if d then return d, "hex-escape" end
        end
        return nil
    end
    if t:sub(1, 1) == "\\" and t:sub(2, 2):match("^%d$") then
        local conLai = t:gsub("\\%d%d%d", ""):gsub("\\%d%d", ""):gsub("\\%d", "")
        if conLai == "" then
            local d = DecodeLuaEscapes(t)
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

-- Boc DUNG 1 lop neu ca script la wrapper da biet. Khong chac -> nil (an toan).
function Core.PeelOne(source, opts)
    opts = opts or {}
    if type(source) ~= "string" then return nil end
    local s = Normalize(source)
    if not s or s == "" then return nil end
    local r, kind, detail, nhanRa = PeelHttpGet(s, opts)
    if r then return r, kind, detail end
    if nhanRa then return nil end -- wrapper HttpGet nhung fetch khong duoc: dung tai day
    r, kind = PeelStringChar(s)
    if r then return r, kind end
    r, kind = PeelLiteral(s)
    if r then return r, kind end
    r, kind = PeelEscapedBlob(s)
    if r then return r, kind end
    r, kind = PeelPlainHex(s)
    if r then return r, kind end
    r, kind = PeelBase64(s, opts)
    if r then return r, kind end
    return nil
end

-- Boc lien tuc nhieu lop, tra ve (candidate, steps). opts.fetch(url)->content.
function Core.UnwrapAll(source, opts)
    opts = opts or {}
    local steps = {}
    local candidate = Normalize(source)
    if not candidate then return nil, steps end
    local toiDa = opts.maxUnwrap
    if toiDa == nil then toiDa = NEO_CONFIG.MAX_UNWRAP end
    toiDa = math.floor(tonumber(toiDa) or 0)
    if toiDa < 0 then toiDa = 0 end
    for _ = 1, toiDa do
        local okP, peeled, kind, detail = pcall(Core.PeelOne, candidate, opts)
        if not okP or not peeled then break end
        steps[#steps + 1] = "peel:" .. tostring(kind) .. (detail and ("(" .. tostring(detail) .. ")") or "")
        candidate = Normalize(peeled) or peeled
        if candidate == "" then break end
    end
    return candidate, steps
end

local function LayHamBienDich(opts)
    if type(opts) == "table" and type(opts.loadstring) == "function" then return opts.loadstring end
    if type(loadstring) == "function" then return loadstring end
    if type(load) == "function" then return load end
    return nil
end

-- Bien dich thu, KHONG chay (de kiem tra script hong truoc khi execute).
function Core.CompileCheck(source, opts)
    local fn = LayHamBienDich(opts)
    if not fn then return nil, "executor khong co loadstring/load" end
    if type(source) ~= "string" then return nil, "source khong phai string" end
    local ok, res, err = pcall(fn, source)
    if not ok then return nil, tostring(res) end
    if type(res) ~= "function" then return nil, tostring(err or "loadstring tra ve nil") end
    return res, nil
end

local function ThucThiHam(fn, opts)
    if type(opts) == "table" and type(opts.runner) == "function" then
        local ok, err = pcall(opts.runner, fn)
        if ok then return true, nil end
        return false, tostring(err)
    end
    local ok, err
    if debug and debug.traceback then
        ok, err = xpcall(fn, debug.traceback)
    else
        ok, err = pcall(fn)
    end
    if ok then return true, nil end
    return false, tostring(err)
end

--[[
  Chay 1 script theo duong an toan:
    Normalize -> boc lop ma hoa (neu bat) -> bien dich -> chay.
  Neu ban da boc khong bien dich duoc thi chay BAN GOC; neu ban goc cung hong
  thi tra loi compile, khong bao gio nem loi ra ngoai.
  opts: fetch(url)->content (bat buoc de boc HttpGet), maxUnwrap (mac dinh 8),
        useChunks (script > chunkThreshold thi di duong chunked),
        chunkThreshold, chunkSize, loadstring (test co the tiem ham gia), runner.
  Tra ve: ok, err|nil, steps (bang chuoi), info {bytes, chunks}
]]
local function RunSource(source, opts)
    opts = opts or {}
    local steps = {}
    local normalized = Normalize(source)
    if not normalized or normalized == "" then
        return false, "script rong", steps, { bytes = 0 }
    end
    local candidate, stepsBoc = Core.UnwrapAll(normalized, opts)
    for _, st in ipairs(stepsBoc or {}) do steps[#steps + 1] = st end
    if not candidate or candidate == "" then
        return false, "script rong sau khi boc ma hoa", steps, { bytes = 0 }
    end
    local info = { bytes = #candidate }
    local fn, loiBienDich = Core.CompileCheck(candidate, opts)
    if fn then
        local nguong = tonumber(opts.chunkThreshold) or NEO_CONFIG.CHUNK_THRESHOLD
        if opts.useChunks and #candidate > nguong then
            local loader, soManh = Core.BuildChunkedLoader(candidate, opts.chunkSize or NEO_CONFIG.CHUNK_SIZE)
            local hamLoader = loader and Core.CompileCheck(loader, opts) or nil
            if hamLoader then
                steps[#steps + 1] = "chunked:" .. soManh .. " manh (" .. #candidate .. " bytes)"
                info.chunks = soManh
                local ok, err = ThucThiHam(hamLoader, opts)
                return ok, err, steps, info
            end
            steps[#steps + 1] = "chunked: loi bien dich loader, chay thang"
        end
        steps[#steps + 1] = "compile:ok"
        local ok, err = ThucThiHam(fn, opts)
        return ok, err, steps, info
    end
    if candidate ~= normalized then
        local fnGoc, loiGoc = Core.CompileCheck(normalized, opts)
        if fnGoc then
            steps[#steps + 1] = "fallback:original"
            local ok, err = ThucThiHam(fnGoc, opts)
            return ok, err, steps, info
        end
        return false, "compile loi: " .. tostring(loiBienDich) .. " | ban goc: " .. tostring(loiGoc),
            steps, info
    end
    return false, "compile loi: " .. tostring(loiBienDich), steps, info
end
Core.RunSource = RunSource
Core.Execute = RunSource

-- Tai URL roi chay (fetch do caller cung cap: HttpGet/GetAsync o Roblox, stub khi test)
function Core.FetchAndRun(url, opts)
    opts = opts or {}
    local steps = {}
    if type(opts.fetch) ~= "function" then
        return false, "chua co ham fetch de tai URL", steps, { bytes = 0 }
    end
    local okFetch, content, loiFetch = pcall(opts.fetch, url)
    if not okFetch then
        return false, "fetch loi: " .. tostring(content), steps, { bytes = 0 }
    end
    if type(content) ~= "string" or content == "" then
        return false, "fetch rong/loi: " .. tostring(loiFetch), steps, { bytes = 0 }
    end
    steps[#steps + 1] = "fetch:" .. tostring(url) .. " (" .. #content .. " bytes)"
    local ok, err, steps2, info = RunSource(content, opts)
    for _, st in ipairs(steps2 or {}) do steps[#steps + 1] = st end
    return ok, err, steps, info
end

-- Quet executor/studio co nhung ham nao (de hien trang thai o tab Home)
local DANH_SACH_TINH_NANG = { "loadstring", "load", "setclipboard", "toclipboard", "getclipboard",
    "readfile", "writefile", "isfile", "makefolder", "queue_on_teleport", "setfpscap",
    "gethui", "identifyexecutor", "request", "http_request" }
function Core.DetectFeatures(env)
    env = env or _G
    local ketQua = {}
    for _, ten in ipairs(DANH_SACH_TINH_NANG) do
        ketQua[#ketQua + 1] = { name = ten, ok = type(env[ten]) == "function" }
    end
    return ketQua
end

-- ============================================================================
-- GUI Roblox (chi chay khi co moi truong Roblox that)
-- ============================================================================
if not (game and Instance and Enum and UDim2 and Color3 and typeof) then
    return Core
end
if _G.__NEO_MENU_NO_GUI then
    return Core
end

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")
local player = Players and Players.LocalPlayer
if not player then return Core end

local function LayEnv()
    if type(getgenv) == "function" then
        local ok, e = pcall(getgenv)
        if ok and type(e) == "table" then return e end
    end
    return _G
end
local function EnvFn(ten)
    local e = LayEnv()
    if e and type(e[ten]) == "function" then return e[ten] end
    if type(_G[ten]) == "function" then return _G[ten] end
    return nil
end

local function FetchRaw(url)
    local loi = {}
    local ok, res = pcall(function() return game:HttpGet(url) end)
    if ok and type(res) == "string" and res ~= "" then return res end
    loi[#loi + 1] = "HttpGet: " .. tostring(res)
    ok, res = pcall(function() return HttpService:GetAsync(url) end)
    if ok and type(res) == "string" and res ~= "" then return res end
    loi[#loi + 1] = "GetAsync: " .. tostring(res)
    return nil, table.concat(loi, " | ")
end

local function CopysVaoClipboard(text)
    for _, ten in ipairs({ "setclipboard", "toclipboard" }) do
        local f = EnvFn(ten)
        if f then
            local ok = pcall(f, text)
            if ok then return true end
        end
    end
    return false
end

-- Cai dat luu xuong file neu executor ho tro file API; khong co thi bo qua am.
local SETTINGS_FILE = "neo-menu/settings.json"
local Settings = { AutoUnwrap = true, Chunked = true, QueueTeleport = false }
pcall(function()
    local rf, isf = EnvFn("readfile"), EnvFn("isfile")
    if not rf or not HttpService then return end
    if isf then
        local okCo, coFile = pcall(isf, SETTINGS_FILE)
        if not okCo or not coFile then return end
    end
    local okDoc, noiDung = pcall(rf, SETTINGS_FILE)
    if not okDoc or type(noiDung) ~= "string" then return end
    local okGiai, data = pcall(function() return HttpService:JSONDecode(noiDung) end)
    if not okGiai or type(data) ~= "table" then return end
    if type(data.AutoUnwrap) == "boolean" then Settings.AutoUnwrap = data.AutoUnwrap end
    if type(data.Chunked) == "boolean" then Settings.Chunked = data.Chunked end
    if type(data.QueueTeleport) == "boolean" then Settings.QueueTeleport = data.QueueTeleport end
end)
local function LuuSettings()
    pcall(function()
        if EnvFn("makefolder") then pcall(EnvFn("makefolder"), "neo-menu") end
        if EnvFn("writefile") and HttpService then
            EnvFn("writefile")(SETTINGS_FILE, HttpService:JSONEncode(Settings))
        end
    end)
end

local targetGui = player:WaitForChild("PlayerGui", 10) or player:FindFirstChild("PlayerGui")
do
    local ok, hui = pcall(function()
        local f = EnvFn("gethui")
        if f then return f() end
        return nil
    end)
    if ok and hui then targetGui = hui end
end

-- Don menu cu neu da chay truoc do (tranh trung gui khi Reload)
if type(_G.__NeoMenuDestroy) == "function" then
    pcall(_G.__NeoMenuDestroy)
end
for _, cha in ipairs({ targetGui, player:WaitForChild("PlayerGui") }) do
    pcall(function()
        local cu = cha:FindFirstChild("NeoArceusMenuGui")
        if cu then cu:Destroy() end
    end)
end

local Conns = {}
local function Track(conn)
    if conn then Conns[#Conns + 1] = conn end
    return conn
end

local Accent = Color3.fromRGB(124, 77, 255)
local Accent2 = Color3.fromRGB(59, 130, 246)
local C = {
    BG = Color3.fromRGB(13, 14, 22), PANEL = Color3.fromRGB(20, 21, 34),
    SURFACE = Color3.fromRGB(28, 29, 46), SURFACE2 = Color3.fromRGB(38, 39, 60),
    BORDER = Color3.fromRGB(62, 63, 92), TEXT = Color3.fromRGB(238, 240, 248),
    MUTED = Color3.fromRGB(156, 161, 184), OK = Color3.fromRGB(64, 214, 152),
    ERR = Color3.fromRGB(240, 106, 106), WARN = Color3.fromRGB(250, 204, 102),
    WHITE = Color3.fromRGB(255, 255, 255),
}
local AccentStrokes, AccentButtons = {}, {}

local function clamp(v, lo, hi)
    if v < lo then return lo end
    if v > hi then return hi end
    return v
end

local function New(cls, props, parent)
    local obj = Instance.new(cls)
    if props then
        for k, v in pairs(props) do
            pcall(function() obj[k] = v end)
        end
    end
    if parent then obj.Parent = parent end
    return obj
end

local function Corner(parent, n)
    return New("UICorner", { CornerRadius = UDim.new(0, n or 8) }, parent)
end

local function Stroke(parent, color, fake)
    local s = New("UIStroke", { Color = color or Accent, Thickness = fake or 1,
        Transparency = 0.25 }, parent)
    AccentStrokes[#AccentStrokes + 1] = s
    return s
end

local camera = nil
pcall(function() camera = workspace.CurrentCamera end)
if not camera then
    pcall(function() camera = game:GetService("Workspace").CurrentCamera end)
end
local vp = (camera and camera.ViewportSize) or Vector2.new(800, 600)
-- Kich thuoc mac dinh giong menu Banana Cat trong script.js (main 540x340),
-- nhung kep lai trong man hinh neu dien thoai nho hon.
local function TinhKichThuocMenu(v)
    local w = math.min(540, math.max(280, (v and v.X or 540) - 16))
    local h = math.min(340, math.max(240, (v and v.Y or 340) - 16))
    return w, h
end
local menuW, menuH = TinhKichThuocMenu(vp)

local Gui = New("ScreenGui", { Name = "NeoArceusMenuGui", ResetOnSpawn = false,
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

-- Boc toan bo phan dung GUI trong pcall: neu co loi runtime tren executor nao do
-- (Delta...) thi hien hop bao loi len man hinh de biet loi o dau, thay vi chi
-- thay mot vung mau/tay trang ma khong hieu chuyen gi.
local __guiBuildOk, __guiBuildErr = pcall(function()

local Main = New("Frame", { Name = "Main", Size = UDim2.fromOffset(menuW, menuH),
    Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0.5),
    BackgroundColor3 = C.BG, BorderSizePixel = 0, ClipsDescendants = true, ZIndex = 10 }, Gui)
Corner(Main, 16)
Stroke(Main)

local Header = New("Frame", { Name = "Header", Size = UDim2.new(1, 0, 0, 48),
    BackgroundColor3 = C.PANEL, BorderSizePixel = 0, ZIndex = 11 }, Main)
local HeaderGrad = New("UIGradient", {
    Color = ColorSequence.new(ColorKeypoint.new(0, Accent), ColorKeypoint.new(1, Accent2)),
    Rotation = 45, Transparency = NumberSequence.new(0.55, 0.75) }, Header)

local DragHandle = New("Frame", { Name = "DragHandle", Size = UDim2.new(0.65, 0, 1, 0),
    BackgroundTransparency = 1, Active = true, ZIndex = 15 }, Header)

New("TextLabel", { Size = UDim2.new(1, 0, 0, 24), Position = UDim2.new(0, 14, 0, 4),
    BackgroundTransparency = 1, Font = Enum.Font.GothamBold, TextSize = 16,
    TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = C.WHITE,
    Text = NEO_CONFIG.TEN_MENU, ZIndex = 13 }, Header)
New("TextLabel", { Size = UDim2.new(1, 0, 0, 16), Position = UDim2.new(0, 14, 0, 26),
    BackgroundTransparency = 1, Font = Enum.Font.Gotham, TextSize = 11,
    TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = C.WHITE,
    Text = NEO_CONFIG.TEN_PHU .. "  •  v" .. NEO_CONFIG.VERSION, ZIndex = 13 }, Header)

local function HeaderButton(text, x, callback)
    local b = New("TextButton", { Size = UDim2.fromOffset(34, 30),
        Position = UDim2.new(1, -x, 0, 9), AnchorPoint = Vector2.new(0, 0),
        BackgroundColor3 = C.SURFACE2, Text = text, Font = Enum.Font.GothamBold,
        TextSize = 16, TextColor3 = C.WHITE, BorderSizePixel = 0, ZIndex = 16,
        AutoButtonColor = true }, Header)
    Corner(b, 8)
    Track(b.Activated:Connect(callback))
    return b
end

local Content = New("Frame", { Name = "Content", Position = UDim2.new(0, 78, 0, 48),
    Size = UDim2.new(1, -78, 1, -48), BackgroundTransparency = 1, BorderSizePixel = 0,
    ZIndex = 5 }, Main)
New("Frame", { Size = UDim2.new(0, 1, 1, 0), Position = UDim2.new(0, 77, 0, 48),
    BackgroundColor3 = C.BORDER, BorderSizePixel = 0, ZIndex = 6 }, Main)

local Sidebar = New("Frame", { Name = "Sidebar", Position = UDim2.new(0, 0, 0, 48),
    Size = UDim2.new(0, 78, 1, -48), BackgroundColor3 = C.PANEL, BorderSizePixel = 0,
    ZIndex = 11 }, Main)

-- Page cuon duoc (ScrollingFrame) de man hinh nho khong bi tran/com mat nut o duoi.
-- Rieng Hub giu Frame thuong vi danh sach script ben trong da tu cuon.
local function MakePage(ten, cuonDuoc)
    local lop = cuonDuoc and "ScrollingFrame" or "Frame"
    local props = { Name = ten, Size = UDim2.new(1, 0, 1, 0),
        BackgroundTransparency = 1, BorderSizePixel = 0, Visible = false, ZIndex = 5 }
    if cuonDuoc then
        props.ScrollBarThickness = 3
        props.AutomaticCanvasSize = Enum.AutomaticSize.Y
        props.CanvasSize = UDim2.new(0, 0, 0, 0)
    end
    return New(lop, props, Content)
end
local PageHome = MakePage("Home", true)
local PageHub = MakePage("Hub", false)
local PageEditor = MakePage("Editor", true)
local PageSettings = MakePage("Settings", true)

local Tabs = {}
local function MakeTab(icon, ten, page)
    local b = New("TextButton", { Size = UDim2.new(1, -12, 0, 54),
        Position = UDim2.new(0, 6, 0, 10 + (#Tabs * 62)), BackgroundColor3 = C.SURFACE,
        Text = icon .. "\n" .. ten, Font = Enum.Font.GothamBold, TextSize = 12,
        TextColor3 = C.MUTED, BorderSizePixel = 0, ZIndex = 12, AutoButtonColor = true }, Sidebar)
    Corner(b, 10)
    local tab = { button = b, page = page, ten = ten }
    Tabs[#Tabs + 1] = tab
    Track(b.Activated:Connect(function() end)) -- noi day de SwitchPage thay the ben duoi
    return tab
end

local CurrentPage = nil
local function SwitchPage(page)
    CurrentPage = page
    for _, tab in ipairs(Tabs) do
        local dangMo = tab.page == page
        tab.page.Visible = dangMo
        tab.button.BackgroundColor3 = dangMo and Accent or C.SURFACE
        tab.button.TextColor3 = dangMo and C.WHITE or C.MUTED
    end
end

local function MakeButton(parent, text, pos, size, isAccent, callback)
    local b = New("TextButton", { Position = pos, Size = size,
        BackgroundColor3 = isAccent and Accent or C.SURFACE,
        Text = text, Font = Enum.Font.GothamBold, TextSize = 13,
        TextColor3 = C.WHITE, BorderSizePixel = 0, ZIndex = 8, AutoButtonColor = true }, parent)
    Corner(b, 8)
    if isAccent then Stroke(b); AccentButtons[#AccentButtons + 1] = b end
    Track(b.Activated:Connect(function()
        if callback then
            local ok, err = pcall(callback)
            if not ok then warn("[Neo Menu] loi nut: " .. tostring(err)) end
        end
    end))
    return b
end

local function MakeToggle(parent, text, initial, y, callback)
    local hold = New("Frame", { Size = UDim2.new(1, -16, 0, 26),
        Position = UDim2.new(0, 8, 0, y or 0), BackgroundTransparency = 1,
        BorderSizePixel = 0, ZIndex = 7 }, parent)
    New("TextLabel", { Size = UDim2.new(1, -58, 1, 0), BackgroundTransparency = 1,
        Font = Enum.Font.Gotham, TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left,
        TextColor3 = C.TEXT, Text = text, ZIndex = 8 }, hold)
    local sw = New("TextButton", { Size = UDim2.fromOffset(44, 22),
        Position = UDim2.new(1, -48, 0.5, 0), AnchorPoint = Vector2.new(0, 0.5),
        BackgroundColor3 = initial and Accent or C.SURFACE2, Text = "",
        BorderSizePixel = 0, ZIndex = 8, AutoButtonColor = false }, hold)
    Corner(sw, 11)
    Stroke(sw)
    local knob = New("Frame", { Size = UDim2.fromOffset(16, 16),
        Position = initial and UDim2.new(1, -19, 0.5, 0) or UDim2.new(0, 3, 0.5, 0),
        AnchorPoint = Vector2.new(0, 0.5), BackgroundColor3 = C.WHITE,
        BorderSizePixel = 0, ZIndex = 9 }, sw)
    Corner(knob, 8)
    local state = initial and true or false
    local obj = {}
    local function set(v, fire)
        state = v and true or false
        sw.BackgroundColor3 = state and Accent or C.SURFACE2
        knob.Position = state and UDim2.new(1, -19, 0.5, 0) or UDim2.new(0, 3, 0.5, 0)
        if fire and callback then pcall(callback, state) end
    end
    function obj.Get() return state end
    function obj.Set(v, fire) set(v, fire) end
    Track(sw.Activated:Connect(function() set(not state, true) end))
    return obj
end

local function MakeDraggable(frame, handle, onTap, onDragEnd)
    handle = handle or frame
    local dangKeo, inputDangKeo, diemBatDau, viTriBatDau, daDi = false, nil, nil, nil, 0
    Track(handle.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1
            or input.UserInputType == Enum.UserInputType.Touch then
            dangKeo, inputDangKeo = true, input
            diemBatDau, viTriBatDau, daDi = input.Position, frame.Position, 0
            Track(input.Changed:Connect(function()
                if input.UserInputState == Enum.UserInputState.End then
                    dangKeo = false
                    if onTap and daDi < 10 then pcall(onTap) end
                    if onDragEnd then pcall(onDragEnd, daDi) end
                end
            end))
        end
    end))
    Track(UserInputService.InputChanged:Connect(function(input)
        if dangKeo and input == inputDangKeo then
            local delta = input.Position - diemBatDau
            daDi = math.max(daDi, math.abs(delta.X) + math.abs(delta.Y))
            frame.Position = UDim2.new(viTriBatDau.X.Scale, viTriBatDau.X.Offset + delta.X,
                viTriBatDau.Y.Scale, viTriBatDau.Y.Offset + delta.Y)
        end
    end))
end

-- ---------- Log console (o tab Editor, dung chung cho moi tab) ----------
-- Log nam o cuoi luong cuon cua trang Editor (keo xuong la thay), tranh de len cac nut
local LogFrame = New("ScrollingFrame", { Name = "Log", Position = UDim2.new(0, 8, 0, 452),
    Size = UDim2.new(1, -16, 0, 96), BackgroundColor3 = Color3.fromRGB(9, 10, 16),
    BorderSizePixel = 0, ScrollBarThickness = 4, AutomaticCanvasSize = Enum.AutomaticSize.Y,
    CanvasSize = UDim2.new(0, 0, 0, 0), ZIndex = 6 }, PageEditor)
Corner(LogFrame, 8)
New("UIListLayout", { Padding = UDim.new(0, 2), SortOrder = Enum.SortOrder.LayoutOrder }, LogFrame)
New("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8),
    PaddingTop = UDim.new(0, 6), PaddingBottom = UDim.new(0, 6) }, LogFrame)

local LogCount = 0
local LogLines = {}
local function Log(msg, loai)
    local mau = C.TEXT
    if loai == "ok" then mau = C.OK elseif loai == "err" then mau = C.ERR
    elseif loai == "warn" then mau = C.WARN end
    LogCount = LogCount + 1
    local lbl = New("TextLabel", { Size = UDim2.new(1, 0, 0, 16),
        BackgroundTransparency = 1, Font = Enum.Font.Code, TextSize = 12,
        TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = false,
        AutomaticSize = Enum.AutomaticSize.Y, TextColor3 = mau,
        Text = tostring(msg), LayoutOrder = LogCount, ZIndex = 7 }, LogFrame)
    LogLines[#LogLines + 1] = lbl
    while #LogLines > NEO_CONFIG.MAX_LOG do
        local cu = table.remove(LogLines, 1)
        if cu then pcall(function() cu:Destroy() end) end
    end
    task.defer(function()
        pcall(function() LogFrame.CanvasPosition = Vector2.new(0, LogFrame.AbsoluteCanvasSize.Y) end)
    end)
end

-- ---------- Editor: giu nguyen ban script dai trong bien, o Text chi xem truoc ----------
local UrlBox = New("TextBox", { Position = UDim2.new(0, 8, 0, 8), Size = UDim2.new(1, -16, 0, 30),
    BackgroundColor3 = C.SURFACE, PlaceholderText = "Dan LINK raw .lua o day (de trong = chay code o duoi)...",
    Font = Enum.Font.Code, TextSize = 13, TextColor3 = C.TEXT, PlaceholderColor3 = C.MUTED,
    TextXAlignment = Enum.TextXAlignment.Left, BorderSizePixel = 0, ClearTextOnFocus = false,
    ZIndex = 7 }, PageEditor)
Corner(UrlBox, 8)
Stroke(UrlBox)

local CodeBox = New("TextBox", { Position = UDim2.new(0, 8, 0, 42), Size = UDim2.new(1, -16, 0, 110),
    BackgroundColor3 = Color3.fromRGB(9, 10, 16), MultiLine = true, TextWrapped = true,
    PlaceholderText = "-- Dan script vao day, hoac bam [Tai URL] / [Mo file] ben duoi...\n-- Script dai tai tu URL se chi hien ban xem truoc, Execute van dung ban day du.",
    Font = Enum.Font.Code, TextSize = 13, TextColor3 = C.TEXT, PlaceholderColor3 = C.MUTED,
    TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top,
    BorderSizePixel = 0, ClearTextOnFocus = false, ZIndex = 7 }, PageEditor)
Corner(CodeBox, 8)
Stroke(CodeBox)

local CounterLabel = New("TextLabel", { Position = UDim2.new(0, 8, 0, 156),
    Size = UDim2.new(1, -16, 0, 16), BackgroundTransparency = 1, Font = Enum.Font.Code,
    TextSize = 11, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = C.MUTED,
    Text = "0 ky tu • 0 dong", ZIndex = 7 }, PageEditor)

local FullSource, FullPreviewText = nil, nil
local LaySourceTuEditor
local function CapNhatBoDem()
    local src = LaySourceTuEditor()
    CounterLabel.Text = string.format("%d ky tu • %d dong%s", #src, Core.CountLines(src),
        (FullSource ~= nil and src == FullSource and #src > #(CodeBox.Text or "")) and " (ban day du tu URL/file)" or "")
end
LaySourceTuEditor = function()
    local box = CodeBox.Text or ""
    if FullSource ~= nil and box == FullPreviewText then return FullSource end
    return box
end

local function NapSourceVaoEditor(src, nguon)
    src = Core.Normalize(src) or ""
    FullSource = src
    local xemTruoc, biCat = Core.Preview(src, NEO_CONFIG.EDITOR_PREVIEW)
    FullPreviewText = xemTruoc
    CodeBox.Text = xemTruoc
    CapNhatBoDem()
    Log(string.format("Da nap (%s): %d ky tu, %d dong%s", nguon or "editor", #src,
        Core.CountLines(src), biCat and " - o nhap chi hien xem truoc, Execute dung ban day du" or ""))
end

do
    local lanCuoi = 0
    Track(CodeBox:GetPropertyChangedSignal("Text"):Connect(function()
        local bayGio = os.clock()
        if bayGio - lanCuoi >= 0.4 then
            lanCuoi = bayGio
            pcall(CapNhatBoDem)
        end
    end))
    Track(CodeBox.FocusLost:Connect(function() pcall(CapNhatBoDem) end))
end


-- ---------- Script da luu theo ten: o nhap ten + danh sach Chay/Mo/Xoa ----------
local ChaySource -- dinh nghia o duoi; khoi script da luu dung forward-declare nay
local THU_MUC_SCRIPT = "neo-menu-scripts"
local FILE_INDEX_SCRIPT = THU_MUC_SCRIPT .. "/index.json"
local SavedScripts = {} -- { name=..., path=..., source=nil|string }
local SavedRows = {}

local NameBox = New("TextBox", { Position = UDim2.new(0, 8, 0, 212), Size = UDim2.new(0.62, -14, 0, 30),
    BackgroundColor3 = C.SURFACE, PlaceholderText = "Ten script de luu (vd: hub_blox_fruit)...",
    Font = Enum.Font.Gotham, TextSize = 13, TextColor3 = C.TEXT, PlaceholderColor3 = C.MUTED,
    TextXAlignment = Enum.TextXAlignment.Left, BorderSizePixel = 0, ClearTextOnFocus = false,
    ZIndex = 7 }, PageEditor)
Corner(NameBox, 8)
Stroke(NameBox)

New("TextLabel", { Position = UDim2.new(0, 8, 0, 556), Size = UDim2.new(1, -16, 0, 20),
    BackgroundTransparency = 1, Font = Enum.Font.GothamBold, TextSize = 13,
    TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = C.TEXT, ZIndex = 7,
    Text = "Script cua ban da luu (bam Chay / Mo / Xoa):" }, PageEditor)

local SavedList = New("ScrollingFrame", { Name = "SavedList", Position = UDim2.new(0, 8, 0, 580),
    Size = UDim2.new(1, -16, 0, 150), BackgroundColor3 = C.SURFACE, BorderSizePixel = 0,
    ScrollBarThickness = 4, AutomaticCanvasSize = Enum.AutomaticSize.Y,
    CanvasSize = UDim2.new(0, 0, 0, 0), ZIndex = 6 }, PageEditor)
Corner(SavedList, 8)
New("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, SavedList)
New("UIPadding", { PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6),
    PaddingTop = UDim.new(0, 6), PaddingBottom = UDim.new(0, 6) }, SavedList)

local function LuuIndexScript()
    local wf = EnvFn("writefile")
    if not wf or not HttpService then return end
    local idx = {}
    for _, e in ipairs(SavedScripts) do idx[#idx + 1] = { name = e.name, path = e.path } end
    pcall(function() wf(FILE_INDEX_SCRIPT, HttpService:JSONEncode(idx)) end)
end

local function LaySourceCuaEntry(entry)
    if type(entry.source) == "string" and entry.source ~= "" then return entry.source end
    local rf = EnvFn("readfile")
    if rf and entry.path then
        local ok, res = pcall(rf, entry.path)
        if ok and type(res) == "string" then
            entry.source = res
            return res
        end
    end
    return nil
end

local function MoScriptDaLuu(entry)
    local src = LaySourceCuaEntry(entry)
    if not src then
        Log("Khong doc duoc script da luu '" .. tostring(entry.name)
            .. "' (executor thieu readfile hoac file da bi xoa).", "err")
        return nil
    end
    NapSourceVaoEditor(src, "script da luu: " .. tostring(entry.name))
    NameBox.Text = entry.name
    return src
end

local function ChayScriptDaLuu(entry)
    local src = MoScriptDaLuu(entry)
    if src then ChaySource(src, "da luu: " .. tostring(entry.name)) end
end

local RefreshSavedScriptsUI
local function XoaScriptDaLuu(entry)
    local df = EnvFn("delfile")
    if df and entry.path then pcall(df, entry.path) end
    for i, e in ipairs(SavedScripts) do
        if e == entry then table.remove(SavedScripts, i) break end
    end
    LuuIndexScript()
    RefreshSavedScriptsUI()
    Log("Da xoa script da luu '" .. tostring(entry.name) .. "'.")
end

RefreshSavedScriptsUI = function()
    for _, row in ipairs(SavedRows) do pcall(function() row:Destroy() end) end
    SavedRows = {}
    if #SavedScripts == 0 then
        local lbl = New("TextLabel", { Size = UDim2.new(1, -4, 0, 30), BackgroundTransparency = 1,
            Font = Enum.Font.Gotham, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left,
            TextWrapped = true, TextColor3 = C.MUTED, LayoutOrder = 1, ZIndex = 7,
            Text = "Chua co script nao. Goi ten o o \"Ten script de luu\" roi bam \"Luu kem ten\"." }, SavedList)
        SavedRows[#SavedRows + 1] = lbl
        return
    end
    for i, entry in ipairs(SavedScripts) do
        local row = New("Frame", { Size = UDim2.new(1, -4, 0, 38), BackgroundColor3 = C.SURFACE2,
            BorderSizePixel = 0, LayoutOrder = i, ZIndex = 7 }, SavedList)
        Corner(row, 8)
        SavedRows[#SavedRows + 1] = row
        New("TextLabel", { Position = UDim2.new(0, 10, 0, 0), Size = UDim2.new(1, -200, 1, 0),
            BackgroundTransparency = 1, Font = Enum.Font.GothamBold, TextSize = 13,
            TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = C.TEXT, ZIndex = 8,
            Text = tostring(entry.name) }, row)
        MakeButton(row, "Chay", UDim2.new(1, -186, 0, 5), UDim2.fromOffset(56, 28), true, function()
            ChayScriptDaLuu(entry)
        end)
        MakeButton(row, "Mo", UDim2.new(1, -124, 0, 5), UDim2.fromOffset(56, 28), false, function()
            MoScriptDaLuu(entry)
        end)
        MakeButton(row, "Xoa", UDim2.new(1, -62, 0, 5), UDim2.fromOffset(56, 28), false, function()
            XoaScriptDaLuu(entry)
        end)
    end
end

local function GhiDeEntryScript(tenSan, duongDan, source)
    for _, e in ipairs(SavedScripts) do
        if e.name == tenSan then
            e.path = duongDan
            e.source = source
            LuuIndexScript()
            RefreshSavedScriptsUI()
            return e
        end
    end
    local entry = { name = tenSan, path = duongDan, source = source }
    SavedScripts[#SavedScripts + 1] = entry
    LuuIndexScript()
    RefreshSavedScriptsUI()
    return entry
end

local function LuuScriptTheoTen()
    local tenSan = Core.SanitizeScriptName(NameBox.Text or "")
    if not tenSan then
        Log("Ten script khong hop le: nhap chu/so/gach_duoi (toi thieu 1 ky tu), khong de trong.", "err")
        return
    end
    local src = LaySourceTuEditor()
    if Trim(src) == "" then
        Log("Chua co script trong editor de luu. Dan code hoac tai URL truoc da.", "err")
        return
    end
    local duongDan = THU_MUC_SCRIPT .. "/" .. tenSan .. ".lua"
    local ghiDuoc = false
    local wf = EnvFn("writefile")
    if wf then
        pcall(function()
            if EnvFn("makefolder") then EnvFn("makefolder")(THU_MUC_SCRIPT) end
        end)
        local okGhi, loiGhi = pcall(wf, duongDan, src)
        ghiDuoc = okGhi and true or false
        if not okGhi then Log("Luu file loi: " .. tostring(loiGhi), "err") end
    end
    GhiDeEntryScript(tenSan, duongDan, src)
    task.defer(function()
        pcall(function() PageEditor.CanvasPosition = Vector2.new(0, 540) end)
    end)
    if ghiDuoc then
        Log("Da luu script '" .. tenSan .. "' (" .. #src .. " bytes) vao " .. duongDan, "ok")
    else
        Log("Da luu tam '" .. tenSan .. "' cho phien nay (executor khong co writefile nen chua luu xuong file duoc).", "warn")
    end
end

local function NapDanhSachDaLuu()
    task.spawn(function()
        local daCo = {}
        local function them(ten, duongDan)
            local san = Core.SanitizeScriptName(ten or "") or ten
            if type(san) ~= "string" or san == "" or daCo[san] then return end
            daCo[san] = true
            SavedScripts[#SavedScripts + 1] = { name = san, path = duongDan, source = nil }
        end
        local lf = EnvFn("listfiles")
        if lf then
            local okLietKe, ketQua = pcall(lf, THU_MUC_SCRIPT)
            if okLietKe and type(ketQua) == "table" then
                for _, duongDan in ipairs(ketQua) do
                    if type(duongDan) == "string" and duongDan:sub(-4) == ".lua" then
                        local ten = duongDan:match("([^/\\]+)%.lua$")
                        if ten and ten ~= "index" then them(ten, duongDan) end
                    end
                end
            end
        end
        if #SavedScripts == 0 then
            local rf = EnvFn("readfile")
            if rf and HttpService then
                local okDoc, noiDung = pcall(rf, FILE_INDEX_SCRIPT)
                if okDoc and type(noiDung) == "string" then
                    local okGiai, data = pcall(function() return HttpService:JSONDecode(noiDung) end)
                    if okGiai and type(data) == "table" then
                        for _, muc in ipairs(data) do
                            if type(muc) == "table" and muc.name then them(muc.name, muc.path) end
                        end
                    end
                end
            end
        end
        RefreshSavedScriptsUI()
        if #SavedScripts > 0 then
            Log("Tim thay " .. #SavedScripts .. " script da luu (tab Editor, keo xuong duoi).", "ok")
        end
    end)
end

MakeButton(PageEditor, "💾 Luu kem ten", UDim2.new(0.62, 2, 0, 212), UDim2.new(0.38, -14, 0, 30), true, function()
    LuuScriptTheoTen()
end)
RefreshSavedScriptsUI()

-- ---------- Thupham chay script ----------
local function BuildRunOpts()
    return {
        fetch = FetchRaw,
        maxUnwrap = Settings.AutoUnwrap and NEO_CONFIG.MAX_UNWRAP or 0,
        useChunks = Settings.Chunked and true or false,
        chunkThreshold = NEO_CONFIG.CHUNK_THRESHOLD,
        chunkSize = NEO_CONFIG.CHUNK_SIZE,
    }
end

local function QueueLenTuDong(src, urlNeuCo)
    local f = EnvFn("queue_on_teleport")
    if not f then
        Log("Queue teleport: executor khong co queue_on_teleport, bo qua.", "warn")
        return
    end
    local code
    if urlNeuCo and urlNeuCo ~= "" then
        code = "loadstring(game:HttpGet(" .. Core.LuaQuote(urlNeuCo) .. "))()"
    else
        code = Core.BuildChunkedLoader(src, NEO_CONFIG.CHUNK_SIZE)
    end
    local ok, err = pcall(f, code)
    Log(ok and "Da queue script chay lai sau teleport." or ("Queue loi: " .. tostring(err)),
        ok and "ok" or "err")
end

ChaySource = function(src, nhan, urlNeuCo)
    if type(src) ~= "string" or Trim(src) == "" then
        Log("Chua co script de chay. Dan code vao o editor hoac dien link roi bam Execute URL.", "err")
        return
    end
    Log(string.format("Dang chay [%s] (%d bytes)...", nhan or "editor", #src))
    local t0 = os.clock()
    local ok, err, steps = Core.RunSource(src, BuildRunOpts())
    local ms = math.floor((os.clock() - t0) * 1000)
    local chuoiBuoc = table.concat(steps or {}, " -> ")
    if ok then
        Log(string.format("OK (%d ms) [%s]", ms, chuoiBuoc), "ok")
        if Settings.QueueTeleport then QueueLenTuDong(src, urlNeuCo) end
    else
        Log(string.format("LOI (%d ms): %s [%s]", ms, tostring(err), chuoiBuoc), "err")
    end
end

-- Nut tren tab Editor
local NutChay = MakeButton(PageEditor, "▶ Execute", UDim2.new(0, 8, 0, 174),
    UDim2.new(0.32, -12, 0, 34), true, function()
        ChaySource(LaySourceTuEditor(), "editor")
    end)
MakeButton(PageEditor, "⚡ Execute URL", UDim2.new(0.32, 4, 0, 174),
    UDim2.new(0.32, -12, 0, 34), true, function()
        local url = Trim(UrlBox.Text or "")
        if url == "" then
            Log("Chua dien link o o URL phia tren.", "err")
            return
        end
        task.spawn(function()
            Log("Dang tai: " .. url)
            local noiDung, loi = FetchRaw(url)
            if not noiDung then
                Log("Tai that bai: " .. tostring(loi), "err")
                return
            end
            Log(string.format("Tai xong %d bytes, dang chay (khong qua o editor)...", #noiDung))
            ChaySource(noiDung, "URL", url)
        end)
    end)
MakeButton(PageEditor, "🗑 Xoa", UDim2.new(0.64, 8, 0, 174), UDim2.new(0.36, -16, 0, 34), false, function()
    FullSource, FullPreviewText = nil, nil
    CodeBox.Text = ""
    UrlBox.Text = ""
    CapNhatBoDem()
    Log("Da xoa editor.")
end)

local function HangNut(y, danhSach)
    local soNut = #danhSach
    for i, muc in ipairs(danhSach) do
        local x = (i - 1) / soNut
        MakeButton(PageEditor, muc[1], UDim2.new(x, i == 1 and 8 or 4, 0, y),
            UDim2.new(1 / soNut, (i == 1 or i == soNut) and -12 or -8, 0, 30), muc[3] or false, muc[2])
    end
end

HangNut(248, {
    { "🌐 Tai URL", function()
        local url = Trim(UrlBox.Text or "")
        if url == "" then Log("Chua dien link o o URL.", "err"); return end
        task.spawn(function()
            local noiDung, loi = FetchRaw(url)
            if not noiDung then Log("Tai that bai: " .. tostring(loi), "err"); return end
            NapSourceVaoEditor(noiDung, "URL")
        end)
    end },
    { "📋 Dan", function()
        local f = EnvFn("getclipboard")
        if not f then Log("Executor nay khong co getclipboard (nhieu ban mobile chi co setclipboard).", "warn"); return end
        local ok, res = pcall(f)
        if ok and type(res) == "string" and res ~= "" then
            NapSourceVaoEditor(res, "clipboard")
        else
            Log("Clipboard rong hoac doc loi.", "err")
        end
    end },
    { "📤 Copy", function()
        local src = LaySourceTuEditor()
        if Trim(src) == "" then Log("Chua co script de copy.", "err"); return end
        if CopysVaoClipboard(src) then
            Log(string.format("Da copy %d ky tu vao clipboard.", #src), "ok")
        else
            Log("Executor khong co setclipboard/toclipboard.", "warn")
        end
    end },
    { "💾 Luu file", function()
        local wf = EnvFn("writefile")
        if not wf then Log("Executor khong co writefile.", "warn"); return end
        local srcLuu = LaySourceTuEditor()
        local tenSanLuu = Core.SanitizeScriptName(NameBox.Text or "")
        local ten = tenSanLuu and ("neo-menu-scripts/" .. tenSanLuu .. ".lua") or "neo-menu-scripts/script.lua"
        pcall(function() if EnvFn("makefolder") then EnvFn("makefolder")("neo-menu-scripts") end end)
        local ok, err = pcall(wf, ten, srcLuu)
        if ok then GhiDeEntryScript(tenSanLuu or "script", ten, srcLuu) end
        Log(ok and ("Da luu " .. ten) or ("Luu loi: " .. tostring(err)), ok and "ok" or "err")
    end },
    { "📂 Mo file", function()
        local rf = EnvFn("readfile")
        if not rf then Log("Executor khong co readfile.", "warn"); return end
        local ok, res = pcall(rf, "neo-menu-scripts/script.lua")
        if ok and type(res) == "string" then
            NapSourceVaoEditor(res, "file neo-menu-scripts/script.lua")
        else
            Log("Mo file loi: " .. tostring(res), "err")
        end
    end },
})

HangNut(284, {
    { "🔓 Boc ma hoa", function()
        task.spawn(function()
            local src = LaySourceTuEditor()
            if Trim(src) == "" then Log("Chua co script.", "err"); return end
            local candidate, steps = Core.UnwrapAll(src, BuildRunOpts())
            if candidate and candidate ~= Core.Normalize(src) then
                NapSourceVaoEditor(candidate, "sau khi boc ma hoa")
                Log("Cac lop da boc: " .. table.concat(steps, " -> "), "ok")
            else
                Log("Khong phat hien wrapper nao o lop ngoai cung. Script ma hoa theo kieu loadstring ben trong van chay binh thuong khi Execute.", "warn")
            end
        end)
    end },
    { "🧪 Test loadstring", function()
        local ok, err, steps = Core.RunSource("print('[Neo Menu] loadstring OK') return 123", {})
        Log(ok and ("Test OK: " .. table.concat(steps, " -> ")) or ("Test loi: " .. tostring(err)),
            ok and "ok" or "err")
    end },
    { "🌐 Test HttpGet", function()
        task.spawn(function()
            Log("Dang test tai " .. NEO_CONFIG.TEST_URL)
            local noiDung, loi = FetchRaw(NEO_CONFIG.TEST_URL)
            if noiDung then
                Log(string.format("HttpGet OK: tai duoc %d bytes tu server.", #noiDung), "ok")
            else
                Log("HttpGet loi: " .. tostring(loi), "err")
            end
        end)
    end },
})

local ToggleBoc = MakeToggle(PageEditor, "Tu dong boc ma hoa (loadstring/Base64/string.char...)", Settings.AutoUnwrap, 320, function(v)
    Settings.AutoUnwrap = v
    LuuSettings()
end)

local ToggleChunk = MakeToggle(PageEditor, "Script dai: cat thanh manh (chunked) khi chay", Settings.Chunked, 350, function(v)
    Settings.Chunked = v
    LuuSettings()
end)

local ToggleQueue = MakeToggle(PageEditor, "Queue script chay lai sau teleport (neu co)", Settings.QueueTeleport, 380, function(v)
    Settings.QueueTeleport = v
    LuuSettings()
end)

New("TextLabel", { Position = UDim2.new(0, 8, 0, 406), Size = UDim2.new(1, -16, 0, 38),
    BackgroundTransparency = 1, Font = Enum.Font.Gotham, TextSize = 11,
    TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top,
    TextWrapped = true, TextColor3 = C.MUTED, ZIndex = 7,
    Text = "Meo: script tai tu URL duoc giu nguyen ban day du trong bo nho - o nhap chi hien xem truoc. Script da ma hoa nhieu lop tu boc toi da 8 lop, boc sai thi tu quay ve ban goc." }, PageEditor)

-- ---------- Tab Home ----------
New("TextLabel", { Position = UDim2.new(0, 10, 0, 8), Size = UDim2.new(1, -20, 0, 22),
    BackgroundTransparency = 1, Font = Enum.Font.GothamBold, TextSize = 16,
    TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = C.TEXT, Text = "Xin chao, " .. player.Name,
    ZIndex = 7 }, PageHome)
local ThongTinLabel = New("TextLabel", { Position = UDim2.new(0, 10, 0, 34),
    Size = UDim2.new(1, -20, 0, 108), BackgroundTransparency = 1, Font = Enum.Font.Code,
    TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top,
    TextWrapped = true, TextColor3 = C.MUTED, Text = "...", ZIndex = 7 }, PageHome)
local FpsLabel = New("TextLabel", { Position = UDim2.new(0, 10, 0, 146),
    Size = UDim2.new(1, -20, 0, 18), BackgroundTransparency = 1, Font = Enum.Font.Gotham,
    TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = C.OK,
    Text = "FPS: ...", ZIndex = 7 }, PageHome)

local function LamMoiThongTin()
    local dong = {}
    dong[#dong + 1] = "UserId: " .. tostring(player.UserId) ..
        " • Display: " .. tostring(player.DisplayName or player.Name)
    local execName = EnvFn("identifyexecutor")
    if execName then
        local ok, ten = pcall(execName)
        dong[#dong + 1] = "Executor: " .. (ok and tostring(ten) or "?")
    else
        dong[#dong + 1] = "Executor: khong khai bao identifyexecutor()"
    end
    local co, thieu = {}, {}
    for _, f in ipairs(Core.DetectFeatures(LayEnv())) do
        if f.ok then co[#co + 1] = f.name else thieu[#thieu + 1] = f.name end
    end
    dong[#dong + 1] = "Co: " .. (#co > 0 and table.concat(co, ", ") or "(khong co gi?)")
    dong[#dong + 1] = "Thieu: " .. (#thieu > 0 and table.concat(thieu, ", ") or "(khong thieu gi)")
    local doiSoLine = Core.CountLines(LaySourceTuEditor())
    dong[#dong + 1] = string.format("Editor hien co: %d ky tu, %d dong", #LaySourceTuEditor(), doiSoLine)
    ThongTinLabel.Text = table.concat(dong, "\n")
end

MakeButton(PageHome, "↻ Lam moi thong tin", UDim2.new(0, 10, 0, 172), UDim2.new(0.5, -16, 0, 32), false, function()
    LamMoiThongTin()
    Log("Da lam moi thong tin executor o Home.")
end)

New("TextLabel", { Position = UDim2.new(0, 10, 0, 214), Size = UDim2.new(1, -20, 0, 20),
    BackgroundTransparency = 1, Font = Enum.Font.GothamBold, TextSize = 13,
    TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = C.TEXT,
    Text = "Quick (khong can script):", ZIndex = 7 }, PageHome)

local SpeedHienTai = 16
local SpeedLabel
local function ApSpeed()
    pcall(function()
        local char = player.Character
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        if hum then hum.WalkSpeed = SpeedHienTai end
    end)
    if SpeedLabel then SpeedLabel.Text = "Speed: " .. SpeedHienTai end
end

SpeedLabel = New("TextLabel", { Position = UDim2.new(0, 10, 0, 238), Size = UDim2.new(0.4, 0, 0, 30),
    BackgroundColor3 = C.SURFACE, Font = Enum.Font.GothamBold, TextSize = 13,
    TextColor3 = C.TEXT, Text = "Speed: 16", BorderSizePixel = 0, ZIndex = 7 }, PageHome)
Corner(SpeedLabel, 8)
MakeButton(PageHome, "−", UDim2.new(0.42, 0, 0, 238), UDim2.new(0.13, -6, 0, 30), false, function()
    SpeedHienTai = clamp(SpeedHienTai - 4, 16, 250); ApSpeed()
end)
MakeButton(PageHome, "+", UDim2.new(0.55, 0, 0, 238), UDim2.new(0.13, -6, 0, 30), true, function()
    SpeedHienTai = clamp(SpeedHienTai + 4, 16, 250); ApSpeed()
end)
MakeButton(PageHome, "Reset 16", UDim2.new(0.68, 0, 0, 238), UDim2.new(0.30, -10, 0, 30), false, function()
    SpeedHienTai = 16; ApSpeed()
end)

local JumpConn = nil
local ToggleNhay = MakeToggle(PageHome, "Infinite Jump (nhay lien tuc giua khong)", false, 276, function(v)
    if JumpConn then JumpConn:Disconnect(); JumpConn = nil end
    if v then
        JumpConn = Track(UserInputService.JumpRequest:Connect(function()
            pcall(function()
                local char = player.Character
                local hum = char and char:FindFirstChildOfClass("Humanoid")
                if hum then hum:ChangeState(Enum.HumanoidStateType.Jumping) end
            end)
        end))
    end
    Log("Infinite Jump: " .. (v and "BAT" or "TAT"))
end)

local function XoaMenu()
    SpeedHienTai = 16
    ApSpeed()
    if JumpConn then pcall(function() JumpConn:Disconnect() end); JumpConn = nil end
    for _, c in ipairs(Conns) do pcall(function() c:Disconnect() end) end
    Conns = {}
    _G.__NeoMenuDestroy = nil
    _G.__NeoMenuGui = nil
    pcall(function() Gui:Destroy() end)
end
_G.__NeoMenuDestroy = XoaMenu

local function MakeDestroyButton(parent, pos, size)
    local armed = false
    local btn = MakeButton(parent, "✖ Xoa menu khoi game", pos, size, false, function()
        if not armed then
            armed = true
            btn.Text = "Bam lai de xac nhan xoa!"
            task.delay(3, function()
                if btn.Parent and armed then armed = false; btn.Text = "✖ Xoa menu khoi game" end
            end)
            return
        end
        XoaMenu()
    end)
    return btn
end

MakeButton(PageHome, "📋 Copy lenh loadstring menu", UDim2.new(0, 10, 0, 316),
    UDim2.new(0.5, -16, 0, 32), false, function()
        if NEO_CONFIG.SELF_RAW_URL == "" then
            Log("Chua cau hinh SELF_RAW_URL (raw link cua file nay) o dau file arceus-x-neo-menu.lua.", "warn")
            return
        end
        local lenh = "loadstring(game:HttpGet(" .. Core.LuaQuote(NEO_CONFIG.SELF_RAW_URL) .. "))()"
        if CopysVaoClipboard(lenh) then
            Log("Da copy lenh loadstring menu.", "ok")
        else
            Log("Lenh loadstring: " .. lenh)
            Log("Executor khong co clipboard nen khong tu copy duoc.", "warn")
        end
    end)
MakeButton(PageHome, "↻ Reload menu", UDim2.new(0.5, 6, 0, 316), UDim2.new(0.5, -16, 0, 32), true, function()
    if NEO_CONFIG.SELF_RAW_URL == "" then
        Log("Chua cau hinh SELF_RAW_URL nen khong Reload tu duoc. Dan file vao executor roi Execute la chay lai.", "warn")
        return
    end
    task.spawn(function()
        local noiDung, loi = FetchRaw(NEO_CONFIG.SELF_RAW_URL)
        if not noiDung then Log("Reload loi: " .. tostring(loi), "err"); return end
        ChaySource(noiDung, "reload menu")
    end)
end)
MakeDestroyButton(PageHome, UDim2.new(0, 10, 0, 356), UDim2.new(1, -20, 0, 32))

New("TextLabel", { Position = UDim2.new(0, 10, 0, 396), Size = UDim2.new(1, -20, 0, 44),
    BackgroundTransparency = 1, Font = Enum.Font.Gotham, TextSize = 11,
    TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top,
    TextWrapped = true, TextColor3 = C.MUTED, ZIndex = 7,
    Text = "Menu nay do nguoi dung tu viet o dang clone UI, khong phai cua SPDM Team. Tuong thich executor nao co loadstring + HttpGet; thieu readfile/setclipboard thi cac nut tuong ung se bao khong ho tro thay vi crash." }, PageHome)

-- ---------- Tab Script Hub ----------
local HubSearch = New("TextBox", { Position = UDim2.new(0, 8, 0, 8), Size = UDim2.new(1, -16, 0, 30),
    BackgroundColor3 = C.SURFACE, PlaceholderText = "Tim script theo ten/game (Enter de loc)...",
    Font = Enum.Font.Gotham, TextSize = 13, TextColor3 = C.TEXT, PlaceholderColor3 = C.MUTED,
    BorderSizePixel = 0, ClearTextOnFocus = false, ZIndex = 7 }, PageHub)
Corner(HubSearch, 8)
Stroke(HubSearch)

local HubList = New("ScrollingFrame", { Position = UDim2.new(0, 8, 0, 44),
    Size = UDim2.new(1, -16, 1, -52), BackgroundTransparency = 1, BorderSizePixel = 0,
    ScrollBarThickness = 4, AutomaticCanvasSize = Enum.AutomaticSize.Y,
    CanvasSize = UDim2.new(0, 0, 0, 0), ZIndex = 6 }, PageHub)
New("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, HubList)
New("UIPadding", { PaddingTop = UDim.new(0, 2), PaddingBottom = UDim.new(0, 8) }, HubList)

local HubRows = {}
for idx, entry in ipairs(NEO_CONFIG.SCRIPT_HUB) do
    local row = New("Frame", { Size = UDim2.new(1, -4, 0, 58), BackgroundColor3 = C.SURFACE,
        BorderSizePixel = 0, LayoutOrder = idx, ZIndex = 7 }, HubList)
    Corner(row, 10)
    Stroke(row)
    New("TextLabel", { Position = UDim2.new(0, 10, 0, 6), Size = UDim2.new(1, -170, 0, 20),
        BackgroundTransparency = 1, Font = Enum.Font.GothamBold, TextSize = 13,
        TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = C.TEXT,
        Text = tostring(entry.ten or ("Script " .. idx)), ZIndex = 8 }, row)
    New("TextLabel", { Position = UDim2.new(0, 10, 0, 28), Size = UDim2.new(1, -170, 0, 22),
        BackgroundTransparency = 1, Font = Enum.Font.Gotham, TextSize = 11,
        TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = true, TextColor3 = C.MUTED,
        Text = tostring(entry.game or ""), ZIndex = 8 }, row)
    MakeButton(row, "▶ Chay", UDim2.new(1, -76, 0, 8), UDim2.fromOffset(68, 42), true, function()
        SwitchPage(PageEditor)
        if type(entry.code) == "string" and entry.code ~= "" then
            NapSourceVaoEditor(entry.code, entry.ten)
            ChaySource(entry.code, tostring(entry.ten))
        elseif type(entry.link) == "string" and Trim(entry.link) ~= "" then
            task.spawn(function()
                Log("Dang tai script Hub: " .. tostring(entry.ten))
                local noiDung, loi = FetchRaw(Trim(entry.link))
                if not noiDung then
                    Log("Tai that bai: " .. tostring(loi), "err")
                    return
                end
                NapSourceVaoEditor(noiDung, tostring(entry.ten))
                ChaySource(noiDung, tostring(entry.ten), Trim(entry.link))
            end)
        else
            Log("Muc Hub nay chua co link/code. Sua bang SCRIPT_HUB o dau file.", "err")
        end
    end)
    MakeButton(row, "Copy", UDim2.new(1, -152, 0, 8), UDim2.fromOffset(68, 42), false, function()
        local text = entry.link
        if type(entry.code) == "string" and entry.code ~= "" then text = entry.code end
        if type(text) ~= "string" or text == "" then
            Log("Muc Hub nay khong co gi de copy.", "warn")
            return
        end
        if CopysVaoClipboard(text) then
            Log("Da copy link/code cua muc Hub.", "ok")
        elseif entry.link then
            UrlBox.Text = entry.link
            Log("Executor khong co clipboard: da dien link vao o URL o tab Editor.", "warn")
        end
    end)
    HubRows[#HubRows + 1] = { row = row, entry = entry }
end

Track(HubSearch.FocusLost:Connect(function(enter)
    local q = string.lower(Trim(HubSearch.Text or ""))
    for _, muc in ipairs(HubRows) do
        local hay = string.lower(tostring(muc.entry.ten or "") .. " " .. tostring(muc.entry.game or ""))
        muc.row.Visible = (q == "") or (hay:find(q, 1, true) ~= nil)
    end
    if not enter then return end
end))

-- ---------- Tab Settings ----------
New("TextLabel", { Position = UDim2.new(0, 10, 0, 8), Size = UDim2.new(1, -20, 0, 22),
    BackgroundTransparency = 1, Font = Enum.Font.GothamBold, TextSize = 16,
    TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = C.TEXT, Text = "Cai dat",
    ZIndex = 7 }, PageSettings)

local MauChuDao = { { ten = "Tim", c = Color3.fromRGB(124, 77, 255), c2 = Color3.fromRGB(59, 130, 246) },
    { ten = "Xanh duong", c = Color3.fromRGB(37, 99, 235), c2 = Color3.fromRGB(14, 165, 233) },
    { ten = "Do hong", c = Color3.fromRGB(219, 39, 119), c2 = Color3.fromRGB(249, 115, 22) },
    { ten = "Xanh la", c = Color3.fromRGB(5, 150, 105), c2 = Color3.fromRGB(132, 204, 22) } }
local mx = 10
for _, mau in ipairs(MauChuDao) do
    local b = New("TextButton", { Position = UDim2.new(0, mx, 0, 40), Size = UDim2.fromOffset(64, 34),
        BackgroundColor3 = mau.c, Text = mau.ten, Font = Enum.Font.GothamBold, TextSize = 11,
        TextColor3 = C.WHITE, BorderSizePixel = 0, ZIndex = 7, AutoButtonColor = true }, PageSettings)
    Corner(b, 9)
    Track(b.Activated:Connect(function()
        Accent, Accent2 = mau.c, mau.c2
        HeaderGrad.Color = ColorSequence.new(ColorKeypoint.new(0, Accent), ColorKeypoint.new(1, Accent2))
        for _, s in ipairs(AccentStrokes) do pcall(function() s.Color = Accent end) end
        for _, nb in ipairs(AccentButtons) do pcall(function() nb.BackgroundColor3 = Accent end) end
        SwitchPage(CurrentPage or PageHome)
        Log("Da doi mau chu dao: " .. mau.ten, "ok")
    end))
    mx = mx + 72
end

local FpsCapLabel = New("TextLabel", { Position = UDim2.new(0, 10, 0, 86),
    Size = UDim2.new(1, -20, 0, 20), BackgroundTransparency = 1, Font = Enum.Font.GothamBold,
    TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = C.TEXT,
    Text = "FPS cap: chua dat (executor khong co setfpscap hoac chua bam)", ZIndex = 7 }, PageSettings)
local CacMucFps = { 240, 165, 120, 60, 0 }
local VimucFps = 0
MakeButton(PageSettings, "↻ Doi FPS cap (240 → 165 → 120 → 60 → khong gioi han)", UDim2.new(0, 10, 0, 110),
    UDim2.new(1, -20, 0, 34), false, function()
        local f = EnvFn("setfpscap")
        VimucFps = VimucFps % #CacMucFps + 1
        local giaTri = CacMucFps[VimucFps]
        if not f then
            FpsCapLabel.Text = "FPS cap: executor khong co setfpscap()"
            Log("Executor khong co setfpscap nen khong doi duoc FPS cap tu Lua.", "warn")
            return
        end
        local ok, err = pcall(f, giaTri)
        FpsCapLabel.Text = ok
            and ("FPS cap: " .. (giaTri == 0 and "khong gioi han" or tostring(giaTri)))
            or ("FPS cap loi: " .. tostring(err))
        Log(FpsCapLabel.Text, ok and "ok" or "err")
    end)

MakeButton(PageSettings, "🧪 Test loadstring + HttpGet", UDim2.new(0, 10, 0, 154),
    UDim2.new(1, -20, 0, 34), true, function()
        local ok, err = Core.RunSource("return 1 + 1", {})
        Log(ok and "Test loadstring: OK" or ("Test loadstring loi: " .. tostring(err)), ok and "ok" or "err")
        task.spawn(function()
            local noiDung, loi = FetchRaw(NEO_CONFIG.TEST_URL)
            if noiDung then
                Log(string.format("Test HttpGet: OK (%d bytes).", #noiDung), "ok")
            else
                Log("Test HttpGet loi: " .. tostring(loi), "err")
            end
        end)
    end)

New("TextLabel", { Position = UDim2.new(0, 10, 0, 200), Size = UDim2.new(1, -20, 0, 110),
    BackgroundTransparency = 1, Font = Enum.Font.Gotham, TextSize = 12,
    TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top,
    TextWrapped = true, TextColor3 = C.MUTED, ZIndex = 7,
    Text = "Cac tuy chon chay script (tu dong boc ma hoa, chunked, queue teleport) nam o tab Editor.\n\n"
        .. "Cach chay file nay trong game: dan toan bo file vao executor roi Execute, "
        .. "hoac loadstring(game:HttpGet(SELF_RAW_URL))() sau khi dien SELF_RAW_URL o dau file.\n\n"
        .. "File nay khong tu tai gi khi mo menu. Moi lan bam Chay moi tai/chay script tuong ung." }, PageSettings)

MakeDestroyButton(PageSettings, UDim2.new(0, 10, 0, 322), UDim2.new(1, -20, 0, 34))

-- ---------- Tao 4 tab + nut Header + nut noi ----------
do
    local danhSach = {
        { "⌂", "Home", PageHome }, { "📜", "Hub", PageHub },
        { "✎", "Editor", PageEditor }, { "⚙", "Settings", PageSettings },
    }
    for _, muc in ipairs(danhSach) do
        local tab = MakeTab(muc[1], muc[2], muc[3])
        Track(tab.button.Activated:Connect(function() SwitchPage(tab.page) end))
    end
end

HeaderButton("✖", 44, function()
    Main.Visible = false
    Log("Da an menu. Cham nut noi Neo de mo lai.")
end)
HeaderButton("—", 86, function()
    Main.Visible = false
end)

local FloatBtn = New("TextButton", { Name = "NeoFloat", Size = UDim2.fromOffset(56, 56),
    Position = UDim2.new(1, -76, 1, -96), BackgroundColor3 = Accent, Text = "NEO",
    Font = Enum.Font.GothamBold, TextSize = 15, TextColor3 = C.WHITE,
    BorderSizePixel = 0, ZIndex = 20, AutoButtonColor = false }, Gui)
Corner(FloatBtn, 28)
Stroke(FloatBtn)
New("UIGradient", { Color = ColorSequence.new(ColorKeypoint.new(0, Accent),
    ColorKeypoint.new(1, Accent2)), Rotation = 45 }, FloatBtn)
local FloatSuppUntil = 0
local function DaoTrangThaiMenu()
    Main.Visible = not Main.Visible
    if Main.Visible then
        pcall(LamMoiThongTin)
        SwitchPage(CurrentPage or PageHome)
    end
end
MakeDraggable(FloatBtn, FloatBtn, nil, function(daDi)
    if daDi >= 10 then FloatSuppUntil = os.clock() + 0.35 end
end)
Track(FloatBtn.Activated:Connect(function()
    if os.clock() < FloatSuppUntil then
        FloatSuppUntil = 0
        return
    end
    DaoTrangThaiMenu()
end))
MakeDraggable(Main, DragHandle, nil)

if camera then
    Track(camera:GetPropertyChangedSignal("ViewportSize"):Connect(function()
        local moi = camera.ViewportSize
        if moi then
            local mw, mh = TinhKichThuocMenu(moi)
            Main.Size = UDim2.fromOffset(mw, mh)
        end
    end))
end

do
    local dem = 0
    local moc = os.clock()
    Track(RunService.RenderStepped:Connect(function()
        dem = dem + 1
        local bayGio = os.clock()
        if bayGio - moc >= 0.5 then
            FpsLabel.Text = string.format("FPS: %d", math.floor(dem / (bayGio - moc) + 0.5))
            dem, moc = 0, bayGio
        end
    end))
    Track(player.CharacterAdded:Connect(function()
        task.defer(function()
            if SpeedHienTai ~= 16 then ApSpeed() end
        end)
    end))
end

CapNhatBoDem()
LamMoiThongTin()
NapDanhSachDaLuu()
SwitchPage(PageEditor)
Log("Neo Menu da san sang. Tab Editor: dan script/link roi bam Execute.", "ok")
Log("Script dai tai tu URL chi hien xem truoc trong o nhap; ban day du nam trong bo nho.")
end) -- ket thuc pcall dung GUI

if not __guiBuildOk then
    _G.__NeoMenuBuildError = tostring(__guiBuildErr)
    warn("[Neo Menu] Loi dung GUI: " .. tostring(__guiBuildErr))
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
        chu.Text = "Neo Menu loi khi dung giao dien (v2.3):\n" .. tostring(__guiBuildErr):sub(1, 300)
        chu.Parent = hop
    end)
end

return Core
