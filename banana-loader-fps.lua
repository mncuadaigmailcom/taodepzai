-- Trình tải không GUI; nhập key qua getgenv().Key. Xem README.md.
repeat task.wait() until game:IsLoaded() and game:GetService("Players").LocalPlayer

--[[
    Banana loader không GUI: nhận key Free_v5_ từ trang taodepzai, kể cả key
    tạo khi nhập tên thủ công. Key phải đúng username Roblox và còn hạn 24 giờ.
    Key sai: sao chép link lấy key; key đúng: tải Banana Hub.
    Bí mật công khai nên không thể ngăn giả mạo key một cách an toàn.
]]

local CAU_HINH = {
    KEY_PREFIX         = "Free_v5_",      -- DUY NHẤT một loại key: Free_v5_
    YEU_CAU_TEN_TU_ROBLOX = false,        -- nhận cả key tạo bằng tên nhập trực tiếp trên trang
    KIEM_TRA_THIET_BI  = false,           -- false: đổi mạng sau khi lấy key vẫn dùng được (mã mạng chỉ để trộn khoá)
    HAN_KEY_GIAY       = 24 * 60 * 60,    -- hạn 24 giờ từ lúc hoàn thành nhiệm vụ cuối
    LECH_GIO_CHO_PHEP  = 5 * 60,          -- chặn key "từ tương lai" quá 5 phút
    KIEM_TRA_TEN       = true,            -- tên trong key phải trùng username Roblox
    CHAP_NHAN_TEN_HIEN_THI = false,       -- false: KHÔNG nhận DisplayName (không duy nhất, dễ mạo danh)
    LUU_KEY            = true,            -- lưu key đúng theo tài khoản, hết hạn tự xoá
    TEN_FILE_KEY       = "taodepzai_key_", -- + UserId + ".txt"
    SCRIPT_URL   = "https://mncuadaigmailcom.github.io/aiaiaitao2/script.js",
    LINK_LAY_KEY = "https://mncuadaigmailcom.github.io/taodepzai/", -- link TRỰC TIẾP, không rút gọn/trung gian
    TU_MO_TRINH_DUYET = true,             -- thử tự mở trang lấy key (executor chặn thì chỉ sao chép link)
    TIEU_DE      = "taodepzai · Key System",
    TEN_GUI      = "Taodepzai_KeySystem",
}

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer

-- ================= Tiện ích =================
local function Trim(s)
    s = s:gsub("^%s+", "")
    s = s:gsub("%s+$", "")
    return s
end

local B64_GIA_TRI = {}
do
    local bang = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_"
    for i = 1, #bang do B64_GIA_TRI[bang:sub(i, i)] = i - 1 end
end

