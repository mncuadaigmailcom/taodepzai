
local Players = game:GetService("Players") local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService") local UserInputService = game:GetService("UserInputService") local HttpService = game:GetService("HttpService")
local TeleportService = game:GetService("TeleportService")
local player = Players.LocalPlayer local playerGui = player:WaitForChild("PlayerGui") local camera = workspace.CurrentCamera
local targetGui = playerGui pcall(function() if type(gethui) == "function" then local hui = gethui() if hui then targetGui = hui end end end)
do local old = _G.BananaCatHub_MV if old then if old.StopAll then pcall(old.StopAll) end
old._wdToken = nil if type(old._wd) == "thread" then pcall(task.cancel, old._wd) end old._wd = nil end end pcall(function() local oldPerf = _G.BananaCatHub_Perf
if type(oldPerf) == "table" and type(oldPerf.Stop) == "function" then pcall(oldPerf.Stop) end _G.BananaCatHub_Perf = nil
end) if _G.BananaCatHub_Connections then for _, c in ipairs(_G.BananaCatHub_Connections) do
pcall(function() c:Disconnect() end) end end _G.BananaCatHub_Connections = {} pcall(function() local oldUnhook = _G.BananaCatHub_AntiBanUnhook
if type(oldUnhook) == "function" then pcall(oldUnhook) end _G.BananaCatHub_AntiBanUnhook = nil end) pcall(function()
local f = _G.BananaCatHub_Free if type(f) == "table" and f.Stop then pcall(f.Stop) end end) pcall(function() local old = _G.BananaCatHub_SpecCam
if old ~= nil then local cam = workspace.CurrentCamera if cam then if old ~= Enum.CameraType.Scriptable then
pcall(function() cam.CameraType = old end) else pcall(function() cam.CameraType = Enum.CameraType.Custom end) end pcall(function() local char = player and player.Character
local hum = char and char:FindFirstChildOfClass("Humanoid") local root = char and char:FindFirstChild("HumanoidRootPart") if hum then cam.CameraSubject = hum end if root then
cam.CFrame = CFrame.new(root.Position + Vector3.new(0, 3.2, 12), root.Position + Vector3.new(0,1.5,0)) cam.Focus = CFrame.new(root.Position)
end end) end _G.BananaCatHub_SpecCam = nil end pcall(function() RunService:UnbindFromRenderStep("BC_Spec") end) end)
for _, parent in ipairs({targetGui, playerGui, game:GetService("CoreGui")}) do pcall(function() local old = parent:FindFirstChild("BananaCatHub_Crosshair") if old then old:Destroy() end end)
pcall(function() local old = parent:FindFirstChild("BC_FlyHud") if old then old:Destroy() end end)
pcall(function()
local old = parent:FindFirstChild("BC_ObjTrackESP") if old then old:Destroy() end end) pcall(function()
local old = parent:FindFirstChild("BananaCatHub_AnaAimDot") if old then old:Destroy() end end) end
pcall(function() for _, d in ipairs(workspace:GetDescendants()) do local n = d.Name if n == "BC_OT_HL" or n == "BC_OT_BB" or n == "BC_OT_BOX" then
pcall(function() d:Destroy() end) end end end) local function trackConn(conn) local t = _G.BananaCatHub_Connections if #t > 300 then local alive, n = {}, 0
for i = 1, #t do local c = t[i] if c ~= nil and c.Connected ~= false then n = n + 1; alive[n] = c end end for i = 1, #t do t[i] = alive[i] end
end table.insert(t, conn) return conn end pcall(function() RunService:UnbindFromRenderStep("Fly") end) pcall(function() RunService:UnbindFromRenderStep("Carpet") end)
pcall(function() RunService:UnbindFromRenderStep("BC_Speed") end) pcall(function() RunService:UnbindFromRenderStep("BC_FreeCam") end)
pcall(function() RunService:UnbindFromRenderStep("BC_Invis") end) pcall(function() RunService:UnbindFromRenderStep("BC_InvisNet") end)
pcall(function() RunService:UnbindFromRenderStep("BC_SafeInvis") end) pcall(function() RunService:UnbindFromRenderStep("BC_SafeInvisFly") end)
pcall(function() RunService:UnbindFromRenderStep("BC_AutoGlass") end) pcall(function() RunService:UnbindFromRenderStep("BC_GlassFly") end)
pcall(function() RunService:UnbindFromRenderStep("BC_ObjTrack") end)
pcall(function() RunService:UnbindFromRenderStep("BC_ObjFly") end)
pcall(function() RunService:UnbindFromRenderStep("BC_AnaAim") end)
local C = { WHITE  = Color3.fromRGB(255, 255, 255), DARK   = Color3.fromRGB(240, 240, 240),
GRAY   = Color3.fromRGB(150, 150, 150),
GREEN  = Color3.fromRGB(64, 214, 152), BLUE   = Color3.fromRGB(79, 150, 240), RED    = Color3.fromRGB(230, 88, 88), YELLOW = Color3.fromRGB(250, 204, 102),
PURPLE = Color3.fromRGB(155, 128, 245), ORANGE = Color3.fromRGB(251, 146, 60), PINK   = Color3.fromRGB(226, 82, 158), BG     = Color3.fromRGB(0, 0, 0),
INK      = Color3.fromRGB(0, 0, 0),
SURFACE  = Color3.fromRGB(58, 58, 58),
SURFACE2 = Color3.fromRGB(86, 86, 86),
SURFACE3 = Color3.fromRGB(118, 118, 118),
BORDER   = Color3.fromRGB(140, 140, 140),
MUTED    = Color3.fromRGB(172, 172, 172),
ACCENT   = Color3.fromRGB(240, 201, 122),
ACCENT2  = Color3.fromRGB(198, 141, 62),
ACCENT3  = Color3.fromRGB(255, 238, 203),
HAIRLINE = Color3.fromRGB(100, 100, 100),
GLOW     = Color3.fromRGB(255, 214, 140),
DEEP     = Color3.fromRGB(0, 0, 0),
} local function New(cls, props, parent) local obj = Instance.new(cls) pcall(function() if cls == "Frame" or cls == "ScrollingFrame" or cls == "TextButton"
or cls == "TextLabel" or cls == "TextBox" or cls == "ImageButton" then obj.BorderSizePixel = 0
end if cls == "ScrollingFrame" then obj.ScrollBarThickness = 3
obj.ScrollBarImageColor3 = Color3.fromRGB(110, 110, 110)
obj.ScrollBarImageTransparency = 0.45 end end) for k, v in pairs(props or {}) do obj[k] = v end if parent then obj.Parent = parent end pcall(function()
if cls == "TextButton" or cls == "TextLabel" or cls == "TextBox" then local w = Enum.FontWeight.Medium
local f = obj.Font if f == Enum.Font.GothamBold or f == Enum.Font.GothamBlack then w = Enum.FontWeight.Bold elseif f == Enum.Font.GothamSemibold then
w = Enum.FontWeight.SemiBold elseif f == Enum.Font.Gotham or f == Enum.Font.GothamLight or f == Enum.Font.GothamItalic then
w = Enum.FontWeight.Regular end obj.FontFace = Font.new("rbxasset://fonts/families/GothamSSo.json", w) end
end) pcall(function() if cls == "TextBox" then trackConn(obj.Focused:Connect(function() local st = obj:FindFirstChildOfClass("UIStroke")
if not st then
st = New("UIStroke", { Thickness = 1.3, Transparency = 0.05, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, }, obj)
end TweenService:Create(st, TweenInfo.new(0.16, Enum.EasingStyle.Quart, Enum.EasingDirection.Out),
{Color = C.ACCENT, Transparency = 0.02}):Play() end)) trackConn(obj.FocusLost:Connect(function() local st = obj:FindFirstChildOfClass("UIStroke") if st then
TweenService:Create(st, TweenInfo.new(0.28, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), {Color = C.BORDER, Transparency = 0.35}):Play()
end end)) end end) pcall(function() if (cls == "TextButton" or cls == "TextLabel") and props and props.BackgroundColor3 ~= nil and props.TextColor3 ~= nil
and (props.BackgroundTransparency or 0) < 0.5 then local bg = props.BackgroundColor3
if typeof(bg) == "Color3" then local lum = 0.2126 * bg.R + 0.7152 * bg.G + 0.0722 * bg.B if lum > 0.6 and props.TextColor3 == Color3.fromRGB(255, 255, 255) then
obj.TextColor3 = C.INK end end end end) return obj end local function Corner(p, r) return New("UICorner", {CornerRadius = r or UDim.new(0, 10)}, p)
end local function Stroke(p, c, t) return New("UIStroke", { Color = c or C.BORDER,
Thickness = t or 1, Transparency = 0.15,
ApplyStrokeMode = Enum.ApplyStrokeMode.Border, }, p) end local flashBack = setmetatable({}, { __mode = "k" }) local function flash(btn, temp, secs, tempColor, back)
if not btn then return end if flashBack[btn] == nil then flashBack[btn] = { back or btn.Text, btn.TextColor3 } end
pcall(function() btn.Text = tostring(temp) if tempColor then btn.TextColor3 = tempColor end end) task.delay(secs or 1.6, function()
if not (btn and btn.Parent) then return end local old = flashBack[btn] if not old then return end pcall(function() btn.Text = old[1]; btn.TextColor3 = old[2] end) flashBack[btn] = nil end) end
local function Tween(o, p, d, e) TweenService:Create(o, TweenInfo.new(d or 1.5, e or Enum.EasingStyle.Quart, Enum.EasingDirection.Out), p):Play()
end local D = {} local S function D.Say(msg, color) if not D.hubStatus then return end
pcall(function() D.hubStatus.Text = tostring(msg) D.hubStatus.TextColor3 = color or C.RED end) end function D.BestText(bg) if typeof(bg) ~= "Color3" then return C.WHITE end
local lum = 0.2126 * bg.R + 0.7152 * bg.G + 0.0722 * bg.B return (lum > 0.6) and C.INK or C.WHITE end function D.Edge(bg) if typeof(bg) ~= "Color3" then return C.BORDER end
return Color3.new( math.min(1, bg.R + 0.14), math.min(1, bg.G + 0.14), math.min(1, bg.B + 0.14)) end function D.Grad(obj) local g = obj:FindFirstChildOfClass("UIGradient")
if not g then g = New("UIGradient", {Color = ColorSequence.new(Color3.new(1,1,1), Color3.new(1,1,1))}, obj) end return g end function D.Paint(obj, c1, c2, rotation) pcall(function()
obj.BackgroundColor3 = Color3.new(1, 1, 1) local g = D.Grad(obj) g.Color = ColorSequence.new(c1, c2 or c1) g.Rotation = rotation or 90
end) return obj end function D.Unpaint(obj) pcall(function() if not obj then return end local g = obj:FindFirstChildOfClass("UIGradient")
if g then g.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.new(1, 1, 1)) end end) return obj end function D.Paint3(obj, colors, rotation) pcall(function()
if type(colors) ~= "table" or #colors == 0 then return obj end obj.BackgroundColor3 = Color3.new(1, 1, 1) local g = D.Grad(obj) local n = #colors
if n == 1 then g.Color = ColorSequence.new(colors[1], colors[1]) else local kp = {}
for i, col in ipairs(colors) do kp[i] = ColorSequenceKeypoint.new((i - 1) / (n - 1), col) end g.Color = ColorSequence.new(kp)
end g.Rotation = rotation or 90 end) return obj end function D.TopLight(obj, color, thickness, inset) local line = nil pcall(function() inset = inset or 14
line = New("Frame", { Name = "BC_TopLight", Size = UDim2.new(1, -inset * 2, 0, thickness or 1), Position = UDim2.new(0, inset, 0, 0),
BackgroundColor3 = color or C.HAIRLINE, BackgroundTransparency = 0.3, BorderSizePixel = 0, ZIndex = (obj.ZIndex or 1) + 1, }, obj)
local g = New("UIGradient", {Rotation = 0}, line) g.Transparency = NumberSequence.new({
NumberSequenceKeypoint.new(0.00, 1.00), NumberSequenceKeypoint.new(0.50, 0.05), NumberSequenceKeypoint.new(1.00, 1.00), })
end) return line end function D.Shade(obj, k1, k2, rotation) pcall(function()
local g = D.Grad(obj) local a = k1 or Color3.new(1.0, 1.0, 1.0) local b = k2 or Color3.new(0.82, 0.82, 0.82) local function mix(t)
return Color3.new(a.R + (b.R - a.R) * t, a.G + (b.G - a.G) * t, a.B + (b.B - a.B) * t) end g.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0.00, a),
ColorSequenceKeypoint.new(0.10, mix(0.28)), ColorSequenceKeypoint.new(0.58, mix(0.62)), ColorSequenceKeypoint.new(1.00, b),
}) g.Rotation = rotation or 90 end) return obj end function D.PaintText(obj, c1, c2) pcall(function()
obj.TextColor3 = Color3.new(1, 1, 1) local g = D.Grad(obj) g.Color = ColorSequence.new(c1, c2 or c1) g.Rotation = 0
end) return obj end function D.Tactile(btn, baseTrans) baseTrans = baseTrans or 0.08
pcall(function() trackConn(btn.MouseEnter:Connect(function() Tween(btn, {BackgroundTransparency = math.max(0, baseTrans - 0.06)}, 0.16) end))
trackConn(btn.MouseLeave:Connect(function() Tween(btn, {BackgroundTransparency = baseTrans}, 0.2) end))
trackConn(btn.MouseButton1Down:Connect(function() Tween(btn, {BackgroundTransparency = math.min(1, baseTrans + 0.12)}, 0.08)
end)) trackConn(btn.MouseButton1Up:Connect(function() Tween(btn, {BackgroundTransparency = baseTrans}, 0.14) end))
end) return btn end function D.HoverText(btn, overColor, downColor) pcall(function()
local base = btn.TextColor3 trackConn(btn.MouseEnter:Connect(function() Tween(btn, {TextColor3 = overColor or C.WHITE}, 0.15) end))
trackConn(btn.MouseLeave:Connect(function() Tween(btn, {TextColor3 = base}, 0.2) end)) trackConn(btn.MouseButton1Down:Connect(function()
Tween(btn, {TextColor3 = downColor or overColor or C.WHITE}, 0.08) end)) end) return btn end
function D.Glow(obj, color, pad, trans) local glow = nil pcall(function() if not obj or not obj.Parent then return end
pad = pad or 7 local function posOf() local pp = obj.Position return UDim2.new(pp.X.Scale, pp.X.Offset - pad, pp.Y.Scale, pp.Y.Offset - pad)
end glow = New("Frame", { Name = "BC_Glow", Size = UDim2.new(1, pad * 2, 1, pad * 2),
Position = posOf(), BackgroundColor3 = color or C.ACCENT, BackgroundTransparency = trans or 0.86, BorderSizePixel = 0,
ZIndex = (obj.ZIndex or 1) - 1, }, obj.Parent) Corner(glow, UDim.new(1, 0)) trackConn(obj:GetPropertyChangedSignal("Position"):Connect(function()
pcall(function() glow.Position = posOf() end) end)) end) return glow end function D.SetBg(obj, color, trans) pcall(function() if not obj then return end obj.BackgroundColor3 = color
if trans ~= nil then obj.BackgroundTransparency = trans end if obj:IsA("TextButton") or obj:IsA("TextLabel") then
obj.TextColor3 = D.BestText(color) end local st = obj:FindFirstChildOfClass("UIStroke") if st then st.Color = D.Edge(color) end
end) return obj end function D.Breathe(obj, props, dur) pcall(function()
local ti = TweenInfo.new(dur or 1.9, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true) TweenService:Create(obj, ti, props):Play()
end) end local function ReleaseHubFocus() pcall(function() local tb = UserInputService:GetFocusedTextBox() if tb then tb:ReleaseFocus() end end) pcall(function() playerGui:ReleaseFocus() end)
end if targetGui:FindFirstChild("ExMenu") then targetGui.ExMenu:Destroy() end local gui = New("ScreenGui", { Name="ExMenu",
IgnoreGuiInset=true, ResetOnSpawn=false, ZIndexBehavior=Enum.ZIndexBehavior.Sibling, }, targetGui)
local togBtn = New("TextButton", { Size=UDim2.new(0,36,0,36), Position=UDim2.new(1,-48,1,-48), Text="", BackgroundColor3=Color3.fromRGB(0,0,0),
BackgroundTransparency=1,
TextColor3=Color3.fromRGB(255,255,255), Font=Enum.Font.GothamBold, TextSize=22, BorderSizePixel=0,
ZIndex=1000, }, gui) Corner(togBtn, UDim.new(1,0)) local rainbowStroke = Instance.new("UIStroke") rainbowStroke.Thickness = 2
rainbowStroke.Color = Color3.fromRGB(255,255,255) rainbowStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
rainbowStroke.Parent = togBtn pcall(function() local grad = Instance.new("UIGradient") grad.Color = ColorSequence.new{
ColorSequenceKeypoint.new(0.00, Color3.fromRGB(255,0,0)), ColorSequenceKeypoint.new(0.20, Color3.fromRGB(255,255,0)), ColorSequenceKeypoint.new(0.40, Color3.fromRGB(0,255,0)),
ColorSequenceKeypoint.new(0.60, Color3.fromRGB(0,255,255)), ColorSequenceKeypoint.new(0.80, Color3.fromRGB(0,0,255)),
ColorSequenceKeypoint.new(1.00, Color3.fromRGB(255,0,255)), } grad.Rotation = 0 grad.Parent = rainbowStroke
task.spawn(function() while true do if not togBtn.Parent then break end for r=0,360,4 do if not togBtn.Parent then break end
pcall(function() grad.Rotation = r end) task.wait(0.03) end end end) end) D.Tactile(togBtn, 1) local main = New("Frame", { Size=UDim2.new(0,540,0,340),
Position=UDim2.new(0.5,-270,0.5,-170), BackgroundColor3=C.BG, BackgroundTransparency=0.05,
BorderSizePixel=0, Visible=false, ClipsDescendants=false, ZIndex=2, }, gui) Corner(main, UDim.new(0,16)) Stroke(main, C.HAIRLINE, 1.2) D.Paint3(main, {C.SURFACE, C.BG, C.BG, C.DEEP}, 90)
local Hit = {} function Hit.inObject(o, x, y) if not o then return false end local ok, res = pcall(function() if not o.Visible then return false end
local p, s = o.AbsolutePosition, o.AbsoluteSize return x >= p.X and x <= p.X + s.X and y >= p.Y and y <= p.Y + s.Y
end) return ok and res == true end function Hit.onHub(x, y) local ok, objs = pcall(function()
return playerGui:GetGuiObjectsAtPosition(x, y) end) if ok and type(objs) == "table" then for _, o in ipairs(objs) do
if o == gui or o:IsDescendantOf(gui) then return true end end end local aimOverlayHit = false pcall(function() local overlay = S.AnaUi and S.AnaUi.aimGui if not overlay then return end
local containers = {playerGui} if targetGui and targetGui ~= playerGui then containers[#containers + 1] = targetGui end
for _, container in ipairs(containers) do local okAim, aimObjs = pcall(function() return container:GetGuiObjectsAtPosition(x, y) end)
if okAim and type(aimObjs) == "table" then for _, o in ipairs(aimObjs) do if o:IsDescendantOf(overlay) then local dot = S.AnaUi and S.AnaUi.aimDot
if not dot or (o ~= dot and not o:IsDescendantOf(dot)) then aimOverlayHit = true return end end end end end end)
if aimOverlayHit then return true end if Hit.inObject(main, x, y) then return true end
if Hit.inObject(togBtn, x, y) then return true end return false end local bgPattern = New("ImageLabel", { Name = "CheckeredBG",
Size = UDim2.new(1, 0, 1, 0), Position = UDim2.new(0, 0, 0, 0), BackgroundTransparency = 1, Image = "rbxassetid://9822602710", ScaleType = Enum.ScaleType.Tile,
TileSize = UDim2.new(0, 13, 0, 13),
ImageTransparency = 0.955,
ImageColor3 = C.SURFACE3,
ZIndex = 2, }, main) Corner(bgPattern, UDim.new(0, 14)) local titleBar = New("Frame", { Size=UDim2.new(1,0,0,30), BackgroundColor3=C.SURFACE2,
BackgroundTransparency=0.25,
BorderSizePixel=0, ZIndex=3, }, main) Corner(titleBar, UDim.new(0,16)) D.Paint3(titleBar, {C.SURFACE3, C.SURFACE2, C.SURFACE}, 90)
D.TopLight(titleBar, C.ACCENT3, 1, 22)
D.Paint3(New("Frame", { Name="TitleAccent", Size=UDim2.new(1,-2,0,2), Position=UDim2.new(0,1,1,-1),
BackgroundColor3=C.ACCENT, BorderSizePixel=0, ZIndex=5, }, titleBar), {C.ACCENT2, C.ACCENT3, C.ACCENT2}, 0)
D.PaintText(New("TextLabel", { Size=UDim2.new(1,-90,1,0), Position=UDim2.new(0,12,0,0), Text="taodepzai v5.0 NOIR",
BackgroundTransparency=1, TextColor3=C.DARK, Font=Enum.Font.GothamBold, TextSize=13, TextXAlignment=Enum.TextXAlignment.Left, ZIndex=4,
}, titleBar), C.ACCENT, C.ACCENT3)
D.verPill = New("Frame", { Name="VersionPill", Size=UDim2.new(0,62,0,16), Position=UDim2.new(0,158,0,7),
BackgroundColor3=C.DEEP, BackgroundTransparency=0.15, BorderSizePixel=0, ZIndex=5, }, titleBar) Corner(D.verPill, UDim.new(1,0))
Stroke(D.verPill, C.ACCENT2, 1)
New("TextLabel", { Size=UDim2.new(1,0,1,0), Text="v5.0 · NOIR", BackgroundTransparency=1,
TextColor3=C.ACCENT3, Font=Enum.Font.GothamBold, TextSize=8, ZIndex=6, }, D.verPill) local function TitleBtn(txt, xOff) return New("TextButton", {
Size=UDim2.new(0,24,0,24), Position=UDim2.new(1,-xOff,0,3), Text=txt, BackgroundTransparency=1, TextColor3=C.MUTED, Font=Enum.Font.GothamBold,
TextSize=13, BorderSizePixel=0, ZIndex=4, }, titleBar) end local dragLockBtn = TitleBtn("🔒", 54)
local closeBtn    = TitleBtn("✕", 28) D.HoverText(closeBtn, C.RED, C.RED) D.HoverText(dragLockBtn, C.ACCENT, C.ACCENT) local minW, minH = 440, 260
local function BcFit() local fn = _G.BananaCatHub_SyncEmbeds if type(fn) ~= "function" then return end local ok, now = pcall(os.clock)
if ok and _G.BcFitLast and now - _G.BcFitLast < 0.05 then return end _G.BcFitLast = ok and now or 0 task.defer(fn) end
local function SetupResizeHandle(btn, cornerType) local resizing, sizeStart, posStart, inputStart
trackConn(btn.InputBegan:Connect(function(i) if i.UserInputType==Enum.UserInputType.MouseButton1 or i.UserInputType==Enum.UserInputType.Touch then
pcall(function() if D.openTween then D.openTween:Cancel() D.openTween = nil end end)
resizing=true sizeStart=main.Size posStart=main.Position inputStart=i.Position end end))
trackConn(UserInputService.InputChanged:Connect(function(i) if resizing and sizeStart and posStart and inputStart and (i.UserInputType==Enum.UserInputType.MouseMovement or i.UserInputType==Enum.UserInputType.Touch) then
local d = i.Position - inputStart local w, h = sizeStart.X.Offset, sizeStart.Y.Offset local posX, posY = posStart.X.Offset, posStart.Y.Offset
local newW, newH = w, h local newX, newY = posX, posY if cornerType == "BR" then newW = math.max(minW, w + d.X) newH = math.max(minH, h + d.Y) elseif cornerType == "BL" then
newW = math.max(minW, w - d.X) newH = math.max(minH, h + d.Y) newX = posX + (w - newW)
elseif cornerType == "TR" then newW = math.max(minW, w + d.X) newH = math.max(minH, h - d.Y) newY = posY + (h - newH)
elseif cornerType == "TL" then newW = math.max(minW, w - d.X) newH = math.max(minH, h - d.Y) newX = posX + (w - newW)
newY = posY + (h - newH) end main.Size = UDim2.new(sizeStart.X.Scale, newW, sizeStart.Y.Scale, newH)
main.Position = UDim2.new(posStart.X.Scale, newX, posStart.Y.Scale, newY) end end)) trackConn(UserInputService.InputEnded:Connect(function(i)
if i.UserInputType==Enum.UserInputType.MouseButton1 or i.UserInputType==Enum.UserInputType.Touch then resizing=false end end)) end
local function CreateHandle(icon, pos) local btn = New("TextButton", { Size=UDim2.new(0,16,0,16), Position=pos,
Text=icon, BackgroundColor3=C.SURFACE3, BackgroundTransparency=0.35, TextColor3=C.MUTED, Font=Enum.Font.GothamBold, TextSize=9, BorderSizePixel=0, ZIndex=100,
}, main) Corner(btn, UDim.new(0,4)) Stroke(btn, C.HAIRLINE, 1) D.Shade(btn, Color3.fromRGB(255,255,255), Color3.fromRGB(190, 190, 190), 90) D.Tactile(btn, 0.35) return btn end
SetupResizeHandle(CreateHandle("↖", UDim2.new(0, 2, 0, 2)), "TL") SetupResizeHandle(CreateHandle("↗", UDim2.new(1, -18, 0, 2)), "TR")
SetupResizeHandle(CreateHandle("↙", UDim2.new(0, 2, 1, -18)), "BL") SetupResizeHandle(CreateHandle("↘", UDim2.new(1, -18, 1, -18)), "BR")
local tabs = {} local tabContent = {} local tabBar = New("ScrollingFrame", { Size=UDim2.new(0,56,1,-30),
Position=UDim2.new(0,0,0,30), BackgroundColor3=C.SURFACE, BackgroundTransparency=0.30, BorderSizePixel=0,
ZIndex=3, ScrollBarThickness=3, CanvasSize=UDim2.new(0,0,0,0), }, main) D.Paint3(tabBar, {C.SURFACE, C.BG, C.DEEP}, 90)
New("Frame", { Name="TabRailDivider", Size=UDim2.new(0,1,1,-30), Position=UDim2.new(0,56,0,30), BackgroundColor3=C.HAIRLINE, BackgroundTransparency=0.45, BorderSizePixel=0, ZIndex=4, }, main)
New("UIListLayout", { FillDirection=Enum.FillDirection.Vertical, SortOrder=Enum.SortOrder.LayoutOrder, Padding=UDim.new(0,4),
}, tabBar) New("UIPadding", {PaddingTop=UDim.new(0,6), PaddingLeft=UDim.new(0,4)}, tabBar) local contentArea = New("Frame", {
Size=UDim2.new(1,-56,1,-54),
Position=UDim2.new(0,56,0,54), BackgroundTransparency=1, BorderSizePixel=0, ZIndex=3,
ClipsDescendants=true, }, main) D.pageHeader = New("Frame", { Name="PageHeader", Size=UDim2.new(1,-56,0,24), Position=UDim2.new(0,56,0,30),
BackgroundColor3=C.SURFACE, BackgroundTransparency=0.2, BorderSizePixel=0, ZIndex=3, }, main) D.Paint3(D.pageHeader, {C.SURFACE2, C.SURFACE}, 90)
D.pageTitle = New("TextLabel", { Name="PageTitle", Size=UDim2.new(1,-196,1,0), Position=UDim2.new(0,10,0,0),
Text="💾 Code Đã Lưu", BackgroundTransparency=1, TextColor3=C.ACCENT,
Font=Enum.Font.GothamBold, TextSize=11, TextXAlignment=Enum.TextXAlignment.Left, ZIndex=5, }, D.pageHeader) D.pageChips = New("Frame", {
Name="PageChips", Size=UDim2.new(0,150,1,-6), Position=UDim2.new(1,-156,0,3), BackgroundTransparency=1, BorderSizePixel=0, ZIndex=5, }, D.pageHeader) New("UIListLayout", {
FillDirection=Enum.FillDirection.Horizontal, Padding=UDim.new(0,8), SortOrder=Enum.SortOrder.LayoutOrder, VerticalAlignment=Enum.VerticalAlignment.Center, }, D.pageChips)
D.hdrSwitches = {} New("Frame", {
Name="PageHeaderRule", Size=UDim2.new(1,-56,0,1), Position=UDim2.new(0,56,0,53), BackgroundColor3=C.HAIRLINE, BackgroundTransparency=0.5, BorderSizePixel=0, ZIndex=4,
}, main) local activeTab = nil local function SwitchTab(index) ReleaseHubFocus()
for _, t in ipairs(tabContent) do t.Visible = false end for _, b in ipairs(tabs) do b.BackgroundColor3 = C.SURFACE2 b.BackgroundTransparency = 1 b.TextColor3 = C.MUTED
D.Unpaint(b)
local bar = b:FindFirstChild("BC_Bar") if bar then bar.Visible = false end end if tabContent[index] and tabs[index] then
tabContent[index].Visible = true local b = tabs[index] b.BackgroundColor3 = C.SURFACE2 b.BackgroundTransparency = 0.1
b.TextColor3 = C.ACCENT D.Paint3(b, {C.SURFACE3, C.SURFACE2, C.SURFACE}, 90) local bar = b:FindFirstChild("BC_Bar") if not bar then
bar = New("Frame", { Name = "BC_Bar", Size = UDim2.new(0, 3, 1, -12), Position = UDim2.new(0, 2, 0, 6),
BackgroundColor3 = C.ACCENT, BorderSizePixel = 0, ZIndex = 6, }, b) Corner(bar, UDim.new(1, 0)) D.Paint3(bar, {C.ACCENT3, C.ACCENT, C.ACCENT2}, 90)
end bar.Visible = true activeTab = tabContent[index] pcall(function() if D.pageTitle then local ic = b:GetAttribute("BCTabIcon")
local nm = b:GetAttribute("BCTabName") D.activeName = (ic and (ic .. "  ") or "") .. tostring(nm or ("Trang " .. index))
if not D.hoverName then D.pageTitle.Text = D.activeName D.pageTitle.TextTransparency = 0 end end end) end BcFit()
pcall(function() if S.PagePerf and S.PagePerf.OnTabChanged then S.PagePerf.OnTabChanged() end end) end
local function OpenFirstPage() local idx, best = 1, nil for i, b in ipairs(tabs) do local o = b and b.LayoutOrder
if type(o) == "number" and (best == nil or o < best) then best = o; idx = i end end SwitchTab(idx) end
local function MakeTabFrame() return New("ScrollingFrame", { Size=UDim2.new(1,0,1,0), BackgroundTransparency=1, BorderSizePixel=0,
ScrollBarThickness=4,
ScrollBarImageColor3=Color3.fromRGB(110, 110, 110),
ClipsDescendants=true, CanvasSize=UDim2.new(0,0,0,0), Visible=false, Active=true, Selectable=false, ScrollingDirection=Enum.ScrollingDirection.Y, ZIndex=4, }, contentArea) end
local function MakeTabButton(name, icon, order, onClick) local btn = New("TextButton", { Size=UDim2.new(1,-10,0,24),
Text=icon,
BackgroundColor3=C.SURFACE2,
BackgroundTransparency=1, TextColor3=C.MUTED, Font=Enum.Font.GothamBold, TextSize=12,
BorderSizePixel=0, LayoutOrder=order, TextXAlignment=Enum.TextXAlignment.Center, ZIndex=4, }, tabBar) Corner(btn, UDim.new(0,6))
pcall(function() btn:SetAttribute("BCTabName", name)
btn:SetAttribute("BCTabIcon", icon) end) pcall(function() trackConn(btn.MouseEnter:Connect(function() if btn.BackgroundTransparency > 0.5 then Tween(btn, {BackgroundTransparency = 0.62}, 0.16) end
pcall(function()
if D.pageTitle then D.hoverName = btn:GetAttribute("BCTabName")
local ic = btn:GetAttribute("BCTabIcon") D.pageTitle.Text = (ic and (ic .. "  ") or "") .. tostring(D.hoverName or "") D.pageTitle.TextTransparency = 0.4 end end) end))
trackConn(btn.MouseLeave:Connect(function() if btn.TextColor3 ~= C.ACCENT then Tween(btn, {BackgroundTransparency = 1}, 0.2) end pcall(function()
D.hoverName = nil if D.pageTitle and D.activeName then D.pageTitle.Text = D.activeName D.pageTitle.TextTransparency = 0 end end) end)) end)
btn.Activated:Connect(function() for i, b in ipairs(tabs) do if b == btn then SwitchTab(i) if onClick then pcall(onClick) end break end end
end) return btn end local function AddTab(name, icon, order, customContent) local sf if customContent then sf = customContent sf.Parent = contentArea sf.Visible = false
else sf = MakeTabFrame() end local btn = MakeTabButton(name, icon, order)
table.insert(tabs, btn) table.insert(tabContent, sf) tabBar.CanvasSize = UDim2.new(0, 0, 0, #tabs * 30 + 10) return sf, btn
end local codeTab      = AddTab("Code", "💻", 1) local savedCodeTab = AddTab("Code Đã Lưu", "💾", 2) OpenFirstPage()
S = { dragMenu     = false, dragging     = false, dragStart    = nil, startPos     = nil, togDragging  = false, togDragStart = nil, togStartPos  = nil, togMoved     = false,
embedEnabled = true,
embedGuessNew = false,
parkCodeGuis = true, embeds       = {}, hubFavs = {},
} S.PagePerf = S.PagePerf or { currentTab = nil, mainVisible = true, _paused = {}, _lastMainVisible = true, } function S.PagePerf.IsMainVisible()
local ok, vis = pcall(function() return main and main.Visible == true end) return ok and vis == true end function S.PagePerf.GetActiveTabName()
local ok, name = pcall(function() if D and D.activeName then return tostring(D.activeName) end
if activeTab and activeTab.Name then return tostring(activeTab.Name) end return nil end) if ok then return name end
return nil end function S.PagePerf.IsTabVisible(tab) if not tab then return false end
local ok, vis = pcall(function() return tab.Visible == true end) return ok and vis == true end function S.PagePerf.OnTabChanged() pcall(function()
S.PagePerf.currentTab = S.PagePerf.GetActiveTabName() S.PagePerf.mainVisible = S.PagePerf.IsMainVisible() if S.Coord and S.Coord.RefreshBind then pcall(S.Coord.RefreshBind) end
if S.SpeedMeter and S.SpeedMeter.OnTabChanged then pcall(S.SpeedMeter.OnTabChanged) end
if S.ObjTrack and S.ObjTrack.OnPerfTick then pcall(S.ObjTrack.OnPerfTick) end if S.Loc and S.Loc.OnPerfTick then pcall(S.Loc.OnPerfTick) end
end) end function S.PagePerf.OnMainVisibilityChanged() pcall(function() S.PagePerf.mainVisible = S.PagePerf.IsMainVisible() if S.Coord and S.Coord.RefreshBind then pcall(S.Coord.RefreshBind) end
if S.SpeedMeter and S.SpeedMeter.OnTabChanged then pcall(S.SpeedMeter.OnTabChanged) end
if S.ObjTrack and S.ObjTrack.OnPerfTick then pcall(S.ObjTrack.OnPerfTick) end if S.Loc and S.Loc.OnPerfTick then pcall(S.Loc.OnPerfTick) end end) end
S.WRAP_MARK_OLD = "-- ===== AUTO-GENERATED SIZE WRAPPER" S.WRAP_MARK_NEW = "-- ===== AUTO-GENERATED FIT WRAPPER"
function S.SanitizeCode(c) if type(c) ~= "string" then return c end if not c:find(S.WRAP_MARK_OLD, 1, true) then return c end local out = (c:gsub(
"pcall%s*%(%s*function%s*%(%)%s*_ForceStretch%s*%(%s*g%s*%)%s*end%s*%)", "")) return out end
function S.Shimmed(n) local v = S.shimmedFns and S.shimmedFns[n] if v == nil then return false end return rawget(_G, n) == v end function D.SyncPageChips() pcall(function()
if not D.hdrSwitches then return end local state = { embed = (S.embedEnabled == true), guess = (S.embedGuessNew == true),
park  = (S.parkCodeGuis ~= false), } for k, s in pairs(D.hdrSwitches) do local on = (state[k] == true)
s.track.BackgroundColor3 = on and (s.onColor or C.GREEN) or C.SURFACE3 s.knob.BackgroundColor3  = on and C.WHITE or C.GRAY
s.knob.Position = on and UDim2.new(1,-10,0,2) or UDim2.new(0,2,0,2) s.icon.TextColor3 = on and C.DARK or C.GRAY
if s.stroke then s.stroke.Color = on and D.Edge(s.onColor or C.GREEN) or C.HAIRLINE end end end) end local scripts = {}
local waypoints = {}
local featureTabs = {}
local featureTabIndex = 7
local totalRuns, cancelled = 0, false local curThread, curIndicator = nil, nil local runActive = false
local Store = {} Store.SAVE_FILE      = "banana_cat_saved.json" Store.SAVE_VERSION   = 3 Store.mode           = "none"
Store.lastError      = nil Store.lastSavedAt    = nil Store.saveCount      = 0 Store.loadedScripts  = 0 Store.loadedWp       = 0
Store.loadedFeatures = {}
Store.savedSkins     = {}
Store.autoUseSkin    = nil
Store.savedObjTracks = {}
Store.restoreFeatures = nil
Store.restoreWaypoints = nil
Store.restoreSkins   = nil
Store.restoreObjTracks = nil
Store.statusLbl      = nil
Store.reloadBtn      = nil Store._scheduled     = false Store.refreshStatus  = nil
function Store.canWrite() if type(writefile) ~= "function" or type(readfile) ~= "function" then return false end
if S.Shimmed("writefile") or S.Shimmed("readfile") then return false end return true end function Store.isFinite(n) return type(n) == "number" and n == n and n ~= math.huge and n ~= -math.huge end
function Store.write(data) local okEnc, json = pcall(function() return HttpService:JSONEncode(data) end) if not okEnc then Store.mode = "memory"
Store.lastError = "Không mã hoá được JSON: " .. tostring(json) _G.BananaCatHub_SavedData = data return false end if not Store.canWrite() then Store.mode = "memory"
Store.lastError = "Executor không có writefile — chỉ giữ được trong phiên chơi này" _G.BananaCatHub_SavedData = data return false end
local okW, errW = pcall(writefile, Store.SAVE_FILE, json) if not okW then
Store.mode = "memory" Store.lastError = "Ghi file thất bại: " .. tostring(errW) _G.BananaCatHub_SavedData = data return false end Store.mode = "file" Store.lastError = nil
Store.saveCount = Store.saveCount + 1 pcall(function() Store.lastSavedAt = os.date("%H:%M:%S") end) _G.BananaCatHub_SavedData = data return true end function Store.read() if Store.canWrite() then
local hasFile = true if type(isfile) == "function" then local okI, r = pcall(isfile, Store.SAVE_FILE) hasFile = (okI and r == true) end if hasFile then
local okR, txt = pcall(readfile, Store.SAVE_FILE) if okR and type(txt) == "string" and #txt > 0 then local okD, data = pcall(function() return HttpService:JSONDecode(txt) end)
if okD and type(data) == "table" then Store.mode = "file" Store.lastError = nil return data end Store.lastError = "File lưu bị hỏng (JSON không đọc được) — đã bỏ qua" end end
end if Store.lastError and Store.lastError:find("bị hỏng", 1, true) then Store.mode = "none" return nil end
if type(_G.BananaCatHub_SavedData) == "table" then Store.mode = "memory" return _G.BananaCatHub_SavedData end Store.mode = "none" return nil end function Store.serialize() local sOut = {}
for _, s in ipairs(scripts) do table.insert(sOut, { name     = tostring(s.name or ""), code     = tostring(s.code or ""),
expanded = (s.expanded == true), }) end local wOut = {} for _, w in ipairs(waypoints) do
local pos = w and w.pos if pos and Store.isFinite(pos.X) and Store.isFinite(pos.Y) and Store.isFinite(pos.Z) then
table.insert(wOut, {name = tostring(w.name or ""), x = pos.X, y = pos.Y, z = pos.Z}) end end local fOut = {} for _, f in ipairs(featureTabs) do
table.insert(fOut, { name = tostring(f.name or ""), icon = tostring(f.icon or "⚙️"), code = tostring(f.code or ""),
}) end return { version   = Store.SAVE_VERSION, scripts   = sOut, waypoints = wOut, features  = fOut, savedSkins = type(Store.savedSkins) == "table" and Store.savedSkins or {},
autoUseSkin = type(Store.autoUseSkin) == "table" and Store.autoUseSkin or nil, savedObjTracks = type(Store.savedObjTracks) == "table" and Store.savedObjTracks or {},
settings  = { embedEnabled  = (S.embedEnabled == true), embedGuessNew = (S.embedGuessNew == true), parkCodeGuis  = (S.parkCodeGuis ~= false),
hubFavs = (function() local out = {} if type(S.hubFavs) == "table" then for nm, v in pairs(S.hubFavs) do if v then out[#out + 1] = tostring(nm) end end end return out end)(), }, } end
function Store.save() local ok = Store.write(Store.serialize()) if Store.refreshStatus then pcall(Store.refreshStatus) end return ok
end function Store.saveSoon() if Store._scheduled then return end
Store._scheduled = true task.delay(0.3, function() Store._scheduled = false Store.save() end) end function Store.load() local data = Store.read()
if type(data) ~= "table" then Store.mode = Store.canWrite() and "empty" or "none"
Store.loadedScripts, Store.loadedWp = 0, 0 Store.loadedFeatures = {} Store.savedSkins = {} Store.autoUseSkin = nil Store.savedObjTracks = {}
return end local fileVer = tonumber(data.version) or 1 if fileVer > Store.SAVE_VERSION then
Store.lastError = string.format( "File lưu là version %d, script này chỉ hiểu tới v%d — một số mục có thể không nạp",
fileVer, Store.SAVE_VERSION) end if type(data.settings) == "table" then S.embedEnabled  = (data.settings.embedEnabled ~= false)
S.embedGuessNew = (data.settings.embedGuessNew == true) S.parkCodeGuis  = (data.settings.parkCodeGuis ~= false) if type(data.settings.hubFavs) == "table" then S.hubFavs = {}
for _, nm in ipairs(data.settings.hubFavs) do S.hubFavs[tostring(nm)] = true end end end local sOut = {} if type(data.scripts) == "table" then
for _, s in ipairs(data.scripts) do if type(s) == "table" and type(s.code) == "string" and #s.code > 0 then
table.insert(sOut, { name     = (type(s.name) == "string" and #s.name > 0) and s.name or ("Script " .. (#sOut + 1)), code     = S.SanitizeCode(s.code),
expanded = (s.expanded == true), }) end end end local wOut = {} if type(data.waypoints) == "table" then
for _, w in ipairs(data.waypoints) do if type(w) == "table" and Store.isFinite(w.x) and Store.isFinite(w.y) and Store.isFinite(w.z) then
table.insert(wOut, { name = (type(w.name) == "string" and #w.name > 0) and w.name or ("WP " .. (#wOut + 1)), pos  = Vector3.new(w.x, w.y, w.z), })
end end end local fOut = {} if type(data.features) == "table" then for _, f in ipairs(data.features) do if type(f) == "table" and type(f.code) == "string" and #f.code > 0 then
table.insert(fOut, { name = (type(f.name) == "string" and #f.name > 0) and f.name or ("Tính Năng " .. (#fOut + 1)), icon = (type(f.icon) == "string" and #f.icon > 0) and f.icon or "⚙️",
code = S.SanitizeCode(f.code), }) end end end local skOut = {} if type(data.savedSkins) == "table" then for _, sk in ipairs(data.savedSkins) do
if type(sk) == "table" and (tonumber(sk.id) or (type(sk.name) == "string" and #sk.name > 0)) then table.insert(skOut, sk) end end end Store.savedSkins = skOut
if type(data.autoUseSkin) == "table" and (tonumber(data.autoUseSkin.id) or (type(data.autoUseSkin.name) == "string" and #data.autoUseSkin.name > 0)) then
Store.autoUseSkin = data.autoUseSkin else Store.autoUseSkin = nil end local otOut = {} if type(data.savedObjTracks) == "table" then for _, ot in ipairs(data.savedObjTracks) do
if type(ot) == "table" and ((type(ot.query) == "string" and #ot.query > 0) or (type(ot.entries) == "table" and #ot.entries > 0) or (type(ot.title) == "string" and #ot.title > 0)) then
table.insert(otOut, ot) end end end Store.savedObjTracks = otOut scripts   = sOut waypoints = wOut Store.loadedFeatures = fOut Store.loadedScripts, Store.loadedWp = #sOut, #wOut end Store.load()
S.compatAdded  = S.compatAdded or {}
S.compatTried  = false S.vfs          = S.vfs or {}
S.clipboardTxt = S.clipboardTxt or "" S.queued       = S.queued or {}
S.lastRunReport = nil
S.lastRunError  = nil S.lastNormalizeNote = nil S.lastParkedCount = 0 S.lastParkedNames = {}
_G.__BC_SHIMMED_MAP = type(rawget(_G, "__BC_SHIMMED_MAP")) == "table" and rawget(_G, "__BC_SHIMMED_MAP") or {} pcall(function()
local idFn = rawget(_G, "identifyexecutor") local isOldShim = false if type(idFn) == "function" then local okI, rI = pcall(idFn)
if okI and tostring(rI or ""):find("NOIR%-Compat") then isOldShim = true end end local shimMap = rawget(_G, "__BC_SHIMMED_MAP")
for _, k in ipairs({ "getgenv", "getrenv", "request", "http_request", "http", "HttpRequest", "identifyexecutor", "getexecutorname", "setclipboard", "toclipboard", "set_clipboard" }) do
local cur = rawget(_G, k) if cur ~= nil then local isLuaShim = isOldShim or (type(shimMap) == "table" and shimMap[cur] == true)
if not isLuaShim and type(cur) == "function" and type(debug) == "table" and type(debug.info) == "function" then
local okD, src = pcall(debug.info, cur, "s") if okD and type(src) == "string" and src ~= "[C]" and src ~= "=[C]" then isLuaShim = true end
end if isLuaShim then rawset(_G, k, nil) end end end end) function S.IsRealExecutorFn(fn) if type(fn) ~= "function" then return false end if fn == S.CompatRequest then return false end
local shimMap = rawget(_G, "__BC_SHIMMED_MAP") if type(shimMap) == "table" and shimMap[fn] then return false end
if type(S.shimmedFns) == "table" then for _, sf in pairs(S.shimmedFns) do if sf == fn then return false end end end return true end function S.HasGlobal(n)
local ok, v = pcall(function() return rawget(_G, n) end) if ok and v ~= nil then
local shimMap = rawget(_G, "__BC_SHIMMED_MAP") if not (type(shimMap) == "table" and shimMap[v]) then return true end end if type(getgenv) == "function" and S.IsRealExecutorFn(getgenv) then
local okG, g = pcall(getgenv) if okG and type(g) == "table" and g ~= _G and g[n] ~= nil then return true end end if type(getfenv) == "function" then
local okE, env = pcall(getfenv, 0) if okE and type(env) == "table" and env ~= _G and env[n] ~= nil then return true end end return false
end function S.SetGlobal(n, v) if S.HasGlobal(n) then return false end
local ok = pcall(function() rawset(_G, n, v) end) if ok then S.compatAdded[#S.compatAdded + 1] = n S.shimmedFns = S.shimmedFns or {}
S.shimmedFns[n] = rawget(_G, n) if v ~= nil then _G.__BC_SHIMMED_MAP[v] = true end
end return ok end function S.VRead(p) local f = S.vfs[tostring(p)] if f == nil then error("File not found: " .. tostring(p)) end return f
end function S.VWrite(p, c)  S.vfs[tostring(p)] = tostring(c); return true end
function S.VAppend(p, c) S.vfs[tostring(p)] = (S.vfs[tostring(p)] or "") .. tostring(c); return true end function S.VExists(p)    return S.vfs[tostring(p)] ~= nil end
function S.VDel(p)       S.vfs[tostring(p)] = nil; return true end function S.VList(dir) dir = tostring(dir or ""):gsub("[/\\]+$", "") local out = {}
for k in pairs(S.vfs) do if dir == "" or k:sub(1, #dir) == dir then out[#out + 1] = k end end return out end
function S.CompatRequest(opts) if type(opts) ~= "table" then opts = {Url = tostring(opts)} end
local url = tostring(opts.Url or opts.url or "") local method = tostring(opts.Method or opts.method or "GET"):upper()
local reqBody = opts.Body or opts.body local body, status, good = "", 0, false pcall(function() local r = game:GetService("HttpService"):RequestAsync({
Url = url, Method = method, Headers = opts.Headers or opts.headers, Body = reqBody,
}) body, status, good = tostring(r.Body or ""), tonumber(r.StatusCode) or 200, (r.Success == true) end) if body == "" and method == "POST" then
local okPost, posted = pcall(function() return game:HttpPost(url, tostring(reqBody or ""), "application/json") end)
if okPost and type(posted) == "string" and posted ~= "" then body, status, good = posted, 200, true end end if body == "" and method == "GET" then
local okHttp, fetched = pcall(function() return game:HttpGet(url) end) if okHttp then body, status, good = tostring(fetched or ""), 200, true end
end return {StatusCode = status, StatusMessage = "", Body = body, Success = good, Headers = {}} end function S.CompatDrawing() local D = {}
D.Fonts = {UI = 0, System = 0, Plex = 1, Monospace = 2} D.new = function(cls) local o = {__class = tostring(cls or ""), Visible = false, ZIndex = 1, Transparency = 1} return setmetatable(o, {
__index = function(t, k) if k == "Remove" or k == "Destroy" then return function(self) rawset(self, "Visible", false) end end
return rawget(t, k) end, __newindex = function(t, k, v) rawset(t, k, v) end, })
end return D end function S.EnsureCompat() if S.compatTried then return S.compatAdded end S.compatTried = true pcall(function()
S.SetGlobal("loadstring", function(src, nm) return load(tostring(src), nm or "compat") end) S.SetGlobal("getgenv", function() return _G end)
S.SetGlobal("getrenv", function() return _G end) S.SetGlobal("identifyexecutor", function() return "taodepzai v5.0 NOIR-Compat", "4.7" end)
S.SetGlobal("getexecutorname", function() return "taodepzai v5.0 NOIR-Compat" end) S.SetGlobal("getscript", function() return nil end) S.SetGlobal("getcallingscript", function() return nil end)
S.SetGlobal("checkcaller", function() return false end) S.SetGlobal("isourclosure", function() return false end)
S.SetGlobal("is_synapse_function", function() return false end) S.SetGlobal("setclipboard",  function(t) S.clipboardTxt = tostring(t); return true end)
S.SetGlobal("toclipboard",   function(t) S.clipboardTxt = tostring(t); return true end) S.SetGlobal("set_clipboard", function(t) S.clipboardTxt = tostring(t); return true end)
S.SetGlobal("readfile",   function(p) return S.VRead(p) end) S.SetGlobal("writefile",  function(p, c) return S.VWrite(p, c) end) S.SetGlobal("appendfile", function(p, c) return S.VAppend(p, c) end)
S.SetGlobal("isfile",     function(p) return S.VExists(p) end) S.SetGlobal("delfile",    function(p) return S.VDel(p) end)
S.SetGlobal("listfiles",  function(d) return S.VList(d) end) S.SetGlobal("makefolder", function() return true end)
S.SetGlobal("isfolder",   function() return true end) S.SetGlobal("delfolder",  function() return true end)
S.SetGlobal("getcustomasset", function(_, p) return tostring(p) end) S.SetGlobal("getsynasset",    function(_, p) return tostring(p) end) S.SetGlobal("request",      S.CompatRequest)
S.SetGlobal("http_request", S.CompatRequest) S.SetGlobal("http", {request = S.CompatRequest})
S.SetGlobal("HttpRequest",  S.CompatRequest) S.SetGlobal("hookfunction",      function(_, nw) return nw end)
S.SetGlobal("hookmetamethod",    function() return function() end end) S.SetGlobal("getrawmetatable",   function(o) return getmetatable(o) or {} end)
S.SetGlobal("setrawmetatable",   function(o, m) pcall(setmetatable, o, m); return o end) S.SetGlobal("setreadonly",       function() return true end)
S.SetGlobal("isreadonly",        function() return false end) S.SetGlobal("newcclosure",       function(f) return f end) S.SetGlobal("getnamecallmethod", function() return "" end)
S.SetGlobal("setnamecallmethod", function() return true end) S.SetGlobal("getconnections",    function() return {} end)
S.SetGlobal("fireclickdetector",   function() return true end) S.SetGlobal("firetouchinterest",   function() return true end)
S.SetGlobal("fireproximityprompt", function() return true end) S.SetGlobal("gethui", function() return targetGui end)
S.SetGlobal("Drawing", S.CompatDrawing()) S.SetGlobal("setfpscap", function() return true end) S.SetGlobal("getfpscap", function() return 60 end)
S.SetGlobal("iswindowactive", function() return true end) S.SetGlobal("queue_on_teleport", function(_, src) S.queued[#S.queued + 1] = tostring(src); return true end) end)
if #S.compatAdded > 0 then pcall(function() print("[taodepzai v5.0 NOIR] " .. S.CompatNote()) end) end return S.compatAdded end
function S.CompatNote() local n = #S.compatAdded if n == 0 then return "" end local sample = {}
for i = 1, math.min(4, n) do sample[#sample + 1] = S.compatAdded[i] end return "🩹 đã bù " .. n .. " hàm executor còn thiếu (" .. table.concat(sample, ", ")
.. (n > 4 and "…" or "") .. ")" end function S.NormalizeRunnable(c) S.lastNormalizeNote = nil if type(c) ~= "string" then return "" end c = c:gsub("\239\187\191", ""):gsub("\226\128\139", "")
c = c:gsub("\226\128\142", ""):gsub("\226\128\143", "") local t = c:match("^%s*(.-)%s*$") or "" local q = t:match('^["\'](.-)["\']$')
if q and q ~= "" then t = q end if t:match("^https?://") then if t:find('[%c"\\]') then S.lastNormalizeNote = "⚠️ link có ký tự lạ -> chạy nguyên văn" return c end
S.lastNormalizeNote = "🔗 link trần -> tự bọc loadstring(game:HttpGet(...))()" return 'loadstring(game:HttpGet("' .. t .. '"))()'
end local u = t:match('^game:HttpGet%s*%(%s*"(https?://.-)"%s*%)$') or t:match('^HttpGet%s*%(%s*"(https?://.-)"%s*%)$') if u then
S.lastNormalizeNote = "🔗 HttpGet trần -> tự bọc loadstring(...)()" return 'loadstring(game:HttpGet("' .. u .. '"))()'
end if t:match("^loadstring%s*%(") and t:sub(-2) ~= "()" then S.lastNormalizeNote = "➕ loadstring thiếu dấu () -> đã thêm để chạy được" return t .. "()" end return c end
function S.RunReportText() local r = S.lastRunReport if not r then return "" end if r.fail > 0 and r.ok == 0 then
local e = tostring(r.err or "không rõ"):gsub("%s+", " ") if #e > 160 then e = e:sub(1, 160) .. "…" end return "❌ Không chạy được: " .. e .. " · mở F9 xem đầy đủ" end
local t = "✅ Đã chạy xong (" .. r.ok .. " lần)" if r.fail > 0 then t = t .. " · ⚠️ " .. r.fail .. " lần lỗi" end if r.note then t = t .. " · " .. r.note end if r.compat and r.compat ~= "" then t = t .. " · " .. r.compat end return t end
local function ExecOnce(code, name) if #name>0 then print("👤 Chạy bởi:", name) end code = S.SanitizeCode(code)
code = S.NormalizeRunnable(code)
S.EnsureCompat()
local ok, err = pcall(function() local fn, lerr = loadstring(code) if not fn then error(lerr) end fn() end) if ok then S.lastRunError = nil else
S.lastRunError = tostring(err) pcall(function() warn("[taodepzai v5.0 NOIR] ❌ '" .. tostring(name) .. "' lỗi: " .. tostring(err)) end)
end return ok, err end local function Cancel() pcall(function() if S.AbortRunCapture then S.AbortRunCapture() end end) cancelled=true runActive=false
if curThread then pcall(task.cancel, curThread); curThread=nil end if curIndicator then curIndicator.BackgroundColor3=C.BLUE; curIndicator=nil end
end function S.CopyToClipboard(text) local did = false pcall(function() if setclipboard then setclipboard(text) did = true
elseif toclipboard then toclipboard(text) did = true elseif set_clipboard then set_clipboard(text) did = true end end) return did end local function RunCode(code, name, ind, times, delay, noPark) Cancel() ReleaseHubFocus()
if #code==0 then return false, "⚠️ Vui lòng nhập code!" end cancelled=false
if ind then curIndicator=ind; ind.BackgroundColor3=C.RED end local okC, failC = 0, 0 curThread=task.spawn(function() runActive=true
S.lastParkedCount, S.lastParkedNames = 0, {}
S.lastParkNote = nil
S.lastRunError = nil for i=1,times do if cancelled then break end if i>1 and delay>0 then local e=0 while e<delay do
if cancelled then break end task.wait(0.1); e = e + (0.1) end if cancelled then break end end local ok, err = ExecOnce(code, name)
if ok then okC = okC + (1)  else failC = failC + (1) ; warn("❌ Lần",i,err) end end S.lastRunReport = { name   = name, ok     = okC,
fail   = failC, err    = S.lastRunError, parked = nil, guis   = 0,
names  = {}, note   = S.lastNormalizeNote, compat = S.CompatNote(), }
totalRuns = totalRuns + (okC+failC)  if ind then ind.BackgroundColor3=C.GREEN; if curIndicator==ind then curIndicator=nil end end
runActive=false curThread=nil end) return true, nil end local function Label(parent, text, y) local isRule = (tostring(text):find("━") ~= nil)
return New("TextLabel", { Size=UDim2.new(1,-16,0,14), Position=UDim2.new(0,8,0,y or 0), Text=text, BackgroundTransparency=1,
TextColor3=(isRule and C.BORDER or C.MUTED),
Font=Enum.Font.GothamMedium, TextSize=10, TextXAlignment=Enum.TextXAlignment.Left, ZIndex=6, }, parent) end
local function Button(parent, text, x, y, w, h, color) local base = color or C.SURFACE3 local bh = math.min(h or 18, 20)
local btn = New("TextButton", { Size=UDim2.new(0,w or 88,0,bh), Position=UDim2.new(0,x or 8,0,y or 0),
Text=text, BackgroundColor3=base, BackgroundTransparency=0.08, TextColor3=D.BestText(base), Font=Enum.Font.GothamBold, TextSize=8, BorderSizePixel=0, ZIndex=6,
}, parent) Corner(btn, UDim.new(0,6)) Stroke(btn, D.Edge(base), 1.1) D.Shade(btn, Color3.fromRGB(255,255,255), Color3.fromRGB(182, 182, 182), 90)
D.Tactile(btn, 0.08) return btn end function S.Debounce(key, secs, fn) S._dbt = S._dbt or {}
local n = (S._dbt[key] or 0) + 1 S._dbt[key] = n task.delay(secs or 0.18, function() if S._dbt[key] ~= n then return end
S._dbt[key] = nil pcall(fn) end) end local y = 8 Label(codeTab, "💻 Nhập Code Tùy Chỉnh", y) y = y + 14 Label(codeTab, "👤 Tên Script", y)
y = y + 14 local nameIn = New("TextBox", { Size=UDim2.new(1,-16,0,26), Position=UDim2.new(0,8,0,y), Text="",
PlaceholderText="Nhập tên script...", PlaceholderColor3=Color3.fromRGB(160, 160, 160), BackgroundColor3=Color3.fromRGB(58, 58, 58), BackgroundTransparency=0.22, TextColor3=Color3.fromRGB(233, 233, 233), Font=Enum.Font.GothamMedium, TextSize=12, BorderSizePixel=0, ClearTextOnFocus=false,
Active=true, Selectable=true, ZIndex=10, TextXAlignment=Enum.TextXAlignment.Left, }, codeTab)
Corner(nameIn, UDim.new(0,5)) Stroke(nameIn, Color3.fromRGB(150, 150, 150), 1.5) New("UIPadding", {PaddingLeft=UDim.new(0,6)}, nameIn)
y = y + 32 Label(codeTab, "💻 Code (Lua)", y) y = y + 14 local codeIn = New("TextBox", { Size=UDim2.new(1,-16,0,80), Position=UDim2.new(0,8,0,y), Text="",
PlaceholderText="-- Nhập code Lua tại đây...", PlaceholderColor3=Color3.fromRGB(160, 160, 160), BackgroundColor3=Color3.fromRGB(66, 66, 66), BackgroundTransparency=0.22, TextColor3=Color3.fromRGB(233, 233, 233),
Font=Enum.Font.Code, TextSize=11, BorderSizePixel=0, ClearTextOnFocus=false, MultiLine=true, TextWrapped=true, TextXAlignment=Enum.TextXAlignment.Left, TextYAlignment=Enum.TextYAlignment.Top,
Active=true, Selectable=true, ZIndex=10, }, codeTab)
Corner(codeIn, UDim.new(0,5)) Stroke(codeIn, Color3.fromRGB(150, 150, 150), 1.5) New("UIPadding", {PaddingLeft=UDim.new(0,6), PaddingTop=UDim.new(0,4)}, codeIn)
y = y + 86 Label(codeTab, "🔁 Cài đặt lặp", y) y = y + 14 Label(codeTab, "Số lần lặp:", y) local repIn = New("TextBox", { Size=UDim2.new(0,55,0,24), Position=UDim2.new(0,8,0,y+12), Text="1",
PlaceholderColor3=Color3.fromRGB(160, 160, 160), BackgroundColor3=Color3.fromRGB(58, 58, 58), BackgroundTransparency=0.22, TextColor3=Color3.fromRGB(233, 233, 233), Font=Enum.Font.GothamMedium, TextSize=12, BorderSizePixel=0,
ClearTextOnFocus=false, Active=true, Selectable=true, ZIndex=10, }, codeTab) Corner(repIn, UDim.new(0,5)) Stroke(repIn, Color3.fromRGB(180, 180, 180), 1.2) Label(codeTab, "Thời gian chờ:", y+36)
local delIn = New("TextBox", { Size=UDim2.new(0,55,0,24), Position=UDim2.new(0,8,0,y+50), Text="0",
PlaceholderColor3=Color3.fromRGB(160, 160, 160), BackgroundColor3=Color3.fromRGB(58, 58, 58), BackgroundTransparency=0.22, TextColor3=Color3.fromRGB(233, 233, 233), Font=Enum.Font.GothamMedium, TextSize=12, BorderSizePixel=0,
ClearTextOnFocus=false, Active=true, Selectable=true, ZIndex=10, }, codeTab) Corner(delIn, UDim.new(0,5)) Stroke(delIn, Color3.fromRGB(180, 180, 180), 1.2)
local unitBtn = New("TextButton", { Size=UDim2.new(0,48,0,20), Position=UDim2.new(0,75,0,y+50), Text="Giây ▾",
BackgroundColor3=Color3.fromRGB(58, 58, 58), BackgroundTransparency=0.22, TextColor3=C.DARK, Font=Enum.Font.GothamBold, TextSize=8, BorderSizePixel=0, ZIndex=10,
}, codeTab) Corner(unitBtn,UDim.new(0,4)); Stroke(unitBtn) local ddFrame = New("Frame", { Size=UDim2.new(0,48,0,40), Position=UDim2.new(0,75,0,y+70),
BackgroundColor3=Color3.fromRGB(58, 58, 58), BackgroundTransparency=0.22, BorderSizePixel=0, Visible=false, ZIndex=15, }, codeTab) Corner(ddFrame,UDim.new(0,4)); Stroke(ddFrame)
local secOpt = New("TextButton", { Size=UDim2.new(1,0,0,20), Text="Giây", BackgroundColor3=Color3.fromRGB(66, 66, 66),
BackgroundTransparency=0, TextColor3=C.DARK, Font=Enum.Font.GothamBold, TextSize=8, BorderSizePixel=0, ZIndex=16, }, ddFrame)
local minOpt = New("TextButton", { Size=UDim2.new(1,0,0,20), Position=UDim2.new(0,0,0,20), Text="Phút",
BackgroundColor3=Color3.fromRGB(66, 66, 66), BackgroundTransparency=0.22, TextColor3=C.DARK, Font=Enum.Font.GothamBold, TextSize=8, BorderSizePixel=0, ZIndex=16, }, ddFrame)
unitBtn.Activated:Connect(function() ddFrame.Visible=not ddFrame.Visible end) secOpt.Activated:Connect(function() unitBtn.Text="Giây ▾"; ddFrame.Visible=false end)
minOpt.Activated:Connect(function() unitBtn.Text="Phút ▾"; ddFrame.Visible=false end) trackConn(UserInputService.InputBegan:Connect(function(i,gp) if gp then return end
if i.UserInputType==Enum.UserInputType.MouseButton1 or i.UserInputType==Enum.UserInputType.Touch then local f = Hit.inObject(unitBtn, i.Position.X, i.Position.Y)
or Hit.inObject(ddFrame, i.Position.X, i.Position.Y) if not f then ddFrame.Visible=false end end end)) y = y + 78
local runBtn = Button(codeTab, "▶ Chạy Code", 8, y, 220, 20, Color3.fromRGB(0,160,90)) local stopBtn = Button(codeTab, "⏹ Dừng", 234, y, 90, 20, C.RED)
y = y + 24 local saveBtn = Button(codeTab, "💾 Lưu Vào Danh Sách", 8, y, 316, 20, C.BLUE) y = y + 24
local statusLbl = Label(codeTab, "", y) statusLbl.TextColor3=Color3.fromRGB(255, 205, 64); statusLbl.TextSize=9; statusLbl.ZIndex=6 y = y + 14
local countLbl = Label(codeTab, "🔄 Tổng số lần đã chạy: 0", y) countLbl.TextColor3=C.GREEN; countLbl.TextSize=9; countLbl.ZIndex=6
codeTab.CanvasSize = UDim2.new(0, 0, 0, y + 30) stopBtn.Activated:Connect(function() Cancel(); statusLbl.Text="⏹️ Đã dừng" end)
runBtn.Activated:Connect(function() local t=math.clamp(tonumber(repIn.Text)or 1,1,1000) local d=math.max(tonumber(delIn.Text)or 0,0) if unitBtn.Text:find("Phút") then d=d*60 end
local ok,err=RunCode(codeIn.Text,nameIn.Text,nil,t,d) if not ok then statusLbl.Text=err or "❌ Lỗi không xác định" else
statusLbl.Text="⏳ Đang thực thi..." task.spawn(function() while runActive do if cancelled then statusLbl.Text="⏹️ Đã dừng"; return end task.wait(0.1) end if not cancelled then
local rep7 = S.RunReportText() statusLbl.Text = (rep7 ~= "") and rep7
or ("✅ Hoàn thành!" .. (S.lastParkNote and (" · " .. S.lastParkNote) or "")) statusLbl.TextColor3 = (S.lastRunReport and S.lastRunReport.fail > 0
and S.lastRunReport.ok == 0) and C.RED or Color3.fromRGB(255, 205, 64) end countLbl.Text="🔄 Tổng số lần đã chạy: "..totalRuns
task.delay(1.5, function() if statusLbl and statusLbl.Parent and (S.lastParkNote or S.lastRunReport) then
local rep7 = S.RunReportText() if rep7 ~= "" then statusLbl.Text = rep7 end end end) end) end end) local RebuildScripts
saveBtn.Activated:Connect(function() local n=nameIn.Text local c=codeIn.Text if #c==0 then statusLbl.Text="⚠️ Vui lòng nhập code!"; return end
if #n==0 then n="Script "..(#scripts+1) end local bn=n local cnt=1 while true do local ex=false
for _,s in ipairs(scripts) do if s.name==n then ex=true; break end end if not ex then break end cnt = cnt + (1) ; n=bn.." ("..cnt..")" end
table.insert(scripts,{name=n, code=c, expanded=false}) if RebuildScripts then RebuildScripts() end
Store.saveSoon() statusLbl.Text="✅ Đã lưu vào Tab 'Code Đã Lưu'! (đã ghi xuống đĩa)" end) local sy = 8 Label(savedCodeTab, "💾 Danh Sách Script Đã Lưu", sy) sy = sy + 18
local searchIn = New("TextBox", { Size=UDim2.new(1,-16,0,26), Position=UDim2.new(0,8,0,sy), Text="",
PlaceholderText="🔍 Tìm kiếm script...", PlaceholderColor3=Color3.fromRGB(160, 160, 160), BackgroundColor3=Color3.fromRGB(58, 58, 58), BackgroundTransparency=0.22, TextColor3=Color3.fromRGB(233, 233, 233),
Font=Enum.Font.GothamMedium, TextSize=12, BorderSizePixel=0, ClearTextOnFocus=false, Active=true, Selectable=true, ZIndex=10, TextXAlignment=Enum.TextXAlignment.Left,
}, savedCodeTab) Corner(searchIn, UDim.new(0,5)) Stroke(searchIn, Color3.fromRGB(180, 180, 180), 1.2) New("UIPadding", {PaddingLeft=UDim.new(0,6)}, searchIn) sy = sy + 32
Store.statusLbl = New("TextLabel", { Size=UDim2.new(1,-110,0,20), Position=UDim2.new(0,8,0,sy), Text="💾 ...", BackgroundTransparency=1, TextColor3=C.GRAY, Font=Enum.Font.GothamMedium, TextSize=9,
TextXAlignment=Enum.TextXAlignment.Left, TextYAlignment=Enum.TextYAlignment.Center, TextTruncate=Enum.TextTruncate.AtEnd, ZIndex=7,
}, savedCodeTab) Store.reloadBtn = New("TextButton", { Size=UDim2.new(0,78,0,18), Position=UDim2.new(1,-86,0,sy),
Text="🔄 Nạp lại", BackgroundColor3=C.BLUE, BackgroundTransparency=0.1, TextColor3=C.WHITE, Font=Enum.Font.GothamBold, TextSize=8, BorderSizePixel=0, ZIndex=8,
}, savedCodeTab) Corner(Store.reloadBtn, UDim.new(0,5)) Stroke(Store.reloadBtn, Color3.fromRGB(0,90,170), 1)
Store.refreshStatus = function() if not Store.statusLbl or not Store.statusLbl.Parent then return end local ns, nw, nf = #scripts, #waypoints, #featureTabs if Store.lastError then
Store.statusLbl.TextColor3=Color3.fromRGB(255, 160, 90) Store.statusLbl.Text = string.format("⚠️ %d script · %d WP — %s", ns, nw, Store.lastError)
elseif Store.mode == "file" then Store.statusLbl.TextColor3=Color3.fromRGB(58, 214, 140)
Store.statusLbl.Text = string.format("💾 %d script · %d WP · %s%s", ns, nw, Store.SAVE_FILE, Store.lastSavedAt and (" · lưu lúc " .. Store.lastSavedAt) or "")
elseif Store.mode == "memory" then Store.statusLbl.TextColor3=Color3.fromRGB(255, 205, 64)
Store.statusLbl.Text = string.format("⚠️ %d script · %d WP — chỉ giữ trong phiên chơi này (executor thiếu writefile)", ns, nw) elseif Store.mode == "empty" then
Store.statusLbl.TextColor3 = C.GRAY Store.statusLbl.Text = string.format("💾 Chưa lưu gì · sẽ ghi vào %s khi bạn bấm Lưu", Store.SAVE_FILE)
else Store.statusLbl.TextColor3 = C.GRAY Store.statusLbl.Text = "💾 Chưa lưu gì (executor thiếu writefile — chỉ giữ trong phiên chơi)" end end
S.DoReload = function() Store.load() RebuildScripts() if Store.restoreWaypoints then pcall(Store.restoreWaypoints) end if Store.restoreFeatures then pcall(Store.restoreFeatures) end
if Store.restoreSkins then pcall(Store.restoreSkins) end if Store.restoreObjTracks then pcall(Store.restoreObjTracks) end flash(Store.reloadBtn, "✅ Đã nạp", 1.4) end Store.reloadBtn.Activated:Connect(S.DoReload)
sy = sy + 24 local scriptList = New("Frame", { Size=UDim2.new(1,-16,0,0), Position=UDim2.new(0,8,0,sy), BackgroundTransparency=1, BorderSizePixel=0, ZIndex=6, }, savedCodeTab)
New("UIListLayout", {SortOrder=Enum.SortOrder.LayoutOrder, Padding=UDim.new(0,6)}, scriptList)
RebuildScripts = function() for _,c in ipairs(scriptList:GetChildren()) do if not c:IsA("UIListLayout") then c:Destroy() end end local term=searchIn.Text:lower() local disp={}
for _,d in ipairs(scripts) do if term=="" or d.name:lower():find(term,1,true) then table.insert(disp,d) end end if #disp==0 then New("TextLabel", {
Size=UDim2.new(1,0,0,40), Text=term~="" and "📭 Không tìm thấy script phù hợp" or "📭 Chưa có script nào được lưu",
BackgroundTransparency=1, TextColor3=C.GRAY, Font=Enum.Font.GothamMedium, TextSize=11, TextXAlignment=Enum.TextXAlignment.Center, TextYAlignment=Enum.TextYAlignment.Center, ZIndex=7,
}, scriptList) end local totalHeight = 0 for _, d in ipairs(disp) do local isExpanded = d.expanded or false local rowH = isExpanded and 160 or 42
local row = New("Frame", { Size=UDim2.new(1,0,0,rowH), BackgroundColor3=Color3.fromRGB(58, 58, 58),
BackgroundTransparency=0.25, BorderSizePixel=0, ZIndex=6, ClipsDescendants=true, }, scriptList) Corner(row,UDim.new(0,6)); Stroke(row)
local arrowBtn = New("TextButton", { Size=UDim2.new(0,20,0,20), Position=UDim2.new(0,6,0,10), Text=isExpanded and "▲" or "▼", BackgroundColor3=Color3.fromRGB(72, 72, 72), BackgroundTransparency=0,
TextColor3=C.BLUE, Font=Enum.Font.GothamBold, TextSize=9, BorderSizePixel=0, ZIndex=8, }, row) Corner(arrowBtn, UDim.new(0,4))
local nameLbl = New("TextLabel", { Size=UDim2.new(1,-150,0,40), Position=UDim2.new(0,32,0,0),
Text=d.name, BackgroundTransparency=1, TextColor3=C.DARK, Font=Enum.Font.GothamBold, TextSize=10, TextXAlignment=Enum.TextXAlignment.Left,
TextTruncate=Enum.TextTruncate.AtEnd, ZIndex=8, }, row) local delScriptBtn = New("TextButton", { Size=UDim2.new(0,48,0,20), Position=UDim2.new(1,-110,0,10),
Text="🗑 Xóa", BackgroundColor3=C.RED, BackgroundTransparency=0.1, TextColor3=C.WHITE, Font=Enum.Font.GothamBold, TextSize=8, BorderSizePixel=0, ZIndex=8,
}, row) Corner(delScriptBtn, UDim.new(0,5)) local runScriptBtn = New("TextButton", { Size=UDim2.new(0,52,0,20), Position=UDim2.new(1,-58,0,10),
Text="▶ Chạy", BackgroundColor3=C.GREEN, BackgroundTransparency=0.1, TextColor3=C.WHITE, Font=Enum.Font.GothamBold, TextSize=8, BorderSizePixel=0, ZIndex=8,
}, row) Corner(runScriptBtn, UDim.new(0,5)) if isExpanded then local codeBoxFrame = New("ScrollingFrame", {
Size=UDim2.new(1,-12,0,82), Position=UDim2.new(0,6,0,42), BackgroundColor3=Color3.fromRGB(52, 52, 52), BackgroundTransparency=0,
BorderSizePixel=0, ZIndex=8, ScrollBarThickness=4, CanvasSize=UDim2.new(0,0,0,0), AutomaticCanvasSize=Enum.AutomaticSize.Y, ScrollingDirection=Enum.ScrollingDirection.Y,
ScrollingEnabled=true, VerticalScrollBarInset=Enum.ScrollBarInset.ScrollBar, }, row) Corner(codeBoxFrame, UDim.new(0,5)) Stroke(codeBoxFrame, Color3.fromRGB(190, 190, 190), 1)
local codeLbl = New("TextBox", { Size=UDim2.new(1,-8,0,0), Position=UDim2.new(0,4,0,4),
AutomaticSize=Enum.AutomaticSize.Y, Text=d.code, TextColor3=Color3.fromRGB(226, 226, 226), BackgroundTransparency=1,
Font=Enum.Font.Code, TextSize=10, TextXAlignment=Enum.TextXAlignment.Left, TextYAlignment=Enum.TextYAlignment.Top, MultiLine=true, TextWrapped=true,
ClearTextOnFocus=false, TextEditable=false, Active=true, ZIndex=9, }, codeBoxFrame) local copyBtn = New("TextButton", { Size=UDim2.new(0,98,0,20), Position=UDim2.new(0,6,0,128),
Text="📋 Sao Chép Code", BackgroundColor3=C.BLUE, BackgroundTransparency=0.1, TextColor3=C.WHITE, Font=Enum.Font.GothamBold, TextSize=8, BorderSizePixel=0, ZIndex=8,
}, row) Corner(copyBtn, UDim.new(0,5)) copyBtn.Activated:Connect(function() if S.CopyToClipboard(d.code) then
flash(copyBtn, "✅ Đã Sao Chép!", 1.5) else codeLbl:CaptureFocus() codeLbl.SelectionStart = 1 codeLbl.CursorPosition = #d.code + 1 flash(copyBtn, "⚠️ Đã Bôi Đen Code", 1.5) end end) end
arrowBtn.Activated:Connect(function() d.expanded = not d.expanded RebuildScripts() Store.saveSoon() end) runScriptBtn.Activated:Connect(function() local prev = runScriptBtn.Text
local prevColor = runScriptBtn.TextColor3 RunCode(d.code, d.name, runScriptBtn, 1, 0) runScriptBtn.Text = "⏳ ..."
task.spawn(function() local waited = 0 while runActive and waited < 60 do task.wait(0.1); waited = waited + 0.1 end task.wait(0.4)
local rep = S.lastRunReport local txt = S.RunReportText() local bad = rep and rep.fail > 0 and rep.ok == 0 if bad then runScriptBtn.Text = "❌ lỗi" runScriptBtn.TextColor3 = C.RED
elseif rep and (rep.guis or 0) > 0 then runScriptBtn.Text = "🧩 vào tab" elseif rep and rep.parked then runScriptBtn.Text = "🪟 ngoài MH" else
runScriptBtn.Text = "✅ xong" end pcall(function() if Store.statusLbl and Store.statusLbl.Parent then
Store.statusLbl.Text = "▶ '" .. tostring(d.name) .. "' · " .. (txt ~= "" and txt or "xong") Store.statusLbl.TextColor3 = bad and C.RED or C.GRAY end
end) task.delay(2.2, function() if runScriptBtn and runScriptBtn.Parent then runScriptBtn.Text = prev runScriptBtn.TextColor3 = prevColor end end) end) end)
delScriptBtn.Activated:Connect(function() local origIdx = nil for idx, s in ipairs(scripts) do if s == d then origIdx = idx; break end
end if origIdx then table.remove(scripts, origIdx) RebuildScripts() Store.saveSoon() end end)
totalHeight = totalHeight + rowH + 6 end local listH = math.max(totalHeight, 40) scriptList.Size = UDim2.new(1,-16,0,listH)
savedCodeTab.CanvasSize = UDim2.new(0, 0, 0, sy + listH + 30) if Store.refreshStatus then Store.refreshStatus() end end
searchIn:GetPropertyChangedSignal("Text"):Connect(function() S.Debounce("savedSearch", 0.18, RebuildScripts) end) RebuildScripts()

local function ToggleMainFrame() main.Visible = not main.Visible
togBtn.Text = main.Visible and "✕" or ""
if not main.Visible then ReleaseHubFocus() end
if main.Visible then pcall(function()
if D.openTween then D.openTween:Cancel() end local ts, tp = main.Size, main.Position
main.Size = UDim2.new(ts.X.Scale, math.max(160, ts.X.Offset - 24), ts.Y.Scale, math.max(110, ts.Y.Offset - 16))
main.Position = UDim2.new(tp.X.Scale, tp.X.Offset + 12, tp.Y.Scale, tp.Y.Offset + 8) D.openTween = TweenService:Create(main,
TweenInfo.new(0.2, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {Size = ts, Position = tp})
D.openTween:Play() D.openTween.Completed:Connect(function() D.openTween = nil
pcall(BcFit)
end) end)
end
pcall(function() if S.PagePerf and S.PagePerf.OnMainVisibilityChanged then S.PagePerf.OnMainVisibilityChanged() end end)
end
closeBtn.Activated:Connect(function() pcall(function() if D.openTween then D.openTween:Cancel() D.openTween = nil end end)
main.Visible = false togBtn.Text = ""
ReleaseHubFocus()
pcall(function() if S.PagePerf and S.PagePerf.OnMainVisibilityChanged then S.PagePerf.OnMainVisibilityChanged() end end)
end)
dragLockBtn.Activated:Connect(function() S.dragMenu = not S.dragMenu
if S.dragMenu then dragLockBtn.Text = "🔓"
dragLockBtn.TextColor3 = C.ACCENT
else dragLockBtn.Text = "🔒"
dragLockBtn.TextColor3 = C.MUTED end
end)
trackConn(titleBar.InputBegan:Connect(function(i) if S.dragMenu and (i.UserInputType==Enum.UserInputType.MouseButton1 or i.UserInputType==Enum.UserInputType.Touch) then
pcall(function() if D.openTween then D.openTween:Cancel() D.openTween = nil end end)
S.dragging=true S.dragStart=i.Position
S.startPos=main.Position end
end))
trackConn(UserInputService.InputChanged:Connect(function(i) if S.dragging and S.startPos and S.dragStart and (i.UserInputType==Enum.UserInputType.MouseMovement or i.UserInputType==Enum.UserInputType.Touch) then
local d=i.Position-S.dragStart main.Position=UDim2.new(S.startPos.X.Scale, S.startPos.X.Offset+d.X, S.startPos.Y.Scale, S.startPos.Y.Offset+d.Y)
end end))
trackConn(UserInputService.InputEnded:Connect(function(i) if i.UserInputType==Enum.UserInputType.MouseButton1 or i.UserInputType==Enum.UserInputType.Touch then
S.dragging=false end
end))
trackConn(togBtn.InputBegan:Connect(function(i) if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
if S.dragMenu then S.togDragging = true
S.togDragStart = i.Position S.togStartPos = togBtn.Position
S.togMoved = false end
end end))
trackConn(UserInputService.InputChanged:Connect(function(i) if S.togDragging and S.dragMenu and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
local delta = i.Position - S.togDragStart if delta.Magnitude > 5 then
S.togMoved = true end if S.togMoved then
togBtn.Position = UDim2.new( S.togStartPos.X.Scale, S.togStartPos.X.Offset + delta.X,
S.togStartPos.Y.Scale, S.togStartPos.Y.Offset + delta.Y )
end end end))
trackConn(UserInputService.InputEnded:Connect(function(i) if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
if S.togDragging then S.togDragging = false
if not S.togMoved then ToggleMainFrame()
end end
end end))
togBtn.Activated:Connect(function() if not S.dragMenu then
ToggleMainFrame() end
end)
trackConn(UserInputService.InputBegan:Connect(function(i, gp) if not gp and i.KeyCode == Enum.KeyCode.RightControl then
ToggleMainFrame() end
end))
main.Visible = true togBtn.Text = "✕"
print(string.format( "✅ taodepzai v5.0 NOIR · bản 2 tab (💻 Code + 💾 Code Đã Lưu) — sẵn sàng! Đã nạp lại %d script + %d waypoint từ bộ nhớ (chế độ: %s%s)",
Store.loadedScripts, Store.loadedWp, Store.mode, Store.lastError and (" | ⚠️ " .. Store.lastError) or ""
)) print("   💾 File lưu: " .. Store.SAVE_FILE .. " (trong thư mục workspace của executor — sống qua cả lần rejoin)")
print("   Tính năng: 💻 Code (nhập + chạy + lưu) · 💾 Code Đã Lưu (tìm kiếm / chạy / sao chép / xoá)")
