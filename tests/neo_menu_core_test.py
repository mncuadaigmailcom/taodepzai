#!/usr/bin/env python3
"""Test cho arceus-x-neo-menu.lua (NEO MENU v1.0 viet lai, chay tren Delta).

Chay:  pip install lupa  roi  python3 tests/neo_menu_core_test.py
Khong co lupa thi tu bo qua (in SKIP).

A) Core thuan Lua: boc ma hoa nhieu lop, script dai (chunked), loi khong crash.
B) GUI smoke test tren mock Roblox + file API gia: dung menu 540x340, bam tab,
   Execute, Execute URL, luu script theo ten, Chay tu danh sach, Xoa.
"""
import sys
from pathlib import Path

try:
    from lupa import LuaRuntime
except ImportError:
    print("SKIP: chua cai lupa (pip install lupa)")
    sys.exit(0)

SRC = Path(__file__).with_name("..").joinpath("arceus-x-neo-menu.lua").resolve().read_text(encoding="utf-8")
PASSED = 0


def ok(name):
    global PASSED
    PASSED += 1
    print(f"  ok {PASSED:02d} - {name}")


def steps_of(t):
    return [] if t is None else [t[i] for i in range(1, len(t) + 1)]


print("A) Core - script dai & da ma hoa")
lua = LuaRuntime(unpack_returned_tuples=True)
core = lua.execute(SRC)
assert core is not None
assert core.version == "1.0-new.1", core.version
ok("ban moi v1.0-new.1 nap duoc, tra ve Core khi khong co Roblox")