-- base64url (không có dấu "=") -> mảng byte; nil nếu sai định dạng
local function GiaiBase64Url(s)
    if #s % 4 == 1 then return nil end
    local bytes, dem, soBit = {}, 0, 0
    for i = 1, #s do
        local v = B64_GIA_TRI[s:sub(i, i)]
        if not v then return nil end
        dem = dem * 64 + v
        soBit = soBit + 6
        if soBit >= 8 then
            soBit = soBit - 8
            local chia = 2 ^ soBit
            local byte = math.floor(dem / chia)
            dem = dem - byte * chia
            bytes[#bytes + 1] = byte
        end
    end
    if dem ~= 0 then return nil end -- bit thừa khác 0: key đã bị sửa
    return bytes
end

local function Utf8HopLe(s)
    local i, n = 1, #s
    while i <= n do
        local c = s:byte(i)
        local so, min
        if c < 0x80 then so, min = 0, 0
        elseif c >= 0xC2 and c <= 0xDF then so, min = 1, 0x80
        elseif c >= 0xE0 and c <= 0xEF then so, min = 2, 0x800
        elseif c >= 0xF0 and c <= 0xF4 then so, min = 3, 0x10000
        else return false end
        local cp = c % (2 ^ (6 - so + (so == 0 and 1 or 0)))
        for k = 1, so do
            local d = s:byte(i + k)
            if not d or d < 0x80 or d > 0xBF then return false end
            cp = cp * 64 + (d - 0x80)
        end
        if cp < min or cp > 0x10FFFF or (cp >= 0xD800 and cp <= 0xDFFF) then return false end
        i = i + so + 1
    end
    return true
end

-- Độ dài theo cách JavaScript đếm (UTF-16), để khớp giới hạn 32 ký tự của trang web
local function DoDaiJs(s)
    local n = 0
    for i = 1, #s do
        local c = s:byte(i)
        if c < 0x80 or c >= 0xC0 then n = n + 1 end -- đầu mỗi ký tự
        if c >= 0xF0 then n = n + 1 end             -- ký tự ngoài BMP (emoji) = 2 đơn vị
    end
    return n
end

-- ================= Phép toán bit =================
-- Roblox (Luau) luôn có bit32. Không có (Lua 5.1 thuần) thì tự tính bằng bảng tra từng byte.
local BXor, BAnd, RShift, RRotate
if type(bit32) == "table" and bit32.bxor and bit32.band and bit32.rshift and bit32.rrotate then
    BXor, BAnd, RShift, RRotate = bit32.bxor, bit32.band, bit32.rshift, bit32.rrotate
else
    local XOR_BYTE, AND_BYTE = {}, {}
    for a = 0, 255 do
        for b = 0, 255 do
            local x, y, gia, kqXor, kqAnd = a, b, 1, 0, 0
            for _ = 1, 8 do
                local bx, by = x % 2, y % 2
                if bx ~= by then kqXor = kqXor + gia end
                if bx == 1 and by == 1 then kqAnd = kqAnd + gia end
                x, y, gia = (x - bx) / 2, (y - by) / 2, gia * 2
            end
            XOR_BYTE[a * 256 + b] = kqXor
            AND_BYTE[a * 256 + b] = kqAnd
        end
    end
    local function TheoByte(bang, a, b)
        local kq, he = 0, 1
        for _ = 1, 4 do
            local x, y = a % 256, b % 256
            kq = kq + bang[x * 256 + y] * he
            a, b, he = (a - x) / 256, (b - y) / 256, he * 256
        end
        return kq
    end
    BXor = function(a, b) return TheoByte(XOR_BYTE, a, b) end
    BAnd = function(a, b) return TheoByte(AND_BYTE, a, b) end
    RShift = function(a, n) return math.floor(a / 2 ^ n) end
    RRotate = function(a, n)
        local thap = a % 2 ^ n
        return (a - thap) / 2 ^ n + thap * 2 ^ (32 - n)
    end
end

-- ================= SHA-256 / HMAC-SHA256 (trên mảng byte) =================
local K256 = {
    0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5, 0x3956c25b, 0x59f111f1, 0x923f82a4, 0xab1c5ed5,
    0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3, 0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174,
    0xe49b69c1, 0xefbe4786, 0x0fc19dc6, 0x240ca1cc, 0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da,
    0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7, 0xc6e00bf3, 0xd5a79147, 0x06ca6351, 0x14292967,
    0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13, 0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85,
    0xa2bfe8a1, 0xa81a664b, 0xc24b8b70, 0xc76c51a3, 0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070,
    0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5, 0x391c0cb3, 0x4ed8aa4a, 0x5b9cca4f, 0x682e6ff3,
    0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208, 0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2,
}
local H256 = { 0x6a09e667, 0xbb67ae85, 0x3c6ef372, 0xa54ff53a, 0x510e527f, 0x9b05688c, 0x1f83d9ab, 0x5be0cd19 }
local M32 = 4294967296

local function Sha256(dsByte)
    local n = #dsByte
    local m = {}
    for i = 1, n do m[i] = dsByte[i] end
    m[n + 1] = 0x80
    local tongDai = math.ceil((n + 9) / 64) * 64
    for i = n + 2, tongDai do m[i] = 0 end
    local soBit = n * 8
    for i = 0, 7 do
        m[tongDai - i] = soBit % 256
        soBit = math.floor(soBit / 256)
    end
    local h1, h2, h3, h4, h5, h6, h7, h8 = H256[1], H256[2], H256[3], H256[4], H256[5], H256[6], H256[7], H256[8]
    local w = {}
    for khoi = 0, tongDai - 1, 64 do
        for i = 0, 15 do
            local j = khoi + i * 4
            w[i] = ((m[j + 1] * 256 + m[j + 2]) * 256 + m[j + 3]) * 256 + m[j + 4]
        end
        for i = 16, 63 do
            local x, y = w[i - 15], w[i - 2]
            local s0 = BXor(BXor(RRotate(x, 7), RRotate(x, 18)), RShift(x, 3))
            local s1 = BXor(BXor(RRotate(y, 17), RRotate(y, 19)), RShift(y, 10))
            w[i] = (w[i - 16] + s0 + w[i - 7] + s1) % M32
        end
        local a, b, c, d, e, f, g, h = h1, h2, h3, h4, h5, h6, h7, h8
        for i = 0, 63 do
            local S1 = BXor(BXor(RRotate(e, 6), RRotate(e, 11)), RRotate(e, 25))
            local ch = BXor(g, BAnd(e, BXor(f, g)))
            local t1 = (h + S1 + ch + K256[i + 1] + w[i]) % M32
            local S0 = BXor(BXor(RRotate(a, 2), RRotate(a, 13)), RRotate(a, 22))
            local maj = BXor(BAnd(a, BXor(b, c)), BAnd(b, c))
            h, g, f, e, d, c, b, a = g, f, e, (d + t1) % M32, c, b, a, (t1 + S0 + maj) % M32
        end
        h1, h2, h3, h4 = (h1 + a) % M32, (h2 + b) % M32, (h3 + c) % M32, (h4 + d) % M32
        h5, h6, h7, h8 = (h5 + e) % M32, (h6 + f) % M32, (h7 + g) % M32, (h8 + h) % M32
    end
    local ra = {}
    for _, v in ipairs({ h1, h2, h3, h4, h5, h6, h7, h8 }) do
        ra[#ra + 1] = math.floor(v / 16777216)
        ra[#ra + 1] = math.floor(v / 65536) % 256
        ra[#ra + 1] = math.floor(v / 256) % 256
        ra[#ra + 1] = v % 256
    end
    return ra
end

local function HmacSha256(khoa, thongDiep)
    if #khoa > 64 then khoa = Sha256(khoa) end
    local trong, ngoai = {}, {}
    for i = 1, 64 do
        local b = khoa[i] or 0
        trong[i] = BXor(b, 0x36)
        ngoai[i] = BXor(b, 0x5C)
    end
    for i = 1, #thongDiep do trong[64 + i] = thongDiep[i] end
    local bamTrong = Sha256(trong)
    for i = 1, 32 do ngoai[64 + i] = bamTrong[i] end
    return Sha256(ngoai)
end

local function ByteCua(chuoi)
    local t = {}
    for i = 1, #chuoi do t[i] = chuoi:byte(i) end
    return t
end

local function Noi(...)
    local kq = {}
    for _, ds in ipairs({ ... }) do
        for i = 1, #ds do kq[#kq + 1] = ds[i] end
    end
    return kq
end

-- Lấy `so` bit (bit cao trước) bắt đầu từ bit thứ `tu` (tính từ 0) của mảng byte
local function LayBit(dsByte, tu, so)
    local v = 0
    for i = tu, tu + so - 1 do
        v = v * 2 + math.floor(dsByte[math.floor(i / 8) + 1] / 2 ^ (7 - i % 8)) % 2
    end
    return v
end

-- ================= Mã thiết bị =================
-- Mã gốc ("ip:" .. IP mạng) -> băm SHA-256 -> 10 ký tự + 2 ký tự kiểm tra.
-- Phải khớp chuanHoaMaThietBi / maKiemTraThietBi trong index.html.
local BANG_THIET_BI = "0123456789ABCDEFGHJKMNPQRSTVWXYZ" -- Crockford base32 (không có I, L, O, U)

local function KyTuThietBi(v) return BANG_THIET_BI:sub(v + 1, v + 1) end

local function ThanMaThietBi(maGoc)
    local bam = Sha256(ByteCua("taodepzai|thiet-bi|" .. maGoc))
    local kyTu = {}
    for i = 0, 9 do kyTu[#kyTu + 1] = KyTuThietBi(LayBit(bam, i * 5, 5)) end
    return table.concat(kyTu)
end

local function KiemTraThietBi(than)
    local bam = Sha256(ByteCua("taodepzai|kiem-tra|" .. than))
    return KyTuThietBi(LayBit(bam, 0, 5)) .. KyTuThietBi(LayBit(bam, 5, 5))
end

local function DinhDangThietBi(than)
    local d = than .. KiemTraThietBi(than)
    return d:sub(1, 4) .. "-" .. d:sub(5, 8) .. "-" .. d:sub(9, 12)
end

-- Mã thiết bị = băm của IP mạng (IPv4 công khai) của máy. Trang web tự lấy IP của điện thoại
-- lúc làm nhiệm vụ, script tự lấy IP lúc chơi -> phải cùng mạng (cùng wifi / 4G) mới khớp.
-- Phải khớp NGUON_IP / thanTuIp trong index.html.
local NGUON_IP = { "https://api.ipify.org", "https://ipv4.icanhazip.com", "https://v4.ident.me" }

-- "1.02.3.4\n" -> "1.2.3.4"; nil nếu không phải IPv4
local function ChuanHoaIp(s)
    if type(s) ~= "string" then return nil end
    local a, b, c, d = Trim(s):match("^(%d%d?%d?)%.(%d%d?%d?)%.(%d%d?%d?)%.(%d%d?%d?)$")
    if not a then return nil end
    local so = { tonumber(a), tonumber(b), tonumber(c), tonumber(d) }
    for i = 1, 4 do
        if so[i] > 255 then return nil end
    end
    return table.concat(so, ".")
end

local function LayIp()
    for _, url in ipairs(NGUON_IP) do
        local ok, kq = pcall(function() return game:HttpGet(url) end)
        local ip = ok and ChuanHoaIp(kq)
        if ip then return ip end
    end
    return nil
end

local THAN_THIET_BI, MA_THIET_BI -- nil khi chưa lấy được IP
local KhiDoiThietBi = function() end -- giao diện gắn vào sau

local function CapNhatThietBi()
    local ip = LayIp()
    if ip then
        THAN_THIET_BI = ThanMaThietBi("ip:" .. ip)
        MA_THIET_BI = DinhDangThietBi(THAN_THIET_BI)
    end
    KhiDoiThietBi()
    return THAN_THIET_BI
end

-- ================= Key Free_v5_ (loại key DUY NHẤT) =================
-- Free_v5_ + base64url( nonce 16 byte | tag 32 byte | bản mã )
--   bản rõ P = [5, cờ tên-từ-Roblox (0/1), số quay (2 byte), thời điểm ms (6 byte),
--               nhiệm vụ 1-4, mã thiết bị (10 ký tự), tên UTF-8]
--   chuỗi trộn = "tdz5|tron|" .. mã mạng .. "|" .. tên .. "|" .. "YYYY-MM-DD HH:MM:SS.mmm" (UTC)
--                .. "|" .. số quay 3 số .. "|" .. cờ
--   khoá con = HMAC-SHA256(BI_MAT, chuỗi trộn)
--   tag      = HMAC-SHA256(khoá con, "tdz5|tag|" .. nonce .. P)  -- giữ đủ 32 byte (256 bit)
--   khoá     = HMAC-SHA256(BI_MAT, "tdz5|enc|" .. nonce .. tag)
--   bản mã   = P XOR (SHA256(khoá..0) | SHA256(khoá..1) | ...)
-- Phải khớp BI_MAT / taoMaDemo trong index.html và tools/decode-demo.cjs.
local BI_MAT = ByteCua("z!V~~RO3mS2dCMvW-GE@#v2XYYuLsNoQKS5U0pGeAY5EOkd_")
local NONCE_B, TAG_B = 16, 32
local CO_DINH = NONCE_B + TAG_B + 21 -- nonce + tag + bản rõ tối thiểu (21 byte đầu, chưa gồm tên)
local NHAN_TAG, NHAN_KHOA = ByteCua("tdz5|tag|"), ByteCua("tdz5|enc|")

-- ms (UTC) -> "YYYY-MM-DD HH:MM:SS.mmm"; tự tính lịch (không phụ thuộc os.date / múi giờ máy)
local function NgayGioUtc(ms)
    local giay = math.floor(ms / 1000)
    local phanMs = ms - giay * 1000
    local ngay = math.floor(giay / 86400)
    local trongNgay = giay - ngay * 86400
    local z = ngay + 719468
    local ky = math.floor(z / 146097)
    local doe = z - ky * 146097
    local yoe = math.floor((doe - math.floor(doe / 1460) + math.floor(doe / 36524) - math.floor(doe / 146096)) / 365)
    local nam = yoe + ky * 400
    local doy = doe - (365 * yoe + math.floor(yoe / 4) - math.floor(yoe / 100))
    local mp = math.floor((5 * doy + 2) / 153)
    local ngayThang = doy - math.floor((153 * mp + 2) / 5) + 1
    local thang = mp < 10 and mp + 3 or mp - 9
    if thang <= 2 then nam = nam + 1 end
    return string.format("%04d-%02d-%02d %02d:%02d:%02d.%03d", nam, thang, ngayThang,
        math.floor(trongNgay / 3600), math.floor(trongNgay % 3600 / 60), trongNgay % 60, phanMs)
end

-- Chuỗi trộn từ bản rõ P (v5): mã mạng + tên + ngày giờ UTC + số quay + cờ tên-từ-Roblox
local function ChuoiTron(p)
    local soQuay = p[3] * 256 + p[4]
    local ms = 0
    for i = 5, 10 do ms = ms * 256 + p[i] end
    local kq = ByteCua("tdz5|tron|")
    for i = 12, 21 do kq[#kq + 1] = p[i] end
    kq[#kq + 1] = 124 -- "|"
    for i = 22, #p do kq[#kq + 1] = p[i] end
    local duoi = "|" .. NgayGioUtc(ms) .. "|" .. string.format("%03d", soQuay) .. "|" .. tostring(p[2])
    return Noi(kq, ByteCua(duoi))
end

local function ByteSangChuoi(dsByte, tu, den)
    local kyTu = {}
    for i = tu, den do kyTu[#kyTu + 1] = string.char(dsByte[i]) end
    return table.concat(kyTu)
end

-- Giải key Free_v5_; trả về nil nếu sai định dạng / sai tag / trường không hợp lệ
local function GiaiMaMoi(noiDung)
    local raw = GiaiBase64Url(noiDung)
    if not raw or #raw < CO_DINH + 1 or #raw > CO_DINH + 128 then return nil end
    local nonce, tag, banMa = {}, {}, {}
    for i = 1, NONCE_B do nonce[i] = raw[i] end
    for i = 1, TAG_B do tag[i] = raw[NONCE_B + i] end
    for i = NONCE_B + TAG_B + 1, #raw do banMa[#banMa + 1] = raw[i] end

    local khoa = HmacSha256(BI_MAT, Noi(NHAN_KHOA, nonce, tag))
    local p, dong = {}, nil
    for i = 1, #banMa do
        local viTri = (i - 1) % 32
        if viTri == 0 then dong = Sha256(Noi(khoa, { (i - 1) / 32 })) end
        p[i] = BXor(banMa[i], dong[viTri + 1])
    end

    -- Tag 256 bit phải khớp (so đủ 32 byte, không thoát sớm) -> sửa 1 ký tự là hỏng
    local khoaCon = HmacSha256(BI_MAT, ChuoiTron(p))
    local tagThat = HmacSha256(khoaCon, Noi(NHAN_TAG, nonce, p))
    local khac = 0
    for i = 1, TAG_B do
        if tagThat[i] ~= tag[i] then khac = khac + 1 end
    end
    if khac ~= 0 or p[1] ~= 5 or p[2] > 1 then return nil end

    local soQuay = p[3] * 256 + p[4]
    local thoiDiemMs = 0
    for i = 5, 10 do thoiDiemMs = thoiDiemMs * 256 + p[i] end
    local nv = p[11]
    local thietBi = ByteSangChuoi(p, 12, 21)
    local ten = ByteSangChuoi(p, 22, #p)
    if soQuay > 999 or thoiDiemMs <= 0 or thoiDiemMs > 8.64e15 or nv < 1 or nv > 4 then return nil end
    if thietBi:find("[^0-9A-HJKMNP-TV-Z]") then return nil end
    if ten == "" or not Utf8HopLe(ten) or ten ~= Trim(ten) or DoDaiJs(ten) > 32 then return nil end
    return {
        ten = ten, nhiemVu = "nv" .. nv, thoiDiem = math.floor(thoiDiemMs / 1000),
        soQuay = soQuay, thietBi = thietBi, phienBan = 5, tuRoblox = p[2] == 1,
    }
end

-- ================= Tên người chơi mã hoá (link "Lấy key") =================
-- tk = base64url( nonce 8 byte | tag 12 byte | tên XOR dòng khoá )
--   tag  = HMAC-SHA256(BI_MAT, "tdz4|ten|tag|" .. nonce .. tên) lấy 12 byte đầu
--   khoá = HMAC-SHA256(BI_MAT, "tdz4|ten|enc|" .. nonce .. tag); dòng khoá = SHA256(khoá .. 0) .. SHA256(khoá .. 1) ...
-- Trang web giải mã (giaiMaTen trong index.html): hợp lệ thì tự điền tên vào ô tên người chơi.
local B64_BANG = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_"
local function MaHoaBase64Url(ds)
    local kq = {}
    for i = 1, #ds, 3 do
        local a, b, c = ds[i], ds[i + 1], ds[i + 2]
        local n = a * 65536 + (b or 0) * 256 + (c or 0)
        local so = b == nil and 2 or (c == nil and 3 or 4)
        for k = 1, so do
            local v = math.floor(n / 2 ^ (18 - 6 * (k - 1))) % 64
            kq[#kq + 1] = B64_BANG:sub(v + 1, v + 1)
        end
    end
    return table.concat(kq)
end

local NHAN_TEN_TAG, NHAN_TEN_KHOA = ByteCua("tdz4|ten|tag|"), ByteCua("tdz4|ten|enc|")

local function NonceNgauNhien(so)
    local rng
    pcall(function() rng = Random.new() end)
    local kq = {}
    for i = 1, so do
        kq[i] = rng and rng:NextInteger(0, 255) or math.random(0, 255)
    end
    return kq
end

local function MaHoaTen(ten, nonce)
    nonce = nonce or NonceNgauNhien(8)
    local ban = ByteCua(ten)
    local tagDu = HmacSha256(BI_MAT, Noi(NHAN_TEN_TAG, nonce, ban))
    local tag = {}
    for i = 1, 12 do tag[i] = tagDu[i] end
    local khoa = HmacSha256(BI_MAT, Noi(NHAN_TEN_KHOA, nonce, tag))
    local ma, dong = {}, nil
    for i = 1, #ban do
        local viTri = (i - 1) % 32
        if viTri == 0 then dong = Sha256(Noi(khoa, { (i - 1) / 32 })) end
        ma[i] = BXor(ban[i], dong[viTri + 1])
    end
    return MaHoaBase64Url(Noi(nonce, tag, ma))
end

-- Trả về { ten, nhiemVu, thoiDiem (giây, UTC), soQuay, thietBi, phienBan = 5, tuRoblox } hoặc nil.
-- CHỈ nhận Free_v5_: mọi tiền tố khác (v4, v2, ...) đều trả nil.
local function GiaiMaKey(ma)
    if type(ma) ~= "string" then return nil end
    local noiDung = ma:match("^Free_v5_(.*)$")
    if not noiDung or #noiDung < 8 or #noiDung > 700 or noiDung:find("[^%w_%-]") then return nil end
    return GiaiMaMoi(noiDung)
end

-- ================= Thời gian & tên =================
local function BayGio()
    -- Ưu tiên giờ máy chủ Roblox: chỉnh đồng hồ máy không làm key sống lâu hơn
    local ok, t = pcall(function() return workspace:GetServerTimeNow() end)
    if ok and type(t) == "number" and t > 1e9 then return math.floor(t) end
    ok, t = pcall(function() return DateTime.now().UnixTimestamp end)
    if ok and type(t) == "number" and t > 1e9 then return t end
    return os.time()
end

local function DinhDangGio(t)
    local ok, kq = pcall(function()
        local d = os.date("*t", t)
        return string.format("%02d:%02d ngày %02d/%02d/%04d", d.hour, d.min, d.day, d.month, d.year)
    end)
    return ok and kq or tostring(t)
end

local function DinhDangConLai(giay)
    local gio = math.floor(giay / 3600)
    local phut = math.floor((giay % 3600) / 60)
    if gio > 0 then return gio .. " giờ " .. phut .. " phút" end
    return phut .. " phút"
end

local function ChuanHoaTen(s)
    s = Trim(tostring(s or ""))
    s = s:gsub("^@", "")
    return s:lower() -- chỉ đổi chữ ASCII, không làm hỏng chữ có dấu
end

local function TenKhop(tenTrongKey)
    local can = ChuanHoaTen(tenTrongKey)
    if can == ChuanHoaTen(player.Name) then return true end
    if CAU_HINH.CHAP_NHAN_TEN_HIEN_THI and player.DisplayName and can == ChuanHoaTen(player.DisplayName) then
        return true
    end
    return false
end

-- ================= Kiểm tra key =================
-- Trả về: ok, thongBaoLoi, thongTin
local function KiemTraKey(nhap)
    nhap = type(nhap) == "string" and Trim(nhap) or ""
    if nhap == "" then
        return false, "Bạn chưa nhập key!"
    end
    -- Lấy phần key trong đoạn dán vào (dán thừa chữ vẫn nhận)
    local ma = nhap:match("Free_v%d_[%w_%-]+")
    if not ma then
        return false, "Key sai! Key phải bắt đầu bằng \"" .. CAU_HINH.KEY_PREFIX .. "\""
    end
    if ma:sub(1, #CAU_HINH.KEY_PREFIX) ~= CAU_HINH.KEY_PREFIX then
        return false, "Chỉ nhận key Free_v5_. Key " .. ma:sub(1, 8)
            .. " không còn dùng được, hãy lấy key Free_v5_ mới trên trang web."
    end
    local thongTin = GiaiMaKey(ma)
    if not thongTin then
        return false, "Key không hợp lệ (bị sửa hoặc thiếu ký tự). Hãy sao chép lại key."
    end
    if CAU_HINH.KIEM_TRA_TEN and not TenKhop(thongTin.ten) then
        local tenHienThi = ""
        if CAU_HINH.CHAP_NHAN_TEN_HIEN_THI and player.DisplayName and player.DisplayName ~= player.Name then
            tenHienThi = " hoặc \"" .. tostring(player.DisplayName) .. "\""
        end
        return false, "Key này không phải của tài khoản " .. player.Name
            .. ". Trên web hãy nhập đúng tên \"" .. player.Name .. "\"" .. tenHienThi .. " rồi lấy key mới."
    end
    if CAU_HINH.YEU_CAU_TEN_TU_ROBLOX and not thongTin.tuRoblox then
        return false, "Key này tạo bằng tên gõ tay. Hãy nhấn \"Lấy key\" (1 lần), mở link (tên mã hoá) rồi lấy "
            .. CAU_HINH.KEY_PREFIX .. " mới."
    end
    local bayGio = BayGio()
    if thongTin.thoiDiem - bayGio > CAU_HINH.LECH_GIO_CHO_PHEP then
        return false, "Thời gian trong key ở tương lai. Kiểm tra lại giờ máy rồi lấy key mới."
    end
    local hetHan = thongTin.thoiDiem + CAU_HINH.HAN_KEY_GIAY
    thongTin.hetHan = hetHan
    if bayGio >= hetHan then
        return false, "Key đã hết hạn lúc " .. DinhDangGio(hetHan) .. ". Hãy lấy key mới."
    end
    if CAU_HINH.KIEM_TRA_THIET_BI and thongTin.thietBi ~= THAN_THIET_BI then
        -- Chưa có IP hoặc mạng vừa đổi -> lấy lại IP một lần rồi so tiếp
        CapNhatThietBi()
        if not THAN_THIET_BI then
            return false, "Không lấy được IP mạng để kiểm tra key. Kiểm tra kết nối rồi bấm Xác nhận lại.",
                { loi = "mang" }
        end
        if thongTin.thietBi ~= THAN_THIET_BI then
            return false, "Key này được tạo trên thiết bị / mạng khác (IP không khớp). Hãy mở trang lấy key "
                .. "bằng điện thoại này, cùng wifi hoặc 4G đang chơi, rồi lấy key mới.", { loi = "thiet_bi" }
        end
    end
    thongTin.conLai = hetHan - bayGio
    thongTin.ma = ma
    return true, nil, thongTin
end

-- ================= Lưu key (file của executor) =================
local FILE_KEY = CAU_HINH.TEN_FILE_KEY .. tostring(player.UserId) .. ".txt"

local function DocKeyDaLuu()
    local ok, noiDung = pcall(function()
        if isfile and not isfile(FILE_KEY) then return nil end
        return readfile(FILE_KEY)
    end)
    if ok and type(noiDung) == "string" then return Trim(noiDung) end
    return nil
end

local function LuuKey(ma)
    if not CAU_HINH.LUU_KEY then return end
    pcall(function() writefile(FILE_KEY, ma) end)
end

-- chiKhiLa: chỉ xoá nếu file vẫn đang chứa đúng key đó (không xoá nhầm key mới hơn)
local function XoaKeyDaLuu(chiKhiLa)
    pcall(function()
        if isfile and not isfile(FILE_KEY) then return end
        if chiKhiLa and DocKeyDaLuu() ~= chiKhiLa then return end
        if delfile then delfile(FILE_KEY) else writefile(FILE_KEY, "") end
    end)
end

-- Thông báo ngắn trong Roblox; nếu không hỗ trợ thì vẫn có thông tin ở console.
local function BaoLoi(message)
    warn("[Banana Loader] " .. message)
    pcall(function()
        game:GetService("StarterGui"):SetCore("SendNotification", {
            Title = "Banana Loader", Text = message, Duration = 10
        })
    end)
end

-- Không chạy mã từ xa nếu key không hợp lệ.
local hopLe, loi = KiemTraKey(getgenv().Key)
if not hopLe then
    -- Thời điểm Unix (giây) được mã hoá cùng username, không phải thời hạn link.
    local payload = tostring(player.Name) .. "|" .. tostring(BayGio())
    -- Trang GitHub Pages đang phát hành đọc ?mahoa=; fragment chứa cả tên và thời gian.
    -- Hai phần đều mã hoá, để tương thích trang cũ lẫn trang mới.
    local link = CAU_HINH.LINK_LAY_KEY .. "?mahoa=" .. MaHoaTen(tostring(player.Name))
        .. "#mahoa=" .. MaHoaTen(payload)
    local copy = setclipboard or toclipboard or (type(set_clipboard) == "function" and set_clipboard)
    local copied = false
    if type(copy) == "function" then copied = pcall(copy, link) end
    BaoLoi("Key không hợp lệ: " .. tostring(loi))
    if copied then BaoLoi("Đã sao chép link lấy key. Mở link để nhận key mới.")
    else BaoLoi("Không sao chép được link. Xem console để sao chép link.") end
    warn("[Banana Loader] Link lấy key: " .. link)
    return
end

-- Giới hạn chất lượng hiển thị ở mức vừa phải nếu đang đặt cao hơn.
-- Giữ nguyên bóng, hiệu ứng, vật thể và gameplay; không ép mức Automatic hay tăng mức thấp.
-- Một số executor không cho thay đổi Rendering.QualityLevel: bỏ qua nếu không hỗ trợ.
pcall(function()
    local rendering = settings().Rendering
    local current = rendering.QualityLevel
    local limit = Enum.QualityLevel.Level04
    if current.Value > limit.Value then rendering.QualityLevel = limit end
end)


-- Nếu nhiều khung hình liên tiếp chậm trong một khoảng theo dõi, giảm dần
-- chất lượng thêm từng mức (không dưới mức 2). Không thể cứu ứng dụng đã treo hẳn.
pcall(function()
    local env = getgenv()
    if env.__TAODEPZAI_LAG_MONITOR then
        pcall(function() env.__TAODEPZAI_LAG_MONITOR:Disconnect() end)
        env.__TAODEPZAI_LAG_MONITOR = nil
    end
    local rendering = settings().Rendering
    local signal = game:GetService("RunService").Heartbeat
    local elapsed, slow = 0, 0
    local levels = { [3] = Enum.QualityLevel.Level03, [2] = Enum.QualityLevel.Level02 }
    local connection
    connection = signal:Connect(function(dt)
        if type(dt) ~= "number" or dt <= 0 or dt > 1 then
            elapsed, slow = 0, 0 -- Không nhầm một lần treo dài/đổi tab là lag liên tục.
            return
        end
        elapsed = elapsed + dt
        if dt >= 0.08 then slow = slow + 1 end
        if elapsed < 5 then return end
        if slow >= 30 then
            pcall(function()
                local value = rendering.QualityLevel.Value
                local nextLevel = value > 4 and Enum.QualityLevel.Level04 or levels[value - 1]
                if value > 2 and nextLevel then rendering.QualityLevel = nextLevel end
            end)
        end
        elapsed, slow = 0, 0
    end)
    env.__TAODEPZAI_LAG_MONITOR = connection
end)

getgenv().Key = "bananahubcrackedbyx2rune"
getgenv().__BANANA_SCRIPT_ROUTE = "mainbf"
local requestFn = http_request or request or (syn and syn.request)
local ok, err = pcall(function()
    if type(requestFn) ~= "function" then error("Executor không hỗ trợ HTTP request") end
    local response = requestFn({Url = "https://api.luaw.dev/files/v2/loaders/2fjgshkp97ydh9x546qfax2ytxywuvqx.lua", Method = "GET"})
    if type(response) ~= "table" or type(response.Body) ~= "string" or (response.StatusCode and (response.StatusCode < 200 or response.StatusCode >= 300)) then
        error("Không tải được Banana Hub loader (HTTP " .. tostring(response and response.StatusCode or "không rõ") .. ")")
    end
    local chunk, compileErr = loadstring(response.Body)
    if not chunk then error("Banana Hub loader không biên dịch được: " .. tostring(compileErr)) end
    chunk()
end)
if not ok then
    BaoLoi("Lỗi tải/chạy Banana Hub; xem console để biết chi tiết.")
    warn("[Banana Loader] Chi tiết: " .. tostring(err))
end
