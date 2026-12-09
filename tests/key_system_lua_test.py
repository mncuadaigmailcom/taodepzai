#!/usr/bin/env python3
"""Test Luau thật cho key-system.lua (chỉ Free_v5_).

Chạy:  pip install lupa  rồi  python3 tests/key_system_lua_test.py
Không có lupa thì test tự bỏ qua (in SKIP) thay vì báo lỗi.
Kiểm tra: biên dịch Luau, key JS-tạo -> Lua giải đúng, key gõ tay bị chặn
(YEU_CAU_TEN_TU_ROBLOX=true), key v4/v2/sửa 1 ký tự đều bị từ chối.
"""
import hashlib, hmac, base64, json, sys, time
from pathlib import Path

try:
    from lupa import LuaRuntime
except ImportError:
    print("SKIP: chưa cài lupa (pip install lupa)")
    sys.exit(0)

BI_MAT = b"z!V~~RO3mS2dCMvW-GE@#v2XYYuLsNoQKS5U0pGeAY5EOkd_"
BANG = "0123456789ABCDEFGHJKMNPQRSTVWXYZ"

def than_thiet_bi(ip):
    h = hashlib.sha256(b"taodepzai|thiet-bi|ip:" + ip.encode()).digest()
    out = ""
    for i in range(10):
        v = 0
        for j in range(i * 5, i * 5 + 5):
            v = v * 2 + ((h[j >> 3] >> (7 - (j & 7))) & 1)
        out += BANG[v]
    return out