lua.execute("""
function __reset() __neo_marker = nil __neo_len = nil end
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
    return core.RunSource(src, opts if opts is not None else lua.table())


INNER = "local v = 777 __neo_marker = v"

r = run(INNER)
assert r[0] is True and marker() == 777, r
ok("script thuong chay duoc")

r = run(f"loadstring({core.LuaQuote(INNER)})()")
assert r[0] is True and marker() == 777 and "peel:string-literal" in steps_of(r[2]), r
ok("boc loadstring(\"...\")()")

nums = ",".join(str(b) for b in INNER.encode())
r = run(f"loadstring(string.char({nums}))()")
assert r[0] is True and marker() == 777 and "peel:string-char" in steps_of(r[2]), r
ok("boc loadstring(string.char(...))()")

assert core.Base64Decode(core.Base64Encode(INNER)) == INNER
assert core.Base64Decode("aGVsbG8=") == "hello" and core.Base64Decode("aGVsbG8") == "hello"
assert core.Base64Decode("!!sai!!") is None
ok("Base64 encode/decode dung, tu choi chuoi la")

b64 = core.Base64Encode(INNER)
r = run(b64)
assert r[0] is True and marker() == 777 and "peel:base64" in steps_of(r[2]), r
ok("chay blob Base64 tran")

r = run(f'loadstring("{b64}")()')
assert r[0] is True and marker() == 777, r
ok("chay Base64 trong loadstring (2 lop)")

r = run(core.Base64Encode(f"loadstring({core.LuaQuote(INNER)})()"))
assert r[0] is True and marker() == 777, r
ok("chay Base64(loadstring(...)) (2 lop nguoc)")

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
ok("boc loadstring(game:HttpGet(url))()")

r = run('loadstring(game:HttpGet("https://example/wrapped.lua"))()', fetch_opts)
assert r[0] is True and marker() == 556, r
ok("HttpGet tra ve script boc tiep lop nua")

r = run('loadstring(game:HttpGet("https://example/404.lua"))()', fetch_opts)
assert r[0] is False and r[1], r
ok("fetch 404: khong crash")

r = run("local x = = 1")
assert r[0] is False and "compile" in str(r[1]), r
ok("hong cu phap: bao loi sach")

r = run("error('boom-test')")
assert r[0] is False and "boom-test" in str(r[1]), r
ok("loi runtime: bat duoc, khong sap menu")

lua.execute("__neo_marker = 111")
fn, _err = core.CompileCheck("__neo_marker = 222")
assert fn is not None and marker() == 111
assert core.CompileCheck("local = =")[0] is None
ok("CompileCheck khong chay code")

assert core.PeelOne('print("hello")') is None
assert core.PeelOne('local s = "code"') is None
assert core.PeelOne("local x = 1 print(x)") is None
ok("khong boc nham script thuong")

long_line = "__neo_marker = '" + "a" * 5000 + "'"
flat = core.SplitChunks(long_line, 1000)
parts = [flat[i] for i in range(1, len(flat) + 1)]
assert "".join(parts) == long_line and max(len(x) for x in parts) <= 1000
ok("SplitChunks dong dai 5000: cat <1000/manh, ghep nguyen ven")

multi = ("dong mot\n" + "x" * 3000 + "\n__neo_marker = 1\n" + "y" * 3000)
flat = core.SplitChunks(multi, 700)
parts = [flat[i] for i in range(1, len(flat) + 1)]
assert "".join(parts) == multi and max(len(x) for x in parts) <= 700
ok("SplitChunks nhieu dong dai: ghep nguyen ven")

lua.execute("__reset()")
loader, n_manh = core.BuildChunkedLoader(long_line + "\n__neo_len = #__neo_marker", 333)
r = core.RunSource(loader)
assert r[0] is True and lua.execute("return __neo_len") == 5000 and n_manh > 10, (r, n_manh)
ok(f"chunked loader ({n_manh} manh) chay dung")

lua.execute("__reset()")
long_src = "local s = string.rep('abcdefghij', 3000) __neo_len = #s __neo_marker = #s"
r = core.RunSource(long_src, lua.table(useChunks=True, chunkThreshold=10, chunkSize=20))
assert r[0] is True and lua.execute("return __neo_len") == 30000, r
assert any(st.startswith("chunked:") for st in steps_of(r[2])), r
ok("RunSource tu di duong chunked vuot nguong")

lua.execute("__reset()")
r = core.FetchAndRun("https://example/wrapped.lua", lua.table(fetch=lua.globals().__stub))
assert r[0] is True and marker() == 556 and steps_of(r[2])[0].startswith("fetch:"), r
ok("FetchAndRun tai URL roi chay")

assert run("   ")[0] is False and core.RunSource(123)[0] is False
assert core.Normalize("\ufeffprint(1)\r\nprint(2)\r") == "print(1)\nprint(2)"
ok("script rong/Normalize BOM+CRLF")

lua.globals().__src = "\x01\"back\\slash\"\nline2\t"
lua.globals().__q = core.LuaQuote(lua.globals().__src)
assert lua.execute("return load('return '..__q)() == __src") is True
ok("LuaQuote ghap dung chuoi kho")

xem_truoc, bi_cat = core.Preview("x" * 100, 10)
assert bi_cat is True and len(xem_truoc) < 100
assert core.Preview("ngan", 10) == ("ngan", False)
assert core.CountLines("a\nb\nc") == 3 and core.CountLines("") == 0
ok("Preview + CountLines cho o editor")

assert core.SanitizeName("hub blox fruit!") == "hub_blox_fruit"
assert core.SanitizeScriptName("  --abc-- ") == "abc"
assert core.SanitizeName("!!!") is None and core.SanitizeName(123) is None
assert len(core.SanitizeName("a" * 60)) == 48
ok("SanitizeName lam sach ten file")

env = lua.execute("return {loadstring = function() end, readfile = function() end}")
feats = core.DetectFeatures(env)
mp = {feats[i].name: feats[i].ok for i in range(1, len(feats) + 1)}
assert mp["loadstring"] is True and mp["readfile"] is True and mp["writefile"] is False
ok("DetectFeatures dung")

print("B) GUI smoke test tren mock Roblox + file API gia")
MOCK = r"""
__MockInstances = {}
local EVENTS = {Activated=true, InputBegan=true, InputChanged=true, FocusLost=true,
  JumpRequest=true, RenderStepped=true, CharacterAdded=true}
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
      if EVENTS[k] then return NewEvent(t, k) end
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
local HTTPsvc = { JSONEncode=function(self,t) return "{}" end, JSONDecode=function(self,s) return {} end,
  GetAsync=function(self,u) error("mock no net") end }
__MockPlayerGui = MockObj("PlayerGui")
local lp = { Name="MockPlayer", DisplayName="MockPlayer", UserId=42, Character=nil, __handlers={} }
lp.CharacterAdded = NewEvent(lp, "CharacterAdded")
function lp:WaitForChild(n) return __MockPlayerGui end
game = { GetService = function(self, name)
  if name=="Players" then return { LocalPlayer = lp } end
  if name=="UserInputService" then return UISobj end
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
local function FindBox(pred)
  for _, o in ipairs(__MockInstances) do
    if o.__cls == "TextBox" and pred(o) then return o end
  end
  return nil
end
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
  local o = FindBox(function(b) return b.__props.MultiLine == true end)
  if o then o.__props.Text = text return true end
  return false
end
function __MockCodeBoxText()
  local o = FindBox(function(b) return b.__props.MultiLine == true end)
  return o and o.__props.Text or nil
end
function __MockSetNameBox(text)
  local o = FindBox(function(b)
    return type(b.__props.PlaceholderText)=="string"
      and b.__props.PlaceholderText:find("Ten script de luu",1,true) ~= nil
  end)
  if o then o.__props.Text = text return true end
  return false
end
function __MockNameBoxY()
  local o = FindBox(function(b)
    return type(b.__props.PlaceholderText)=="string"
      and b.__props.PlaceholderText:find("Ten script de luu",1,true) ~= nil
  end)
  return o and o.__props.Position.Y.Offset or nil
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
core2 = lua2.execute(SRC)
assert core2 is not None
assert lua2.execute("return __NeoMenuGui ~= nil") is True
assert lua2.execute("return __NeoMenuBuildError") is None
assert lua2.execute("return __MockCount()") > 80
ok(f"dung GUI ban moi tren mock ({lua2.execute('return __MockCount()')} instance, khong loi, khong hop do)")

mw, mh = lua2.execute("return __MockMainSize()")
assert (mw, mh) == (540, 340), (mw, mh)
ok("kich thuoc 540x340 giong Banana Cat")

assert lua2.execute("return __MockNameBoxY()") == 204
ok("o nhap ten o y=204, thay ngay trong khung 340")

for ten_tab in ("Editor", "Saved", "Hub"):
    assert lua2.execute(f'return __MockFireTextContains("TextButton", "{ten_tab}")') is True, ten_tab
ok("bam ca 3 tab Editor/Saved/Hub khong loi")

lua2.execute('__MockFireTextContains("TextButton", "Editor")')
lua2.execute('__MockSetCodeBox("__mock_marker = 12345")')
assert lua2.execute('return __MockFireText("TextButton", "▶ Execute")') is True
assert lua2.execute("return __mock_marker") == 12345
ok("go code vao Editor -> Execute chay that")

lua2.execute("__mock_marker = nil")
lua2.execute('__MockSetCodeBox("__mock_marker = 1")')
lua2.execute('__MockSetNameBox("abc")')
assert lua2.execute('return __MockFireTextContains("TextButton", "🗑 Xoa")') is True
assert lua2.execute("return __MockCodeBoxText()") == ""
ok("nut Xoa don dep editor (ke ca o nhap ten phia duoi) khong loi")

# dien lai de luu theo ten
lua2.execute('__MockSetCodeBox("__mock_saved_marker = 4242")')
lua2.execute('__MockSetNameBox("hub blox fruit!")')
assert lua2.execute('return __MockFireText("TextButton", "💾 Luu kem ten")') is True
saved_content = lua2.execute("return __MockFS['neo-menu-scripts/hub_blox_fruit.lua']")
assert saved_content == "__mock_saved_marker = 4242", saved_content
ok("nhap ten + Luu kem ten: ghi dung file da lam sach ten")

lua2.execute("__mock_saved_marker = nil")
assert lua2.execute('return __MockFireText("TextButton", "Chay")') is True
assert lua2.execute("return __mock_saved_marker") == 4242
ok("bam Chay trong danh sach Saved: chay dung script")

lua2.execute('__MockSetNameBox("!!!")')
assert lua2.execute('return __MockFireText("TextButton", "💾 Luu kem ten")') is True
ok("ten khong hop le: bao loi sach, khong crash")

assert lua2.execute('return __MockFireText("TextButton", "Xoa")') is True
assert lua2.execute("return __MockFS['neo-menu-scripts/hub_blox_fruit.lua']") is None
ok("bam Xoa trong danh sach Saved: xoa file")

lua2.execute('for _, o in ipairs(__MockInstances) do if o.__cls=="TextBox" and o.__props.MultiLine~=true and not (type(o.__props.PlaceholderText)=="string" and o.__props.PlaceholderText:find("Ten script de luu",1,true)) and not (type(o.__props.PlaceholderText)=="string" and o.__props.PlaceholderText:find("Tim script",1,true)) then o.__props.Text = "https://mock.invalid/s.lua" end end')
lua2.execute("__mock_fetched_marker = nil")
assert lua2.execute('return __MockFireTextContains("TextButton", "Execute URL")') is True
assert lua2.execute("return __mock_fetched_marker") == 999
ok("Execute URL tai qua HttpGet roi chay")

print(f"\nOK: tat ca {PASSED} test deu pass (ban moi v1.0).")
