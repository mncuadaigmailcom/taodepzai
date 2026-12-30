#!/usr/bin/env python3
"""Test cho arceus-x-neo-menu.lua (menu kieu Arceus X Neo chay tren Delta/executor).

Chay:  pip install lupa  roi  python3 tests/neo_menu_core_test.py
Khong co lupa thi test tu bo qua (in SKIP) nhu tests/key_system_lua_test.py.

Hai phan:
  A) Core thuan Lua: boc ma hoa nhieu lop (loadstring HttpGet / string literal /
     string.char / base64 / hex-escape / decimal-escape / plain hex), script dai
     (SplitChunks ghep lai nguyen ven, chunked loader chay dung), CompileCheck
     khong chay code, loi cu phap/runtime khong nem ra ngoai, fallback ban goc.
  B) GUI smoke test bang mock Roblox toi gian (Instance/Enum/UDim2/game...):
     dung menu, bam cac tab, go code vao editor -> Execute, Execute URL qua
     game:HttpGet gia. Bat loi runtime luc dung GUI ma khong can vao game.
"""
import sys
from pathlib import Path

try:
    from lupa import LuaRuntime
except ImportError:
    print("SKIP: chua cai lupa (pip install lupa)")
    sys.exit(0)

SRC_PATH = Path(__file__).with_name("..").joinpath("arceus-x-neo-menu.lua").resolve()
SRC = SRC_PATH.read_text(encoding="utf-8")

PASSED = 0


def ok(name):
    global PASSED
    PASSED += 1
    print(f"  ok {PASSED:02d} - {name}")


def steps_of(t):
    if t is None:
        return []
    return [t[i] for i in range(1, len(t) + 1)]


# ============================================================================
# A) CORE
# ============================================================================
print("A) Core - xu ly script dai & da ma hoa")
lua = LuaRuntime(unpack_returned_tuples=True)
core = lua.execute(SRC)
assert core is not None, "file khong tra ve Core khi khong co Roblox"

lua.execute("function __reset() __neo_marker = nil __neo_len = nil end")
lua.execute("""
function __stub(url)
    if url == 'https://example/x.lua' then return '__neo_marker = 555' end
    if url == 'https://example/wrapped.lua' then return 'loadstring("__neo_marker = 556")()' end
    return nil, '404'
end
""")


def marker():
    return lua.execute("return __neo_marker")


def run(src, opts=None):
    lua.execute("__reset()")
    if opts is None:
        opts = lua.table()
    return core.RunSource(src, opts)


INNER = "local v = 777 __neo_marker = v"

r = run(INNER)
assert r[0] is True and marker() == 777, f"plain: {r}"
ok("script thuong chay duoc")

r = run(f"loadstring({core.LuaQuote(INNER)})()")
assert r[0] is True and marker() == 777 and "peel:string-literal" in steps_of(r[2]), r
ok("boc lop loadstring(\"...\")()")

nums = ",".join(str(b) for b in INNER.encode())
r = run(f"loadstring(string.char({nums}))()")
assert r[0] is True and marker() == 777 and "peel:string-char" in steps_of(r[2]), r
ok("boc lop loadstring(string.char(...))()")

b64 = core.Base64Encode(INNER)
assert core.Base64Decode(b64) == INNER and core.Base64Decode("aGVsbG8=") == "hello" \
    and core.Base64Decode("aGVsbG8") == "hello" and core.Base64Decode("!!khong-hop-le!!") is None
ok("Base64 encode/decode (co va khong padding, tu choi ky tu la)")

r = run(b64)
assert r[0] is True and marker() == 777 and "peel:base64" in steps_of(r[2]), r
ok("chay blob Base64 tran")

r = run(f'loadstring("{b64}")()')
assert r[0] is True and marker() == 777, r
ok("chay Base64 nam trong loadstring (2 lop)")

layer1 = f"loadstring({core.LuaQuote(INNER)})()"
r = run(core.Base64Encode(layer1))
assert r[0] is True and marker() == 777, r
ok("chay Base64(loadstring(...)) (2 lop nguoc chieu)")