def tao_key(ten, ms, co_tu_roblox):
    tb = than_thiet_bi("203.0.113.7")
    p = bytes([5, co_tu_roblox, 0, 42]) + ms.to_bytes(6, "big") + bytes([4]) + tb.encode() + ten.encode()
    utc = time.strftime("%Y-%m-%d %H:%M:%S", time.gmtime(ms / 1000)) + f".{ms % 1000:03d}"
    tron = b"tdz5|tron|" + tb.encode() + b"|" + ten.encode() + f"|{utc}|042|{co_tu_roblox}".encode()
    khoa_con = hmac.new(BI_MAT, tron, hashlib.sha256).digest()
    nonce = bytes([7]) * 16
    tag = hmac.new(khoa_con, b"tdz5|tag|" + nonce + p, hashlib.sha256).digest()
    khoa = hmac.new(BI_MAT, b"tdz5|enc|" + nonce + tag, hashlib.sha256).digest()
    ma = bytes(b ^ hashlib.sha256(khoa + bytes([i // 32])).digest()[i % 32] for i, b in enumerate(p))
    return "Free_v5_" + base64.urlsafe_b64encode(nonce + tag + ma).decode().rstrip("=")

src = Path(__file__).with_name("..").joinpath("key-system.lua").resolve().read_text(encoding="utf-8")
marker = "-- ================= Chọn nơi đặt GUI ================="
harness = (
    'game = { GetService = function(self, n) return { LocalPlayer = { Name="Player_01", DisplayName="Player_01", UserId=123 } } end,'
    ' HttpGet = function() error("no net") end }\n'
    'workspace = { GetServerTimeNow = function(self) return os.time() end }\n'
    + src[: src.index(marker)]
    + "\nreturn { GiaiMaKey = GiaiMaKey, KiemTraKey = KiemTraKey, MaHoaTen = MaHoaTen }\n"
)
lua = LuaRuntime()
fn = (lua.globals().loadstring or lua.globals().load)(harness)
assert callable(fn), f"Luau không biên dịch được: {fn}"
api = fn()

ms = int(time.time() * 1000)
key_roblox, key_tay = tao_key("Player_01", ms, 1), tao_key("Player_01", ms, 0)

tt = api.GiaiMaKey(key_roblox)
assert tt and tt["ten"] == "Player_01" and tt["tuRoblox"] is True and tt["soQuay"] == 42, dict(tt or {})
assert api.KiemTraKey(key_roblox)[0] is True, "key từ link Roblox phải hợp lệ"
assert api.KiemTraKey(key_tay)[0] is False, "key gõ tay phải bị chặn"
for bad in ("Free_v4_" + "A" * 50, "Free_v2_" + "A" * 20, key_roblox[:-2] + "AA"):
    assert api.GiaiMaKey(bad) is None and api.KiemTraKey(bad)[0] is False, bad
assert len(api.MaHoaTen("Player_01")) > 20
print("OK: Luau biên dịch + giải/kiểm tra Free_v5_ đúng, v4/v2/key sửa đều bị từ chối")

# Chạy toàn bộ loader với Roblox/executor giả, không gọi mạng ngoài.
loader = Path('banana-loader-fps.lua').read_text(encoding='utf-8')
old_loader = Path('banana-loader.lua').read_text(encoding='utf-8')
assert all(name not in loader for name in ('writefile', 'readfile', 'isfile', 'delfile', 'TEN_FILE_KEY', 'LUU_KEY')), 'Bản FPS không được đọc/ghi file key'
def run_loader(key, clipboard=True, status=200, username="Player_01", unsupported=False, repeat=False, quality=10, old=False, device_ip=None):
    runtime = LuaRuntime(unpack_returned_tuples=True)
    runtime.globals().input_key = key
    runtime.globals().status = status
    runtime.globals().username = username
    runtime.globals().unsupported = unsupported
    runtime.globals().quality = quality
    runtime.globals().device_ip = device_ip
    runtime.execute('''
        env = {Key = input_key}; calls = 0; ran = false; copied = nil; warnings = {}; file_calls = 0
        function writefile() file_calls = file_calls + 1 end
        function readfile() file_calls = file_calls + 1 end
        function isfile() file_calls = file_calls + 1 end
        function delfile() file_calls = file_calls + 1 end
        function getgenv() return env end
        task = {wait = function() end}
        rendering = {QualityLevel = {Value = quality}}
        function settings() if unsupported then error('unsupported') end; return {Rendering=rendering} end
        Enum = {QualityLevel = {Level04 = {Value = 4}, Level03 = {Value = 3}, Level02 = {Value = 2}}}
        effect = {Enabled = true, IsA = function(self, kind) return kind == 'PostEffect' end}
        other = {Enabled = true, IsA = function() return false end}
        lighting = {GlobalShadows = true, GetDescendants = function() return {effect, other} end}
        lighting.DescendantAdded = {Connect = function(self, callback)
          listener = callback
          local conn = {disconnected = false}
          function conn:Disconnect() self.disconnected = true end
          return conn
        end}
        heartbeat = {Connect = function(self, callback)
          listener = callback
          local conn = {disconnected = false}
          function conn:Disconnect() self.disconnected = true end
          return conn
        end}
        game = {IsLoaded = function() return true end,
          HttpGet = function(self, url) if device_ip then return device_ip end; error('no network') end,
          GetService = function(self, n)
            if n == 'Lighting' then if unsupported then error('unsupported') end; return lighting end
            if n == 'RunService' then return {Heartbeat = heartbeat} end
            return {LocalPlayer = {Name=username, DisplayName=username, UserId=123}}
          end}
        workspace = {GetServerTimeNow = function() return os.time() end}
        warn = function(s) table.insert(warnings, s) end
        loadstring = loadstring or load
        http_request = function(options)
          calls = calls + 1; requested = options.Url
          return {StatusCode = status, Body = 'ran = true'}
        end
    ''')
    if clipboard:
        runtime.execute('setclipboard = function(s) copied = s end')
    selected = old_loader if old else loader
    if device_ip is not None:
        selected = selected.replace('KIEM_TRA_THIET_BI  = false', 'KIEM_TRA_THIET_BI  = true')
    runtime.execute(selected)
    if repeat:
        runtime.execute('previous_monitor = env.__TAODEPZAI_LAG_MONITOR; env.Key = input_key')
        runtime.execute(loader)
    return runtime.globals()

bad = run_loader('wrong')
assert bad.calls == 0 and not bad.ran and '?mahoa=' in bad.copied and '#mahoa=' in bad.copied
assert bad.rendering.QualityLevel.Value == 10 and bad.lighting.GlobalShadows and bad.effect.Enabled
assert 'Player_01' not in bad.copied
# Cả query (trang main cũ) và fragment (trang mới) giải được đúng nội dung.
def decode_link_payload(encoded):
    raw = base64.urlsafe_b64decode(encoded + '=' * (-len(encoded) % 4))
    nonce, tag, ciphertext = raw[:8], raw[8:20], raw[20:]
    key = hmac.new(BI_MAT, b'tdz4|ten|enc|' + nonce + tag, hashlib.sha256).digest()
    stream = b''.join(hashlib.sha256(key + bytes([i])).digest() for i in range((len(ciphertext) + 31) // 32))
    plain = bytes(a ^ b for a, b in zip(ciphertext, stream))
    assert hmac.compare_digest(tag, hmac.new(BI_MAT, b'tdz4|ten|tag|' + nonce + plain, hashlib.sha256).digest()[:12])
    return plain.decode()
from urllib.parse import urlsplit, parse_qs
parts = urlsplit(bad.copied)
assert decode_link_payload(parse_qs(parts.query)['mahoa'][0]) == 'Player_01'
fragment = decode_link_payload(parse_qs(parts.fragment)['mahoa'][0])
assert fragment.startswith('Player_01|') and abs(int(fragment.split('|')[1]) - int(time.time())) < 10

no_copy = run_loader('wrong', clipboard=False)
assert no_copy.calls == 0 and len(no_copy.warnings) == 3
for rejected in (tao_key('OtherPlayer', ms, 1), tao_key('Player_01', ms - 25*3600*1000, 1)):
    assert run_loader(rejected).calls == 0
ok = run_loader(key_roblox)
assert ok.calls == 1 and ok.ran and ok.env.Key == 'bananahubcrackedbyx2rune'
assert ok.file_calls == 0 and bad.file_calls == 0, 'không được lưu hoặc đọc key từ file'
assert ok.rendering.QualityLevel.Value == 4 and ok.lighting.GlobalShadows and ok.effect.Enabled
assert ok.other.Enabled  # Không sửa ánh sáng, hiệu ứng hay đối tượng khác.
assert run_loader(key_tay, quality=2).rendering.QualityLevel.Value == 2  # Không tăng mức thấp.
assert run_loader(key_tay, quality=0).rendering.QualityLevel.Value == 0  # Giữ chế độ tự động.
again = run_loader(key_tay, repeat=True)
assert again.calls == 2 and again.rendering.QualityLevel.Value == 4
assert again.previous_monitor.disconnected
for _ in range(51): ok.listener(0.1)
assert ok.rendering.QualityLevel.Value == 3
for _ in range(51): ok.listener(0.1)
assert ok.rendering.QualityLevel.Value == 2
for _ in range(100): ok.listener(0.1)
assert ok.rendering.QualityLevel.Value == 2
smooth = run_loader(key_tay)
for _ in range(400): smooth.listener(0.016)
assert smooth.rendering.QualityLevel.Value == 4
smooth.listener(2)  # Một lần treo dài không tự hạ chất lượng.
assert smooth.rendering.QualityLevel.Value == 4
auto = run_loader(key_tay, quality=0)
for _ in range(51): auto.listener(0.1)
assert auto.rendering.QualityLevel.Value == 0
assert run_loader(key_tay, device_ip='203.0.113.7').ran
assert run_loader(key_tay, device_ip='203.0.113.8').calls == 0
assert run_loader(key_tay, unsupported=True).ran  # Executor không cho chỉnh thì vẫn chạy.
assert ok.env.__BANANA_SCRIPT_ROUTE == 'mainbf'
assert ok.requested == 'https://api.luaw.dev/files/v2/loaders/2fjgshkp97ydh9x546qfax2ytxywuvqx.lua'
failed = run_loader(key_roblox, status=500)
assert failed.calls == 1 and not failed.ran
assert any('HTTP 500' in failed.warnings[i] for i in range(1, len(failed.warnings) + 1))
print('OK: loader không GUI, key sai/khác tên/hết hạn, clipboard, key đúng và HTTP lỗi')

# Loader Banana phải nhận key nhập tên thủ công trên web, khác key-system.lua GUI.
manual = run_loader(key_tay)
assert manual.calls == 1 and manual.ran
old = run_loader(key_tay, old=True)
assert old.calls == 1 and old.ran and old.rendering.QualityLevel.Value == 10
assert old.lighting.GlobalShadows and old.effect.Enabled
if len(sys.argv) > 1:
    web = run_loader(sys.argv[1])
    assert web.calls == 1 and web.ran, 'Key do JavaScript trang tạo không được Banana loader nhận'
    assert web.env.Key == 'bananahubcrackedbyx2rune' and web.env.__BANANA_SCRIPT_ROUTE == 'mainbf'
    assert run_loader(sys.argv[1], username='OtherPlayer').calls == 0
    damaged = sys.argv[1][:20] + ('A' if sys.argv[1][20] != 'A' else 'B') + sys.argv[1][21:]
    assert run_loader(damaged).calls == 0
    print('OK: key tạo thật từ JavaScript trang được Banana loader chấp nhận')
