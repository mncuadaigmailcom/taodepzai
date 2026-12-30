-- ============================================================
-- tests/roblox_mock.lua — runtime Roblox giả (headless) để test hub
-- Mục tiêu: chạy được script Luau của hub trong Lua thuần, không cần Roblox.
-- Mọi instance là bảng Lua; signal được lưu lại để test "bấm nút".
-- ============================================================

local M = {}
local OUT = {}       -- mọi dòng print / warn
local ERRORS = {}    -- lỗi runtime trong signal handler / task
local THREADS = {}   -- luồng do task.spawn tạo
local TIMERS = {}    -- task.delay chờ chạy
local DEFERRED = {}  -- task.defer chờ chạy

local function recordErr(where, err)
  ERRORS[#ERRORS + 1] = where .. ": " .. tostring(err)
end

-- ---------- print / warn ----------
local function join(args, first, last)
  local parts = {}
  for i = first, last do parts[#parts + 1] = tostring(args[i]) end
  return table.concat(parts, " ")
end
function print(...)
  OUT[#OUT + 1] = join({...}, 1, select("#", ...))
end
function warn(...)
  OUT[#OUT + 1] = "WARN " .. join({...}, 1, select("#", ...))
end

-- ---------- Signal ----------
local Signal = {}
Signal.__index = Signal
local function newSignal(name)
  local s = setmetatable({ _name = name, _handlers = {} }, Signal)
  return s
end
function Signal:Connect(fn)
  local h = { fn = fn, connected = true }
  self._handlers[#self._handlers + 1] = h
  return {
    Connected = true,
    Disconnect = function(self2) h.connected = false; self2.Connected = false end,
  }
end
Signal.Once = Signal.Connect
function Signal:fire(...)
  local args = {...}
  for _, h in ipairs(self._handlers) do
    if h.connected then
      local ok, err = pcall(h.fn, table.unpack(args, 1, select("#", args)))
      if not ok then recordErr("signal " .. tostring(self._name), err) end
    end
  end
end
function Signal:Wait() return nil end

-- ---------- JSON (cho HttpService) ----------
local function jsonEscape(s)
  s = s:gsub("\\", "\\\\"):gsub('"', '\\"'):gsub("\n", "\\n"):gsub("\r", "\\r"):gsub("\t", "\\t")
  return '"' .. s .. '"'
end
local function jsonEncode(v, depth)
  depth = depth or 0
  if depth > 32 then return "null" end
  local t = type(v)
  if v == nil then return "null" end
  if t == "boolean" then return tostring(v) end
  if t == "number" then
    if v ~= v or v == math.huge or v == -math.huge then return "null" end
    if v % 1 == 0 then return string.format("%d", v) end
    return tostring(v)
  end
  if t == "string" then return jsonEscape(v) end
  if t == "table" then
    local n = 0
    local maxI = 0
    local allInt = true
    for k, _ in pairs(v) do
      n = n + 1
      if type(k) == "number" and k % 1 == 0 and k >= 1 then
        if k > maxI then maxI = k end
      else
        allInt = false
      end
    end
    if allInt and n == maxI then
      local parts = {}
      for i = 1, n do parts[i] = jsonEncode(v[i], depth + 1) end
      return "[" .. table.concat(parts, ",") .. "]"
    end
    local keys = {}
    for k, _ in pairs(v) do keys[#keys + 1] = k end
    table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
    local parts = {}
    for _, k in ipairs(keys) do
      parts[#parts + 1] = jsonEscape(tostring(k)) .. ":" .. jsonEncode(v[k], depth + 1)
    end
    return "{" .. table.concat(parts, ",") .. "}"
  end
  return "null"
end

local jsonDecode
do
  local function fail(msg) error("JSONDecode: " .. msg, 0) end
  local function makeParser(str)
    local pos = 1
    local function skip() pos = str:find("[^ \t\r\n]", pos) or (#str + 1) end
    local parseValue
    local function parseString()
      if str:sub(pos, pos) ~= '"' then fail("expected string at " .. pos) end
      pos = pos + 1
      local out = {}
      while true do
        local c = str:sub(pos, pos)
        if c == "" then fail("unterminated string") end
        if c == '"' then pos = pos + 1 break end
        if c == "\\" then
          local n = str:sub(pos + 1, pos + 1)
          pos = pos + 2
          if n == "n" then out[#out + 1] = "\n"
          elseif n == "t" then out[#out + 1] = "\t"
          elseif n == "r" then out[#out + 1] = "\r"
          elseif n == "u" then
            local hex = str:sub(pos, pos + 3)
            out[#out + 1] = utf8 and utf8.char(tonumber(hex, 16) or 63) or "?"
            pos = pos + 4
          else out[#out + 1] = n end
        else
          out[#out + 1] = c
          pos = pos + 1
        end
      end
      return table.concat(out)
    end
    local function parseNumber()
      local s, e = str:find("^-?%d+%.?%d*[eE]?[+-]?%d*", pos)
      if not s then fail("bad number at " .. pos) end
      pos = e + 1
      return tonumber(str:sub(s, e)) or 0
    end
    local function parseArray()
      pos = pos + 1 -- [
      local out = {}
      skip()
      if str:sub(pos, pos) == "]" then pos = pos + 1 return out end
      while true do
        skip()
        out[#out + 1] = parseValue()
        skip()
        local c = str:sub(pos, pos)
        if c == "," then pos = pos + 1
        elseif c == "]" then pos = pos + 1 break
        else fail("expected , or ] at " .. pos) end
      end
      return out
    end
    local function parseObject()
      pos = pos + 1 -- {
      local out = {}
      skip()
      if str:sub(pos, pos) == "}" then pos = pos + 1 return out end
      while true do
        skip()
        local k = parseString()
        skip()
        if str:sub(pos, pos) ~= ":" then fail("expected : at " .. pos) end
        pos = pos + 1
        skip()
        out[k] = parseValue()
        skip()
        local c = str:sub(pos, pos)
        if c == "," then pos = pos + 1
        elseif c == "}" then pos = pos + 1 break
        else fail("expected , or } at " .. pos) end
      end
      return out
    end
    parseValue = function()
      skip()
      local c = str:sub(pos, pos)
      if c == "{" then return parseObject() end
      if c == "[" then return parseArray() end
      if c == '"' then return parseString() end
      if str:sub(pos, pos + 3) == "true" then pos = pos + 4 return true end
      if str:sub(pos, pos + 4) == "false" then pos = pos + 5 return false end
      if str:sub(pos, pos + 3) == "null" then pos = pos + 4 return nil end
      return parseNumber()
    end
    return function()
      local v = parseValue()
      skip()
      if pos <= #str then fail("trailing data at " .. pos) end
      return v
    end
  end
  jsonDecode = function(txt)
    if type(txt) ~= "string" then error("JSONDecode expects string", 0) end
    return makeParser(txt)()
  end
end

-- ---------- typeof / math.clamp ----------
function typeof(v)
  local t = type(v)
  if t ~= "table" then return t end
  if getmetatable(v) and getmetatable(v).__rbxType then return getmetatable(v).__rbxType end
  if v.ClassName then return "Instance" end
  return "table"
end
if not math.clamp then
  math.clamp = function(x, lo, hi)
    if x < lo then return lo end
    if x > hi then return hi end
    return x
  end
end

-- ---------- Instance ----------
local SIGNAL_NAMES = {
  Activated = true, InputChanged = true, InputObject = true, MouseEnter = true, MouseLeave = true, MouseButton1Down = true,
  MouseButton1Up = true, MouseButton1Click = true, InputBegan = true, InputEnded = true,
  Changed = true, ChildAdded = true, ChildRemoved = true, AncestryChanged = true,
  FocusLost = true, TouchTap = true, Destroying = true,
  PlayerAdded = true, PlayerRemoving = true, CharacterAdded = true, CharacterRemoving = true,
  Heartbeat = true, RenderStepped = true, Stepped = true, ErrorMessageChanged = true,
  TeleportInitFailed = true, MessageOut = true, Completed = true, OnClientEvent = true,
}

local instMethods = {}
local function findChild(self, name, recursive)
  for _, c in ipairs(self._children) do
    if c.Name == name then return c end
    if recursive then
      local hit = findChild(c, name, true)
      if hit then return hit end
    end
  end
  return nil
end
local function collectDescendants(self, out)
  out = out or {}
  for _, c in ipairs(self._children) do
    out[#out + 1] = c
    collectDescendants(c, out)
  end
  return out
end
instMethods.IsA = function(self, cls) return self.ClassName == cls end
instMethods.IsDescendantOf = function(self, anc)
  local cur = self.Parent
  while cur do
    if cur == anc then return true end
    cur = rawget(cur, "Parent")
  end
  return false
end
instMethods.GetChildren = function(self)
  local out = {}
  for i, c in ipairs(self._children) do out[i] = c end
  return out
end
instMethods.GetDescendants = function(self) return collectDescendants(self) end
instMethods.FindFirstChild = function(self, name, recursive) return findChild(self, name, recursive) end
instMethods.FindFirstChildOfClass = function(self, cls)
  for _, c in ipairs(self._children) do
    if c.ClassName == cls then return c end
  end
  return nil
end
instMethods.WaitForChild = function(self, name) return findChild(self, name, false) end
instMethods.Destroy = function(self)
  local p = rawget(self, "Parent")
  if p and p._children then
    for i, c in ipairs(p._children) do
      if c == self then table.remove(p._children, i) break end
    end
  end
  rawset(self, "Parent", nil)
  rawset(self, "_destroyed", true)
end
instMethods.ClearAllChildren = function(self)
  for _, c in ipairs(self._children) do c:Destroy() end
end
instMethods.SetAttribute = function(self, k, v) self._attrs[k] = v end
instMethods.GetAttribute = function(self, k) return self._attrs[k] end
instMethods.GetPropertyChangedSignal = function(self, prop)
  local key = "_sig_" .. tostring(prop)
  local s = rawget(self, key)
  if not s then s = newSignal(key); rawset(self, key, s) end
  return s
end
instMethods.CaptureFocus = function() end
instMethods.ReleaseFocus = function() end
instMethods.ReleaseMouseCapture = function() end

local instanceMT = {}
instanceMT.__index = function(t, k)
  local v = rawget(t, k)
  if v ~= nil then return v end
  if SIGNAL_NAMES[k] then
    local s = newSignal(k)
    rawset(t, k, s)
    return s
  end
  return instMethods[k]
end
instanceMT.__newindex = function(t, k, v)
  if k == "Parent" then
    local old = rawget(t, "Parent")
    if old and old._children then
      for i, c in ipairs(old._children) do
        if c == t then table.remove(old._children, i) break end
      end
    end
    rawset(t, "Parent", v)
    if type(v) == "table" and v._children then v._children[#v._children + 1] = t end
    return
  end
  rawset(t, k, v)
end
instanceMT.__rbxType = "Instance"

local function newInstance(cls, parent)
  local o = setmetatable({
    ClassName = cls,
    Name = cls,
    _children = {},
    _attrs = {},
    _destroyed = false,
  }, instanceMT)
  if type(parent) == "table" and parent._children then
    o.Parent = parent
  end
  return o
end

Instance = { new = function(cls, parent) return newInstance(cls, parent) end }

-- ---------- Datatypes ----------
Vector2 = {}
Vector2.__index = Vector2
Vector2.__rbxType = "Vector2"
Vector2.new = function(x, y) return setmetatable({ X = x or 0, Y = y or 0 }, Vector2) end
Vector2.__add = function(a, b) return Vector2.new(a.X + b.X, a.Y + b.Y) end
Vector2.__sub = function(a, b) return Vector2.new(a.X - b.X, a.Y - b.Y) end
Vector2.__eq = function(a, b) return a.X == b.X and a.Y == b.Y end
Vector2.__tostring = function(v) return v.X .. ", " .. v.Y end
Vector2.zero = Vector2.new(0, 0)

Vector3 = {}
Vector3.__index = Vector3
Vector3.__rbxType = "Vector3"
Vector3.new = function(x, y, z) return setmetatable({ X = x or 0, Y = y or 0, Z = z or 0 }, Vector3) end
Vector3.__add = function(a, b) return Vector3.new(a.X + b.X, a.Y + b.Y, a.Z + b.Z) end
Vector3.__sub = function(a, b) return Vector3.new(a.X - b.X, a.Y - b.Y, a.Z - b.Z) end
Vector3.__eq = function(a, b) return a.X == b.X and a.Y == b.Y and a.Z == b.Z end
Vector3.__tostring = function(v) return v.X .. ", " .. v.Y .. ", " .. v.Z end
Vector3.zero = Vector3.new(0, 0, 0)

Color3 = {}
Color3.__index = Color3
Color3.__rbxType = "Color3"
local function mkColor(r, g, b) return setmetatable({ R = r, G = g, B = b }, Color3) end
Color3.new = function(r, g, b) return mkColor(r or 0, g or 0, b or 0) end
Color3.fromRGB = function(r, g, b) return mkColor((r or 0) / 255, (g or 0) / 255, (b or 0) / 255) end
Color3.fromHSV = function(h, s, v) return mkColor(v, v, v) end
Color3.__eq = function(a, b) return a.R == b.R and a.G == b.G and a.B == b.B end
Color3.__tostring = function(c)
  return string.format("Color3(%d, %d, %d)", c.R * 255, c.G * 255, c.B * 255)
end

UDim = {}
UDim.__index = UDim
UDim.__rbxType = "UDim"
UDim.new = function(s, o) return setmetatable({ Scale = s or 0, Offset = o or 0 }, UDim) end
UDim.__tostring = function(u) return u.Scale .. ", " .. u.Offset end

UDim2 = {}
UDim2.__index = UDim2
UDim2.__rbxType = "UDim2"
UDim2.new = function(xs, xo, ys, yo)
  return setmetatable({ X = UDim.new(xs, xo), Y = UDim.new(ys, yo) }, UDim2)
end
UDim2.__tostring = function(u)
  return string.format("{%s, %s}, {%s, %s}", u.X.Scale, u.X.Offset, u.Y.Scale, u.Y.Offset)
end
UDim2.fromScale = function(x, y) return UDim2.new(x, 0, y, 0) end
UDim2.fromOffset = function(x, y) return UDim2.new(0, x, 0, y) end

CFrame = {}
CFrame.__index = CFrame
CFrame.__rbxType = "CFrame"
CFrame.new = function(pos, lookAt)
  return setmetatable({ Position = (type(pos) == "table" and pos.Position) or pos or Vector3.new(0, 0, 0) }, CFrame)
end
CFrame.__tostring = function(c) return "CFrame(" .. tostring(c.Position) .. ")" end

TweenInfo = {}
TweenInfo.new = function(t, style, dir, rep, rev, delay)
  return { Time = t or 1, EasingStyle = style, EasingDirection = dir, RepeatCount = rep, Reverses = rev, DelayTime = delay }
end

-- Roblox: ColorSequenceKeypoint.new(time, color) / NumberSequenceKeypoint.new(time, value)
local function sequenceItem(t, v) return { Value = v, Time = t } end
NumberSequenceKeypoint = { new = sequenceItem }
NumberSequence = {
  new = function(a)
    if type(a) == "table" then return { Keypoints = a } end
    return { Keypoints = { { Value = a or 0, Time = 0 } } }
  end,
}
ColorSequenceKeypoint = { new = sequenceItem }
ColorSequence = {
  new = function(a)
    if type(a) == "table" then return { Keypoints = a } end
    return { Keypoints = { { Value = a or Color3.new(0, 0, 0), Time = 0 } } }
  end,
}

local enumItems = setmetatable({}, {
  __index = function(t, k)
    local item = setmetatable({ Name = k, Value = 0, EnumType = "Enum" }, {
      __tostring = function() return k end,
      __eq = function() return true end,
      __rbxType = "EnumItem",
    })
    t[k] = item
    return item
  end,
})
Enum = setmetatable({}, {
  __index = function(t, k)
    local e = setmetatable({ Name = k, EnumType = k }, {
      __index = enumItems,
      __tostring = function() return k end,
    })
    t[k] = e
    return e
  end,
})

-- ---------- task scheduler ----------
local function yieldIfInThread()
  local co, isMain = coroutine.running()
  if co and not isMain then coroutine.yield() end
end
local function runCoroutine(co, ...)
  local ok, err = coroutine.resume(co, ...)
  if not ok then recordErr("task.spawn", err) end
  return ok
end

task = {}
function task.spawn(fn, ...)
  local co = coroutine.create(fn)
  THREADS[#THREADS + 1] = co
  runCoroutine(co, ...)
  return co
end
function task.defer(fn, ...)
  DEFERRED[#DEFERRED + 1] = { fn = fn, args = {...} }
end
function task.delay(secs, fn, ...)
  TIMERS[#TIMERS + 1] = { fn = fn, args = {...}, secs = secs or 0 }
end
function task.wait(t)
  yieldIfInThread()
end
function task.cancel(co)
  if type(co) == "thread" then
    pcall(coroutine.close, co)
  end
end

-- ---------- TweenService ----------
local TweenService = {}
local tweenMT = { __index = {} }
function tweenMT.__index.Play(self)
  for k, v in pairs(self._goals or {}) do
    if type(v) == "table" and v.__isTweenGoal then
      -- tween 1 bước cho đủ
      self._target[k] = v.To
    else
      self._target[k] = v
    end
  end
  self.Playing = true
end
function tweenMT.__index.Cancel(self)
  self.Playing = false
end
function TweenService:Create(obj, info, goals)
  return setmetatable({ _target = obj, _goals = goals or {}, _info = info }, tweenMT)
end

-- ---------- game / services ----------
local serviceCache = {}
local function mkService(name)
  local s = newInstance("Service")
  s.Name = name
  return s
end
local function getService(self, name)
  local s = serviceCache[name]
  if not s then s = mkService(name); serviceCache[name] = s end
  return s
end

local Players = getService(nil, "Players")
Players.LocalPlayer = newInstance("Player")
Players.LocalPlayer.Name = "tester"
Players.LocalPlayer.UserId = 1
Players.LocalPlayer.Parent = Players
local playerGui = newInstance("PlayerGui")
playerGui.Name = "PlayerGui"
playerGui.Parent = Players.LocalPlayer
Players.GetPlayers = function(self)
  local list = {}
  for _, c in ipairs(self._children) do
    if c.ClassName == "Player" then list[#list + 1] = c end
  end
  return list
end
Players.LocalPlayerAdded = newSignal("LocalPlayerAdded")
Players.PlayerAdded = newSignal("PlayerAdded")
Players.PlayerRemoving = newSignal("PlayerRemoving")
Players.CharacterAutoLoads = true
Players.LocalPlayer.CharacterAdded = newSignal("CharacterAdded")

local RunService = getService(nil, "RunService")
RunService.Heartbeat = newSignal("Heartbeat")
RunService.RenderStepped = newSignal("RenderStepped")
RunService.Stepped = newSignal("Stepped")
RunService.PreRender = newSignal("PreRender")
RunService._bound = {}
RunService.BindToRenderStep = function(self, name, prio, fn) self._bound[name] = fn end
RunService.UnbindFromRenderStep = function(self, name) self._bound[name] = nil end
RunService.IsStudio = function() return false end
RunService.IsClient = function() return true end
RunService.IsServer = function() return false end
RunService.IsRunning = function() return true end

local UserInputService = getService(nil, "UserInputService")
UserInputService.InputBegan = newSignal("InputBegan")
UserInputService.InputEnded = newSignal("InputEnded")
UserInputService.InputChanged = newSignal("InputChanged")
UserInputService.WindowFocusReleased = newSignal("WindowFocusReleased")
UserInputService.TouchEnabled = false
UserInputService.KeyboardEnabled = true
UserInputService.MouseEnabled = true
UserInputService.GetFocusedTextBox = function() return nil end
UserInputService.GetKeysPressed = function() return {} end
UserInputService.IsKeyDown = function() return false end
UserInputService.GetMouseLocation = function() return Vector2.new(0, 0) end

local HttpService = getService(nil, "HttpService")
HttpService.JSONEncode = function(self, v) return jsonEncode(v) end
HttpService.JSONDecode = function(self, s) return jsonDecode(s) end
HttpService.RequestAsync = function(self, opts)
  return { StatusCode = 200, StatusMessage = "OK", Body = "", Headers = {} }
end

local TeleportService = getService(nil, "TeleportService")
TeleportService.TeleportInitFailed = newSignal("TeleportInitFailed")

local LogService = getService(nil, "LogService")
LogService.MessageOut = newSignal("MessageOut")

local GuiService = getService(nil, "GuiService")
GuiService.ErrorMessageChanged = newSignal("ErrorMessageChanged")
GuiService.GetGuiInset = function() return Vector2.new(0, 0) end
GuiService.SelectedObject = nil

local CoreGui = getService(nil, "CoreGui")
local StarterGui = getService(nil, "StarterGui")
local Lighting = getService(nil, "Lighting")
local ReplicatedStorage = getService(nil, "ReplicatedStorage")
local ServerScriptService = getService(nil, "ServerScriptService")

-- ---------- workspace ----------
workspace = mkService("Workspace")
workspace.CurrentCamera = newInstance("Camera")
workspace.CurrentCamera.Name = "Camera"
workspace.CurrentCamera.CameraType = Enum.CameraType.Custom
workspace.CurrentCamera.FieldOfView = 70
workspace.Gravity = 196.2
workspace.GetChildren = function(self) return instMethods.GetChildren(self) end
workspace.GetDescendants = function(self) return instMethods.GetDescendants(self) end
workspace.FindFirstChild = function(self, name, recursive) return findChild(self, name, recursive) end
workspace.Raycast = function(self, origin, dir, params) return nil end

-- ---------- game ----------
game = {
  JobId = "mock-job-id-1234",
  PlaceId = 1,
  Name = "MockDataModel",
  GetService = getService,
  GetChildren = function(self)
    local out = {}
    for _, s in pairs(serviceCache) do out[#out + 1] = s end
    return out
  end,
  FindService = getService,
}
game.Players = Players
game.Workspace = workspace

-- ---------- clipboard giả (cho S.CopyToClipboard) ----------
CLIPBOARD = { text = "" }
function setclipboard(t) CLIPBOARD.text = tostring(t); return true end
toclipboard = setclipboard
set_clipboard = setclipboard
function __MOCK_CLIPBOARD() return CLIPBOARD.text end

-- ---------- test helpers (Python gọi qua lupa) ----------
function __MOCK_OUT() return OUT end
function __MOCK_ERRORS() return ERRORS end
function __MOCK_RESET() OUT = {}; ERRORS = {}; THREADS = {}; TIMERS = {}; DEFERRED = {} end

-- chạy các hàng đợi: luồng đang treo 1 bước, timer, defer
function __MOCK_PUMP(rounds)
  rounds = rounds or 1
  for _ = 1, rounds do
    local n = #THREADS
    for i = 1, n do
      local co = THREADS[i]
      if type(co) == "thread" and coroutine.status(co) == "suspended" then
        runCoroutine(co)
      end
    end
    local pending = {}
    for i = 1, #TIMERS do pending[i] = TIMERS[i] end
    TIMERS = {}
    for _, tm in ipairs(pending) do
      local ok, err = pcall(tm.fn, table.unpack(tm.args, 1, select("#", tm.args)))
      if not ok then recordErr("task.delay", err) end
    end
    local d = DEFERRED
    DEFERRED = {}
    for _, job in ipairs(d) do
      local ok, err = pcall(job.fn, table.unpack(job.args, 1, select("#", job.args)))
      if not ok then recordErr("task.defer", err) end
    end
  end
end

function __MOCK_FIRE(obj, sig, ...)
  local s = obj[sig]
  if type(s) ~= "table" or not s.fire then
    error("không có signal " .. tostring(sig) .. " trên " .. tostring(obj and obj.Name), 2)
  end
  s:fire(...)
end

function __MOCK_COUNT(where, cls)
  local n = 0
  local function walk(inst)
    for _, c in ipairs(inst._children or {}) do
      if c.ClassName == cls then n = n + 1 end
      walk(c)
    end
  end
  walk(where)
  return n
end

function __MOCK_FIND(where, name, recursive)
  return findChild(where, name, recursive)
end

function __MOCK_NAMES(where, cls)
  local out = {}
  local function walk(inst)
    for _, c in ipairs(inst._children or {}) do
      if cls == nil or c.ClassName == cls then out[#out + 1] = c.Name .. ":" .. c.ClassName end
      walk(c)
    end
  end
  walk(where)
  return table.concat(out, "|")
end

-- expose services as globals (script test dùng trực tiếp)
_G.Players = Players
_G.RunService = RunService
_G.UserInputService = UserInputService
_G.TweenService = TweenService
_G.HttpService = HttpService
_G.GuiService = GuiService
_G.LogService = LogService
_G.TeleportService = TeleportService
_G.CoreGui = CoreGui
_G.StarterGui = StarterGui

M.jsonEncode = jsonEncode
M.jsonDecode = jsonDecode
M.errs = function() return ERRORS end
M.out = function() return OUT end
return M