r = run("".join(f"\\x{b:02x}" for b in INNER.encode()))
assert r[0] is True and marker() == 777 and "peel:hex-escape" in steps_of(r[2]), r
ok("chay blob \\xHH")

r = run("".join(f"\\{b:03d}" for b in INNER.encode()))
assert r[0] is True and marker() == 777 and "peel:decimal-escape" in steps_of(r[2]), r
ok("chay blob \\DDD thap phan")

r = run(INNER.encode().hex())
assert r[0] is True and marker() == 777 and "peel:hex" in steps_of(r[2]), r
ok("chay blob hex tran")

fetch_opts = lua.table(fetch=lua.globals().__stub)
r = run('loadstring(game:HttpGet("https://example/x.lua"))()', fetch_opts)
assert r[0] is True and marker() == 555, r
ok("boc loadstring(game:HttpGet(url))() bang fetch tiem vao")

r = run('loadstring(game:HttpGet("https://example/wrapped.lua"))()', fetch_opts)
assert r[0] is True and marker() == 556, r
ok("HttpGet tra ve script da boc tiep 1 lop nua")

r = run('loadstring(game:HttpGet("https://example/404.lua"))()', fetch_opts)
assert r[0] is False and r[1], r  # fetch fail -> thu ban goc, tra loi sach se
ok("fetch 404: khong crash, tra loi ro rang")

r = run("local x = = 1")
assert r[0] is False and "compile" in str(r[1]), r
ok("script hong cu phap: bao compile loi, khong nem exception")

r = run("error('boom-test')")
assert r[0] is False and "boom-test" in str(r[1]), r
ok("script loi runtime: bat duoc loi, khong sập menu")

lua.execute("__neo_marker = 111")
fn, err = core.CompileCheck("__neo_marker = 222")
assert fn is not None and marker() == 111, (fn, err, marker())
fn2, _ = core.CompileCheck("local = =")
assert fn2 is None
ok("CompileCheck bien dich ma khong chay code")

assert core.PeelOne('print("hello")') is None
assert core.PeelOne('local s = "code"') is None
assert core.PeelOne("local x = 1 print(x)") is None
ok("khong boc nham script thuong (print/assignment)")

long_line = "__neo_marker = '" + "a" * 5000 + "'"
chunks = [steps_of(core.SplitChunks(long_line, 1000))]
flat = core.SplitChunks(long_line, 1000)
parts = [flat[i] for i in range(1, len(flat) + 1)]
assert "".join(parts) == long_line and max(len(x) for x in parts) <= 1000 and len(parts) > 1
ok("SplitChunks: 1 dong dai 5000 ky tu cat <1000/manh, ghep lai nguyen ven")

multi = ("dòng một\n" * 1) + "x" * 3000 + "\n__neo_marker = 1\n" + "y" * 3000
flat = core.SplitChunks(multi, 700)
parts = [flat[i] for i in range(1, len(flat) + 1)]
assert "".join(parts) == multi and max(len(x) for x in parts) <= 700
ok("SplitChunks: nhieu dong dai, cat o dau dong khi co the, ghep lai nguyen ven")

lua.execute("__reset()")
loader, n_manh = core.BuildChunkedLoader(long_line + "\n__neo_len = #__neo_marker", 333)
r = core.RunSource(loader)
assert r[0] is True and lua.execute("return __neo_len") == 5000 and n_manh > 10, (r, n_manh)
ok(f"chunked loader ({n_manh} manh) chay dung script dai")

lua.execute("__reset()")
long_src = "local s = string.rep('abcdefghij', 3000) __neo_len = #s __neo_marker = #s"
r = core.RunSource(long_src, lua.table(useChunks=True, chunkThreshold=10, chunkSize=20))
assert r[0] is True and lua.execute("return __neo_len") == 30000, r
assert any(st.startswith("chunked:") for st in steps_of(r[2])), r
ok("RunSource tu di duong chunked khi vuot nguong")

lua.execute("__reset()")
r = core.FetchAndRun("https://example/wrapped.lua", lua.table(fetch=lua.globals().__stub))
assert r[0] is True and marker() == 556 and steps_of(r[2])[0].startswith("fetch:"), r
ok("FetchAndRun: tai URL roi chay (long script khong qua o nhap)")

