-- ============================================================
-- tests/test_code_only.lua — test chức năng cho script-code-only.js
-- Chạy bằng: python3 tests/run_tests.py
-- Môi trường: tests/roblox_mock.lua (Roblox giả) + lupa (Lua 5.5)
-- ============================================================

local PASS, FAIL = 0, 0
local FAILS = {}

local function say(...)
  local parts = {}
  for i = 1, select("#", ...) do parts[#parts + 1] = tostring(select(i, ...)) end
  io.stdout:write(table.concat(parts, " ") .. "\n")
end

local function test(name, fn)
  local t0 = os.clock()
  local ok, err = xpcall(fn, debug.traceback)
  local ms = math.floor((os.clock() - t0) * 1000 + 0.5)
  if ok then
    PASS = PASS + 1
    say(string.format("[PASS] %-62s %dms", name, ms))
  else
    FAIL = FAIL + 1
    FAILS[#FAILS + 1] = { name = name, err = err }
    say(string.format("[FAIL] %-62s %dms", name, ms))
    say("       " .. tostring(err):gsub("\n", "\n       "))
  end
end

-- ---------- tiện ích ----------
local function playerGui()
  return game:GetService("Players").LocalPlayer:FindFirstChild("PlayerGui")
end

local function gui()
  return playerGui():FindFirstChild("ExMenu")
end

local function all(root, cls, pred)
  local out = {}
  local function walk(inst)
    for _, c in ipairs(inst:GetChildren()) do
      if (cls == nil or c.ClassName == cls) and (pred == nil or pred(c)) then
        out[#out + 1] = c
      end
      walk(c)
    end
  end
  walk(root)
  return out
end

local function byText(root, cls, text)
  return all(root, cls, function(c) return c.Text == text end)[1]
end

local function byPlaceholder(root, ph)
  return all(root, "TextBox", function(c) return c.PlaceholderText == ph end)[1]
end

-- xoá trạng thái do lần nạp trước để lại, rồi nạp lại script từ đầu
local function fresh()
  local pg = playerGui()
  for _, c in ipairs(pg:GetChildren()) do c:Destroy() end
  __MOCK_RESET()
  local globalsToClear = {
    "loadstring", "getgenv", "getrenv", "identifyexecutor", "getexecutorname", "getscript",
    "getcallingscript", "checkcaller", "isourclosure", "is_synapse_function",
    "setclipboard", "toclipboard", "set_clipboard", "readfile", "writefile", "appendfile",
    "isfile", "delfile", "listfiles", "makefolder", "isfolder", "delfolder",
    "getcustomasset", "getsynasset", "request", "http_request", "http", "HttpRequest",
    "hookfunction", "hookmetamethod", "getrawmetatable", "setrawmetatable", "setreadonly",
    "isreadonly", "newcclosure", "getnamecallmethod", "setnamecallmethod", "getconnections",
    "Drawing", "gethui", "setfpscap", "fireproximityprompt", "queue_on_teleport",
    "__BC_SHIMMED_MAP", "BcFitLast",
  }
  for k in pairs(_G) do
    if type(k) == "string" and (k:find("^BananaCatHub") or k:find("^BcFitLast")) then
      _G[k] = nil
    end
  end
  for _, k in ipairs(globalsToClear) do _G[k] = nil end
  CLIPBOARD.text = ""
  setclipboard = function(t) CLIPBOARD.text = tostring(t); return true end
  toclipboard = setclipboard
  set_clipboard = setclipboard
  local f, lerr = load(__SRC, "@script-code-only.js")
  assert(f, "lỗi biên dịch: " .. tostring(lerr))
  local ok, err = xpcall(f, debug.traceback)
  assert(ok, "lỗi khi chạy script: " .. tostring(err))
end

local function codePage()
  return byText(gui(), "TextButton", "▶ Chạy Code").Parent
end

local function directLabels(page)
  local out = {}
  for _, c in ipairs(page:GetChildren()) do
    if c.ClassName == "TextLabel" then out[#out + 1] = c end
  end
  return out
end

-- tab 💻 Code có đúng 8 TextLabel: tiêu đề, 5 nhãn cài đặt, statusLbl, countLbl
local function statusLabel()
  local labels = directLabels(codePage())
  assert(#labels == 8, "số TextLabel trong tab Code = " .. #labels .. " (mong đợi 8)")
  return labels[7]
end

local function countLabel()
  local labels = directLabels(codePage())
  return labels[8]
end

local function codeInput()
  return byPlaceholder(gui(), "-- Nhập code Lua tại đây...")
end

local function nameInput()
  return byPlaceholder(gui(), "Nhập tên script...")
end

local function searchInput()
  return byPlaceholder(gui(), "🔍 Tìm kiếm script...")
end

local function savedData()
  return {
    version = 3,
    scripts = { { name = "Saved1", code = "print('saved')" } },
    waypoints = {},
    features = {},
  }
end

-- ============================================================
-- NHÓM A · kết cấu file & UI
-- ============================================================

test("A01 · Nạp script không lỗi, in thông báo sẵn sàng", function()
  fresh()
  local out = table.concat(__MOCK_OUT(), "\n")
  assert(out:find("bản 2 tab", 1, true), "thiếu dòng khởi động trong print")
  assert(#__MOCK_ERRORS() == 0, "lỗi runtime: " .. table.concat(__MOCK_ERRORS(), " | "))
end)

test("A02 · Tab bar chỉ có 2 nút: 💻 và 💾", function()
  fresh()
  local codeBtn = byText(gui(), "TextButton", "💻")
  local savedBtn = byText(gui(), "TextButton", "💾")
  assert(codeBtn and savedBtn, "thiếu nút tab")
  local bar = codeBtn.Parent
  local n = 0
  for _, c in ipairs(bar:GetChildren()) do
    if c.ClassName == "TextButton" then n = n + 1 end
  end
  assert(n == 2, "tab bar có " .. n .. " nút (mong đợi 2)")
  assert(codeBtn.LayoutOrder == 1, "Code phải là tab 1")
  assert(savedBtn.LayoutOrder == 2, "Code Đã Lưu phải là tab 2")
  assert(codeBtn:GetAttribute("BCTabName") == "Code", "tên tab 1 sai")
  assert(savedBtn:GetAttribute("BCTabName") == "Code Đã Lưu", "tên tab 2 sai")
end)

test("A03 · Không còn dấu vết tab cũ trong toàn bộ UI", function()
  fresh()
  local texts = {}
  for _, c in ipairs(all(gui(), nil, function(c) return type(c.Text) == "string" end)) do
    texts[#texts + 1] = c.Text
  end
  local blob = table.concat(texts, "\n")
  for _, bad in ipairs({ "Hỗ Trợ", "Script Hub", "Người Chơi", "Thiết Lập", "Tạo Tính Năng",
    "GUI Ngoài", "Nhúng GUI", "Đoán GUI", "Đưa GUI", "LƯU SCRIPT", "VẬT THỂ" }) do
    assert(not blob:find(bad, 1, true), "còn chữ '" .. bad .. "' trong UI")
  end
  local chips = all(gui(), "Frame", function(c) return c.Name == "PageChips" end)[1]
  assert(chips, "thiếu PageChips")
  local cnt = 0
  for _, c in ipairs(chips:GetChildren()) do
    if c.ClassName == "TextButton" then cnt = cnt + 1 end
  end
  assert(cnt == 0, "PageChips còn " .. cnt .. " công tắc embed/guess/park")
end)

test("A04 · Mở tab 💻 Code mặc định, chỉ đúng 1 tab hiện", function()
  fresh()
  local codePage = byText(gui(), "TextButton", "▶ Chạy Code").Parent
  local savedPage = byText(gui(), "TextButton", "🔄 Nạp lại").Parent
  assert(codePage.Visible == true, "tab Code phải hiện khi khởi động")
  assert(savedPage.Visible ~= true, "tab Code Đã Lưu phải ẩn")
  local vis = 0
  for _, c in ipairs(codePage.Parent:GetChildren()) do
    if c.ClassName == "ScrollingFrame" and c.Visible == true then vis = vis + 1 end
  end
  assert(vis == 1, "có " .. vis .. " tab đang hiện")
end)

test("A05 · Bấm tab 💾 thì chuyển trang, bấm tab 💻 thì quay lại", function()
  fresh()
  local codePage = byText(gui(), "TextButton", "▶ Chạy Code").Parent
  local savedPage = byText(gui(), "TextButton", "🔄 Nạp lại").Parent
  byText(gui(), "TextButton", "💾").Activated:fire()
  assert(savedPage.Visible == true, "chưa hiện tab Code Đã Lưu")
  assert(codePage.Visible ~= true, "tab Code vẫn hiện")
  byText(gui(), "TextButton", "💻").Activated:fire()
  assert(codePage.Visible == true, "chưa quay lại tab Code")
  assert(savedPage.Visible ~= true, "tab Code Đã Lưu vẫn hiện")
end)

test("A06 · Nút ✕ / phím RightControl ẩn-hiện menu", function()
  fresh()
  local mainFrame = all(gui(), "Frame", function(c) return c.Size and c.Size.X and c.Size.X.Offset == 540 end)[1]
  assert(mainFrame, "không tìm thấy khung chính")
  assert(mainFrame.Visible == true, "menu phải hiện khi khởi động")
  local kb = { UserInputType = Enum.UserInputType.Keyboard, KeyCode = Enum.KeyCode.RightControl }
  UserInputService.InputBegan:fire(kb, false)
  assert(mainFrame.Visible == false, "RightControl phải ẩn menu")
  UserInputService.InputBegan:fire(kb, false)
  assert(mainFrame.Visible == true, "RightControl lần 2 phải hiện menu")
  byText(gui(), "TextButton", "✕").Activated:fire()
  assert(mainFrame.Visible == false, "nút ✕ phải ẩn menu")
end)

test("A07 · Dropdown đơn vị thời gian (Giây/Phút) hoạt động", function()
  fresh()
  local unitBtn = byText(gui(), "TextButton", "Giây ▾")
  assert(unitBtn, "không thấy nút chọn đơn vị")
  local minuteOpt = byText(gui(), "TextButton", "Phút")
  local ddFrame = minuteOpt.Parent
  assert(ddFrame.Visible ~= true, "dropdown phải đóng sẵn")
  unitBtn.Activated:fire()
  assert(ddFrame.Visible == true, "bấm nút đơn vị phải mở dropdown")
  minuteOpt.Activated:fire()
  assert(unitBtn.Text == "Phút ▾", "chưa đổi đơn vị: " .. tostring(unitBtn.Text))
  assert(ddFrame.Visible == false, "dropdown phải đóng sau khi chọn")
end)

-- ============================================================
-- NHÓM B · tab nhập code (chạy code)
-- ============================================================

test("B01 · Chạy khi ô code trống → báo lỗi, hub không sập", function()
  fresh()
  local runBtn = byText(gui(), "TextButton", "▶ Chạy Code")
  runBtn.Activated:fire()
  __MOCK_PUMP(2)
  local st = statusLabel().Text
  assert(st:find("Vui lòng nhập code", 1, true), "status: " .. tostring(st))
  assert(#__MOCK_ERRORS() == 0, "lỗi runtime: " .. table.concat(__MOCK_ERRORS(), " | "))
end)

test("B02 · Chạy code hợp lệ → thực thi đúng, đếm lần chạy tăng", function()
  fresh()
  _G.__ran = nil
  codeInput().Text = "_G.__ran = (_G.__ran or 0) + 1"
  byText(gui(), "TextButton", "▶ Chạy Code").Activated:fire()
  __MOCK_PUMP(4)
  assert(_G.__ran == 1, "_G.__ran = " .. tostring(_G.__ran))
  assert(countLabel().Text:find(": 1", 1, true), "countLbl: " .. tostring(countLabel().Text))
  local st = statusLabel().Text
  assert(st:find("Đã chạy xong", 1, true) or st:find("Hoàn thành", 1, true), "status: " .. tostring(st))
end)

test("B03 · Code lỗi cú pháp → báo lỗi rõ ràng, hub vẫn chạy", function()
  fresh()
  codeInput().Text = "this is not lua ((("
  byText(gui(), "TextButton", "▶ Chạy Code").Activated:fire()
  __MOCK_PUMP(3)
  local st = statusLabel().Text
  assert(st:find("❌", 1, true), "status: " .. tostring(st))
  assert(countLabel().Text:find(": 1", 1, true), "vẫn phải đếm 1 lần chạy lỗi")
  assert(#__MOCK_ERRORS() == 0, "lỗi runtime: " .. table.concat(__MOCK_ERRORS(), " | "))
end)

test("B04 · Code runtime error → báo lỗi, hub vẫn chạy", function()
  fresh()
  codeInput().Text = 'error("boom")'
  byText(gui(), "TextButton", "▶ Chạy Code").Activated:fire()
  __MOCK_PUMP(3)
  local st = statusLabel().Text
  assert(st:find("boom", 1, true), "status phải chứa chữ boom: " .. tostring(st))
  assert(#__MOCK_ERRORS() == 0, "lỗi runtime: " .. table.concat(__MOCK_ERRORS(), " | "))
end)

test("B05 · Số lần lặp = 2 → chạy đúng 2 lần", function()
  fresh()
  _G.__ran = nil
  codeInput().Text = "_G.__ran = (_G.__ran or 0) + 1"
  all(gui(), "TextBox", function(c) return c.Text == "1" end)[1].Text = "2"
  byText(gui(), "TextButton", "▶ Chạy Code").Activated:fire()
  __MOCK_PUMP(4)
  assert(_G.__ran == 2, "_G.__ran = " .. tostring(_G.__ran))
  assert(countLabel().Text:find(": 2", 1, true), "countLbl: " .. tostring(countLabel().Text))
end)

test("B06 · Code là link trần → tự bọc loadstring, lỗi mạng không làm sập hub", function()
  fresh()
  codeInput().Text = "https://example.com/a.lua"
  byText(gui(), "TextButton", "▶ Chạy Code").Activated:fire()
  __MOCK_PUMP(3)
  local st = statusLabel().Text
  assert(st:find("❌", 1, true), "status: " .. tostring(st))
  assert(#__MOCK_ERRORS() == 0, "lỗi runtime: " .. table.concat(__MOCK_ERRORS(), " | "))
end)

test("B07 · Nút ⏹ Dừng báo 'Đã dừng'", function()
  fresh()
  byText(gui(), "TextButton", "⏹ Dừng").Activated:fire()
  local st = statusLabel().Text
  assert(st:find("Đã dừng", 1, true), "status: " .. tostring(st))
end)

-- ============================================================
-- NHÓM C · tab Code Đã Lưu (lưu / chạy / copy / xoá / tìm kiếm / nạp lại)
-- ============================================================

test("C01 · Lưu script → ghi vào bộ nhớ + hiện trong danh sách", function()
  fresh()
  nameInput().Text = "Auto Farm"
  codeInput().Text = "print('hi')"
  byText(gui(), "TextButton", "💾 Lưu Vào Danh Sách").Activated:fire()
  __MOCK_PUMP(3)
  local data = _G.BananaCatHub_SavedData
  assert(type(data) == "table", "chưa có _G.BananaCatHub_SavedData")
  assert(#data.scripts == 1, "số script lưu = " .. tostring(#data.scripts))
  assert(data.scripts[1].name == "Auto Farm", "tên sai: " .. tostring(data.scripts[1].name))
  assert(data.scripts[1].code == "print('hi')", "code sai")
  assert(statusLabel().Text:find("Đã lưu", 1, true), "status: " .. tostring(statusLabel().Text))
  local rows = all(gui(), "TextLabel", function(c) return c.Text == "Auto Farm" end)
  assert(#rows == 1, "không thấy dòng script trong tab Code Đã Lưu")
end)

test("C02 · Lưu trùng tên → tự thêm số thứ tự", function()
  fresh()
  nameInput().Text = "Dup"
  codeInput().Text = "print(1)"
  local saveBtn = byText(gui(), "TextButton", "💾 Lưu Vào Danh Sách")
  saveBtn.Activated:fire()
  saveBtn.Activated:fire()
  __MOCK_PUMP(3)
  local names = {}
  for _, s in ipairs(_G.BananaCatHub_SavedData.scripts) do names[#names + 1] = s.name end
  assert(#names == 2, "phải có 2 script, có " .. #names)
  assert(names[1] == "Dup" and names[2] == "Dup (2)", table.concat(names, ", "))
end)

test("C03 · Nạp lại từ bộ nhớ (🔄 Nạp lại) → danh sách hiện đúng", function()
  fresh()
  _G.BananaCatHub_SavedData = savedData()
  byText(gui(), "TextButton", "🔄 Nạp lại").Activated:fire()
  __MOCK_PUMP(2)
  assert(byText(gui(), "TextLabel", "Saved1"), "không thấy Saved1 sau khi nạp lại")
  assert(#__MOCK_ERRORS() == 0, "lỗi runtime: " .. table.concat(__MOCK_ERRORS(), " | "))
end)

test("C04 · Bấm ▶ Chạy trong danh sách → chạy code đã lưu", function()
  fresh()
  _G.__ran = nil
  _G.BananaCatHub_SavedData = {
    version = 3,
    scripts = { { name = "Saved1", code = "_G.__ran = (_G.__ran or 0) + 5" } },
    waypoints = {},
    features = {},
  }
  byText(gui(), "TextButton", "🔄 Nạp lại").Activated:fire()
  local runInList = byText(gui(), "TextButton", "▶ Chạy")
  assert(runInList, "không thấy nút ▶ Chạy trong danh sách")
  runInList.Activated:fire()
  __MOCK_PUMP(5)
  assert(_G.__ran == 5, "_G.__ran = " .. tostring(_G.__ran))
end)

test("C05 · Bấm 📋 Sao Chép Code → clipboard nhận đúng code", function()
  fresh()
  _G.BananaCatHub_SavedData = savedData()
  byText(gui(), "TextButton", "🔄 Nạp lại").Activated:fire()
  byText(gui(), "TextButton", "▼").Activated:fire()
  __MOCK_PUMP(2)
  local copyBtn = byText(gui(), "TextButton", "📋 Sao Chép Code")
  assert(copyBtn, "không thấy nút sao chép")
  copyBtn.Activated:fire()
  assert(__MOCK_CLIPBOARD() == "print('saved')", "clipboard = " .. tostring(__MOCK_CLIPBOARD()))
  __MOCK_PUMP(2)
  assert(#__MOCK_ERRORS() == 0, "lỗi runtime: " .. table.concat(__MOCK_ERRORS(), " | "))
end)

test("C06 · Tìm kiếm lọc đúng theo tên", function()
  fresh()
  _G.BananaCatHub_SavedData = {
    version = 3,
    scripts = { { name = "Alpha", code = "print(1)" }, { name = "Beta", code = "print(2)" } },
    waypoints = {},
    features = {},
  }
  byText(gui(), "TextButton", "🔄 Nạp lại").Activated:fire()
  assert(byText(gui(), "TextLabel", "Alpha") and byText(gui(), "TextLabel", "Beta"), "thiếu dòng script")
  local search = searchInput()
  search.Text = "alp"
  search:GetPropertyChangedSignal("Text"):fire()
  __MOCK_PUMP(3)
  assert(byText(gui(), "TextLabel", "Alpha"), "mất dòng Alpha")
  assert(not byText(gui(), "TextLabel", "Beta"), "Beta vẫn còn sau khi lọc")
  search.Text = "zzz"
  search:GetPropertyChangedSignal("Text"):fire()
  __MOCK_PUMP(3)
  assert(all(gui(), "TextLabel", function(c) return c.Text:find("Không tìm thấy", 1, true) ~= nil end)[1],
    "thiếu thông báo không tìm thấy")
end)

test("C07 · Bấm 🗑 Xóa trong danh sách → script bị xoá khỏi bộ nhớ", function()
  fresh()
  _G.BananaCatHub_SavedData = savedData()
  byText(gui(), "TextButton", "🔄 Nạp lại").Activated:fire()
  local delBtn = byText(gui(), "TextButton", "🗑 Xóa")
  assert(delBtn, "không thấy nút xoá")
  delBtn.Activated:fire()
  __MOCK_PUMP(3)
  assert(#_G.BananaCatHub_SavedData.scripts == 0, "còn " .. tostring(#_G.BananaCatHub_SavedData.scripts) .. " script")
  assert(all(gui(), "TextLabel", function(c) return c.Text:find("Chưa có script nào", 1, true) ~= nil end)[1],
    "thiếu dòng trống sau khi xoá")
end)

test("C08 · Mở rộng dòng (▼) hiện code + nút sao chép, thu gọn (▲) ẩn lại", function()
  fresh()
  _G.BananaCatHub_SavedData = savedData()
  byText(gui(), "TextButton", "🔄 Nạp lại").Activated:fire()
  local arrow = byText(gui(), "TextButton", "▼")
  assert(arrow, "không thấy mũi tên mở rộng")
  assert(not byText(gui(), "TextButton", "📋 Sao Chép Code"), "chưa mở thì không được hiện nút copy")
  arrow.Activated:fire()
  __MOCK_PUMP(2)
  assert(byText(gui(), "TextButton", "📋 Sao Chép Code"), "mở rộng phải hiện nút copy")
  assert(all(gui(), "TextBox", function(c) return c.Text == "print('saved')" end)[1],
    "mở rộng phải hiện code đã lưu")
  byText(gui(), "TextButton", "▲").Activated:fire()
  __MOCK_PUMP(2)
  assert(not byText(gui(), "TextButton", "📋 Sao Chép Code"), "thu gọn phải ẩn nút copy")
end)

test("C09 · Không còn lỗi runtime sau toàn bộ thao tác trên", function()
  fresh()
  nameInput().Text = "Smoke"
  codeInput().Text = "_G.__smoke = (_G.__smoke or 0) + 1"
  byText(gui(), "TextButton", "▶ Chạy Code").Activated:fire()
  byText(gui(), "TextButton", "💾 Lưu Vào Danh Sách").Activated:fire()
  byText(gui(), "TextButton", "💾").Activated:fire()
  byText(gui(), "TextButton", "🔄 Nạp lại").Activated:fire()
  __MOCK_PUMP(6)
  assert(_G.__smoke == 1, "code không chạy: " .. tostring(_G.__smoke))
  assert(#__MOCK_ERRORS() == 0, "lỗi runtime: " .. table.concat(__MOCK_ERRORS(), " | "))
end)

-- ============================================================
-- NHÓM E · giao diện (nền đen + xám trong suốt) & không mất tính năng
-- ============================================================

local function isNeutral(col)
  return math.abs(col.R - col.G) < 0.03 and math.abs(col.G - col.B) < 0.03
end

-- màu thực tế nhìn thấy: nếu có UIGradient (D.Paint/D.Paint3) thì lấy màu keypoint đầu
local function effectiveColor(inst)
  local g = inst:FindFirstChildOfClass("UIGradient")
  if g and g.Color and g.Color.Keypoints and g.Color.Keypoints[1] then
    return g.Color.Keypoints[1].Value
  end
  return inst.BackgroundColor3
end

test("E01 · Nền menu màu đen, panel xám trong suốt", function()
  fresh()
  local mainFrame = all(gui(), "Frame", function(c)
    return c.Size and c.Size.X and c.Size.X.Offset == 540 and c.Size.Y.Offset == 340
  end)[1]
  assert(mainFrame, "không tìm thấy khung menu")
  assert(mainFrame.BackgroundTransparency <= 0.1, "nền menu phải gần như đục")
  local grad = mainFrame:FindFirstChildOfClass("UIGradient")
  local kp = grad.Color.Keypoints
  -- nền menu: phần lớn gradient phải đen (chỉ mép trên có vệt xám nhẹ)
  local lum = 0
  for _, k in ipairs(kp) do
    lum = lum + 0.2126 * k.Value.R + 0.7152 * k.Value.G + 0.0722 * k.Value.B
  end
  lum = lum / #kp
  assert(lum <= 0.08, "nền menu phải chủ yếu đen (lum trung bình " .. string.format("%.3f", lum) .. ")")
  assert(kp[2].Value.R <= 0.02 and kp[#kp].Value.R <= 0.02, "giữa và đáy nền phải đen")
  assert(isNeutral(kp[1].Value), "mép trên phải xám trung tính: " .. tostring(kp[1].Value))
  local titleBar = all(gui(), "Frame", function(c) return c.Name == "TitleAccent" end)[1].Parent
  assert(isNeutral(effectiveColor(titleBar)), "titleBar phải xám trung tính: " .. tostring(effectiveColor(titleBar)))
  assert(titleBar.BackgroundTransparency > 0.1, "titleBar phải trong suốt")
  local codeIn = codeInput()
  assert(isNeutral(codeIn.BackgroundColor3), "ô code phải xám trung tính: " .. tostring(codeIn.BackgroundColor3))
  assert(codeIn.BackgroundTransparency > 0.1, "ô code phải trong suốt")
  -- tạo 1 dòng script để kiểm tra nền dòng
  _G.BananaCatHub_SavedData = savedData()
  byText(gui(), "TextButton", "🔄 Nạp lại").Activated:fire()
  __MOCK_PUMP(2)
  local row = all(gui(), "Frame", function(c) return c.Size and c.Size.Y and c.Size.Y.Offset == 42 end)[1]
  assert(row, "không thấy dòng script")
  assert(isNeutral(row.BackgroundColor3), "dòng script phải xám trung tính: " .. tostring(row.BackgroundColor3))
  assert(row.BackgroundTransparency > 0.1, "dòng script phải trong suốt")
end)

test("E02 · Không còn màu tối ngả xanh/tím trong toàn bộ UI", function()
  fresh()
  local n = 0
  for _, inst in ipairs(all(gui(), nil, function(c)
    return (c.ClassName == "Frame" or c.ClassName == "TextBox" or c.ClassName == "TextButton"
      or c.ClassName == "ScrollingFrame") and c.BackgroundColor3 ~= nil
  end)) do
    local col = effectiveColor(inst)
    if typeof(col) == "Color3" then
      local lum = 0.2126 * col.R + 0.7152 * col.G + 0.0722 * col.B
      if lum < 0.35 then
        n = n + 1
        assert(isNeutral(col), "màu tối không trung tính trên " .. inst.ClassName .. " " .. tostring(inst.Name)
          .. ": " .. tostring(col))
      end
    end
  end
  assert(n >= 10, "quét quá ít phần tử tối: " .. n)
end)

test("E03 · Không mất nút / ô nhập / nhãn nào của 2 tab", function()
  fresh()
  local buttons = { "▶ Chạy Code", "⏹ Dừng", "💾 Lưu Vào Danh Sách", "Giây ▾", "🔄 Nạp lại",
    "💻", "💾", "✕", "🔒", "↖", "↗", "↙", "↘" }
  for _, t in ipairs(buttons) do
    assert(byText(gui(), "TextButton", t), "thiếu nút: " .. t)
  end
  local boxes = all(gui(), "TextBox")
  assert(#boxes == 5, "phải còn 5 ô nhập (tên, code, số lần, thời gian, tìm kiếm) — có " .. #boxes)
  assert(byPlaceholder(gui(), "Nhập tên script...") and byPlaceholder(gui(), "-- Nhập code Lua tại đây...")
    and byPlaceholder(gui(), "🔍 Tìm kiếm script..."), "thiếu ô nhập")
  local labels = { "💻 Nhập Code Tùy Chỉnh", "💾 Danh Sách Script Đã Lưu", "👤 Tên Script",
    "💻 Code (Lua)", "🔁 Cài đặt lặp", "Số lần lặp:", "Thời gian chờ:" }
  for _, t in ipairs(labels) do
    assert(byText(gui(), "TextLabel", t), "thiếu nhãn: " .. t)
  end
end)

-- ---------- tổng kết ----------
say("")
say(string.format("TỔNG KẾT: %d PASS / %d FAIL", PASS, FAIL))
if FAIL > 0 then
  say("Các test lỗi:")
  for _, f in ipairs(FAILS) do say(" - " .. f.name) end
end
TEST_SUMMARY = { pass = PASS, fail = FAIL, fails = FAILS }