r = run("   \n\t  ")
assert r[0] is False
assert core.RunSource(123)[0] is False
assert core.Normalize("\ufeffprint(1)\r\nprint(2)\r") == "print(1)\nprint(2)"
ok("script rong/hex-sai kieu: tu choi sach; Normalize bo BOM + CRLF")

lua.globals().__src = "\x01\"back\\slash\"\nline2\t"
lua.globals().__q = core.LuaQuote(lua.globals().__src)
assert lua.execute("return load('return '..__q)() == __src") is True
ok("LuaQuote ghap dung chuoi chua dau nhay/backslash/newline/byte la")

xem_truoc, bi_cat = core.Preview("x" * 100, 10)
assert bi_cat is True and len(xem_truoc) < 100 and "[" in xem_truoc
assert core.Preview("ngan", 10) == ("ngan", False)
assert core.CountLines("a\nb\nc") == 3 and core.CountLines("") == 0
ok("Preview cat ban xem truoc cho o editor + CountLines")

env = lua.execute("return {loadstring = function() end, readfile = function() end}")
feats = core.DetectFeatures(env)
mp = {feats[i].name: feats[i].ok for i in range(1, len(feats) + 1)}
assert mp["loadstring"] is True and mp["readfile"] is True and mp["setclipboard"] is False
ok("DetectFeatures phan loai dung ham co/khong co cua executor")

assert core.version == "2.3-clone.1", core.version
assert core.SanitizeScriptName("hub blox fruit!") == "hub_blox_fruit"
assert core.SanitizeScriptName("  --abc-- ") == "abc"
assert core.SanitizeScriptName("!!!") is None
assert core.SanitizeScriptName("   ") is None
assert core.SanitizeScriptName(123) is None
assert len(core.SanitizeScriptName("a" * 60)) == 48
assert "/" not in core.SanitizeScriptName("a/b\\c:d") and "\\" not in core.SanitizeScriptName("a/b\\c:d")
ok("SanitizeScriptName: ten co dau cach/ky tu la -> ten file an toan, ten rong -> nil")

assert "loadstring" and core.config.SELF_RAW_URL.startswith("https://raw.githubusercontent.com/")
ok("config SELF_RAW_URL la link raw cho Delta (loadstring(game:HttpGet(...))())")

# ============================================================================
# B) GUI SMOKE TEST bang mock Roblox
# ============================================================================
print("B) GUI smoke test (mock Roblox toi gian, khong can vao game)")
MOCK = r"""
__MockInstances = {}
local EVENT_NAMES = {Activated=true, InputBegan=true, InputChanged=true, FocusLost=true,
  MouseEnter=true, MouseLeave=true, JumpRequest=true, RenderStepped=true, CharacterAdded=true}
local function NewEvent(obj, name)
  local ev = {}
  function ev:Connect(cb)
    obj.__handlers[name] = obj.__handlers[name] or {}
    table.insert(obj.__handlers[name], cb)
    return { Disconnect = function() end }
  end
  return ev
end
local function MockObj(cls)
  local o = { __cls = cls, __props = {}, __handlers = {}, __children = {}, __destroyed = false }
  __MockInstances[#__MockInstances + 1] = o
  setmetatable(o, {
    __index = function(t, k)
      local v = t.__props[k]
      if v ~= nil then return v end
      if EVENT_NAMES[k] then return NewEvent(t, k) end
      if k == "GetPropertyChangedSignal" then
        return function(self, prop) return NewEvent(t, "PropChanged:" .. tostring(prop)) end
      end
      if k == "FindFirstChild" then
        return function(self, name)
          for _, ch in ipairs(t.__children) do if ch.__props.Name == name then return ch end end
          return nil
        end
      end
      if k == "FindFirstChildOfClass" then return function() return nil end end
      if k == "GetChildren" then return function(self) return t.__children end end
      if k == "IsA" then return function() return true end end
      if k == "Destroy" then return function(self) t.__destroyed = true end end
      return nil
    end,
    __newindex = function(t, k, v)
      t.__props[k] = v
      if k == "Parent" and type(v) == "table" and v.__children then
        table.insert(v.__children, t)
      end
    end })
  return o
end
Instance = { new = function(cls) return MockObj(cls) end }
Enum = setmetatable({}, { __index = function(_, _) return setmetatable({}, { __index = function(_, kk) return kk end }) end })
UDim2 = { new = function(a,b,c,d) return { X={Scale=a or 0,Offset=b or 0}, Y={Scale=c or 0,Offset=d or 0} } end }
UDim2.fromOffset = function(x,y) return UDim2.new(0,x,0,y) end
UDim2.fromScale = function(x,y) return UDim2.new(x,0,y,0) end
UDim = { new = function(a,b) return {Scale=a or 0, Offset=b or 0} end }
Color3 = { fromRGB = function(r,g,b) return {R=r,G=g,B=b} end }
ColorSequence = { new = function(...) return {kps={...}} end }
ColorKeypoint = { new = function(t,c) return {t,c} end }
NumberSequence = { new = function(a,b) return {a,b} end }
Vector2 = { new = function(x,y) return {X=x,Y=y} end }
Vector3 = { new = function(x,y,z) return {X=x,Y=y,Z=z} end }
typeof = function(v) return "Instance" end
task = { spawn=function(f,...) f(...) end, defer=function(f,...) f(...) end,
  delay=function(...) end, wait=function() end }
warn = function(...) end
local UISobj = MockObj("UserInputService")
local RSobj = MockObj("RunService")
local HTTPsvc = { JSONEncode=function(self,t) return "{}" end, JSONDecode=function(self,s) return {} end,
  GetAsync=function(self,u) error("mock no net") end }
__MockPlayerGui = MockObj("PlayerGui")
local lp = { Name="MockPlayer", DisplayName="MockPlayer", UserId=42, Character=nil, __handlers={} }
lp.CharacterAdded = NewEvent(lp, "CharacterAdded")
function lp:WaitForChild(n) return __MockPlayerGui end
game = { GetService = function(self, name)
  if name=="Players" then return { LocalPlayer = lp } end
  if name=="UserInputService" then return UISobj end
  if name=="RunService" then return RSobj end
  if name=="HttpService" then return HTTPsvc end
  return MockObj(name)
end }
game.HttpGet = function(self, url) return "__mock_fetched_marker = 999" end
workspace = { CurrentCamera = MockObj("Camera") }
workspace.CurrentCamera.ViewportSize = Vector2.new(900, 600)
gethui = function() return __MockPlayerGui end
getgenv = function() return _G end
__MockFS = {}
writefile = function(path, content) __MockFS[path] = content return true end
readfile = function(path)
  local c = __MockFS[path]
  if c == nil then error("mock: no file " .. tostring(path)) end
  return c
end
isfile = function(path) return __MockFS[path] ~= nil end
makefolder = function(path) return true end
listfiles = function(folder)
  local out = {}
  for k in pairs(__MockFS) do out[#out + 1] = k end
  return out
end
delfile = function(path) __MockFS[path] = nil return true end
function __MockFireText(cls, text, ev)
  for _, o in ipairs(__MockInstances) do
    if o.__cls==cls and o.__props.Text==text then
      local hs = o.__handlers[ev or "Activated"] or {}
      for _, cb in ipairs(hs) do cb() end
      return true
    end
  end
  return false
end
function __MockFireTextContains(cls, sub, ev)
  for _, o in ipairs(__MockInstances) do
    if o.__cls==cls and type(o.__props.Text)=="string" and o.__props.Text:find(sub,1,true) then
      local hs = o.__handlers[ev or "Activated"] or {}
      for _, cb in ipairs(hs) do cb() end
      return true
    end
  end
  return false
end
function __MockSetCodeBox(text)
  for _, o in ipairs(__MockInstances) do
    if o.__cls=="TextBox" and o.__props.MultiLine==true then o.__props.Text = text return true end
  end
  return false
end
function __MockSetUrlBox(text)
  for _, o in ipairs(__MockInstances) do
    if o.__cls=="TextBox" and o.__props.MultiLine~=true then o.__props.Text = text return true end
  end
  return false
end
function __MockSetNameBox(text)
  for _, o in ipairs(__MockInstances) do
    if o.__cls=="TextBox" and type(o.__props.PlaceholderText)=="string"
      and o.__props.PlaceholderText:find("Ten script de luu",1,true) then
      o.__props.Text = text return true
    end
  end
  return false
end
function __MockMainSize()
  for _, o in ipairs(__MockInstances) do
    if o.__props.Name=="Main" and o.__props.Size then
      return o.__props.Size.X.Offset, o.__props.Size.Y.Offset
    end
  end
  return nil, nil
end
function __MockCount() return #__MockInstances end
"""

lua2 = LuaRuntime(unpack_returned_tuples=True)
lua2.execute(MOCK)
core2 = lua2.execute(SRC)  # dung toan bo GUI tren mock: loi runtime se nem ra day
assert core2 is not None
assert lua2.execute("return __NeoMenuGui ~= nil") is True
assert lua2.execute("return __MockCount()") > 100
ok(f"dung GUI tren mock Roblox ({lua2.execute('return __MockCount()')} instance, khong loi)")

for ten_tab in ("Home", "Hub", "Editor", "Settings"):
    fired = lua2.execute(f'return __MockFireTextContains("TextButton", "{ten_tab}")')
    assert fired is True, ten_tab
ok("bam ca 4 tab Home/Hub/Editor/Settings khong loi")

lua2.execute('__MockSetCodeBox("__mock_marker = 12345")')
assert lua2.execute('return __MockFireText("TextButton", "▶ Execute")') is True
assert lua2.execute("return __mock_marker") == 12345
ok("go code vao Editor -> Execute chay that")

lua2.execute('__MockSetUrlBox("https://mock.invalid/script.lua")')
assert lua2.execute('return __MockFireTextContains("TextButton", "Execute URL")') is True
assert lua2.execute("return __mock_fetched_marker") == 999
ok("dien link -> Execute URL tai qua HttpGet roi chay")

assert lua2.execute('return __MockFireText("TextButton", "+")') is True
ok("nut Speed + o Home khong loi")

mw, mh = lua2.execute("return __MockMainSize()")
assert (mw, mh) == (540, 340), (mw, mh)
ok("kich thuoc menu 540x340 giong Banana Cat (script.js)")

lua2.execute("function __MockNameBoxY() for _,o in ipairs(__MockInstances) do "
             "if o.__cls=='TextBox' and type(o.__props.PlaceholderText)=='string' "
             "and o.__props.PlaceholderText:find('Ten script de luu',1,true) then "
             "return o.__props.Position.Y.Offset end end return nil end")
assert lua2.execute("return __MockNameBoxY()") == 212
ok("o nhap ten nam o y=212 (thay ngay khi mo Editor, khong can cuon)")

lua2.execute('__MockSetCodeBox("__mock_saved_marker = 4242")')
lua2.execute('__MockSetNameBox("hub blox fruit!")')
assert lua2.execute('return __MockFireText("TextButton", "💾 Luu kem ten")') is True
saved_content = lua2.execute("return __MockFS['neo-menu-scripts/hub_blox_fruit.lua']")
assert saved_content == "__mock_saved_marker = 4242", saved_content
ok("nhap ten + Luu kem ten: ghi file neo-menu-scripts/hub_blox_fruit.lua")

lua2.execute("__mock_saved_marker = nil")
assert lua2.execute('return __MockFireText("TextButton", "Chay")') is True
assert lua2.execute("return __mock_saved_marker") == 4242
ok("bam Chay o danh sach script da luu: chay dung script")

lua2.execute('__MockSetNameBox("!!!")')
assert lua2.execute('return __MockFireText("TextButton", "💾 Luu kem ten")') is True
ok("ten script khong hop le: bao loi sach se, khong crash")

assert lua2.execute('return __MockFireText("TextButton", "Xoa")') is True
assert lua2.execute("return __MockFS['neo-menu-scripts/hub_blox_fruit.lua']") is None
ok("bam Xoa o danh sach: xoa file script da luu")

print(f"\nOK: tat ca {PASSED} test deu pass (Core + GUI smoke).")
