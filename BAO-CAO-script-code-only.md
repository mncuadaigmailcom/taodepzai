# script-code-only.js — bản 2 tab (💻 Code + 💾 Code Đã Lưu)

Lấy từ `scriptdelta.js` (8.033 dòng / 783 KB) và **chỉ giữ 2 tab**: nhập code và code đã lưu.
Mọi tab/module khác (Hỗ Trợ, GUI Ngoài, Tạo Tính Năng, Script Hub, Người Chơi, Thiết Lập,
MV, OT, PI, Perf, SV, Loc, Spec, Free, Glow, Coord, embed/park, AntiBan, hub, ESP...) đã bị cắt.

| | Bản gốc `scriptdelta.js` | Bản này `script-code-only.js` |
|---|---|---|
| Dung lượng | 783.355 B | 70.663 B (9,0%) |
| Số dòng | 8.033 | 597 |
| Số tab | 8 | 2 |
| Remote / InvokeServer | 1 `InvokeServer` | 0 |

## Còn lại gì

- Shell giao diện: `New/Corner/Stroke`, `D.*` (paint/shade/tactile), `Hit`, `togBtn`, `gui`/`main`,
  `titleBar`, `tabs`/`tabContent`/`SwitchTab`/`OpenFirstPage`, `D.SyncPageChips`, `ToggleMainFrame`,
  `togBtn`, phím `RightControl`.
- Tab **💻 Code**: tên script, ô code, số lần lặp, thời gian chờ (Giây/Phút), nút ▶ Chạy / ⏹ Dừng /
  💾 Lưu Vào Danh Sách, nhãn trạng thái, nhãn đếm số lần chạy.
- Tab **💾 Code Đã Lưu**: ô tìm kiếm, dòng trạng thái lưu, nút 🔄 Nạp lại, danh sách script
  (mở rộng ▲/▼ xem code, 📋 Sao Chép Code, ▶ Chạy, 🗑 Xóa).
- Lõi thực thi: `S.SanitizeCode`, `S.NormalizeRunnable` (link trần → `loadstring(game:HttpGet(...))()`),
  `S.EnsureCompat` (shim `loadstring/writefile/setclipboard/...`), `ExecOnce`, `RunCode`, `S.CopyToClipboard`,
  `S.Debounce`, `Store` (đọc/ghi `_G.BananaCatHub_SavedData` + `banana_cat_saved.json`).

## Đã bỏ (không còn UI, không còn code)

`supportTab` (Hỗ Trợ/waypoint/POS+SIZE+ROT), tab GUI Ngoài (park/embed), Tạo Tính Năng, Script Hub,
Người Chơi (ESP/Loc), Thiết Lập, `MV`, `OT`, `PI`, `Perf`, `SV`, `S.Loc`, `S.Spec`, `S.Free`, `S.Glow`,
`S.Coord`, `S.SpeedMeter`, `S.ObjTrack`, `S.AnaUi`, `S.AbortRunCapture/BeginRunCapture/EndRunCapture`,
`S.RunHubAction`, `S.SyncHubPanels`, `S.FetchServers`, `S.Move`, `S.DoFixMouse`, AntiBan, 3 công tắc
header (embed/guess/park), `S.Rebuild`.

## Lỗi tìm được khi chạy test (đã sửa)

1. `supportTab` bị đọc trong `S.PagePerf.ShouldRunForSupportTab` sau khi tab bị xoá → nil global.
   → xoá luôn 2 hàm chết `ShouldRunForPlayerTab` / `ShouldRunForSupportTab`.
2. `S.CopyToClipboard` chỉ được định nghĩa trong vùng Script Hub (đã xoá) → nút 📋 trong danh sách sẽ
   crash `attempt to call a nil value`. → chép hàm về trước `RunCode`.
3. `S.DoReload` gọi `S.Rebuild()` (thuộc module Perf đã xoá) → nút 🔄 Nạp lại crash. → bỏ lời gọi đó.
4. `S.hubFavs` được đọc trong `Store.serialize` nhưng chỉ khởi tạo ở vùng hub đã xoá. → thêm vào bảng `S`.
5. `RunCode` gọi `S.ShouldSkipPark` / `S.BeginRunCapture` / `S.EndRunCapture` (đã xoá). → bỏ nhánh park,
   `guis = 0`, `parked = nil`; `S.RunReportText` bỏ nhánh in chữ "GUI Ngoài".
6. `Store.refreshStatus` in `· %d tab` (luôn 0 vì không còn tab tính năng). → bỏ phần đếm tab.
7. `OpenFirstPage` mở tab có LayoutOrder nhỏ nhất → bản gốc mở "Code Đã Lưu". → đổi thứ tự
   `Code = 1`, `Code Đã Lưu = 2` để mở 💻 Code trước.

## Ghi chú còn lại (không lỗi, chỉ là dư)

- `D.Say` ghi vào `D.hubStatus` (đã xoá) → hàm tự thoát sớm, vô hại.
- `S.Coord/S.Loc/S.ObjTrack/S.SpeedMeter/S.AnaUi/S.AbortRunCapture` vẫn được đọc trong nhánh
  `if X then ... end` / `pcall` (nil → bỏ qua).
- `Store.load` vẫn đọc `features/savedSkins/savedObjTracks/waypoints` của file cũ (không mất dữ liệu,
  chỉ không có UI để xem — waypoint UI nằm trong tab Hỗ Trợ đã xoá).
- Không có UI waypoint; `Store.restoreWaypoints` luôn nil.

## Chạy test

```bash
python3 tests/static_check.py   # AST, 2 tab, biến mồ côi, dung lượng
python3 tests/run_tests.py      # 23 test chức năng trong Roblox giả (lupa + tests/roblox_mock.lua)
```

Kết quả hiện tại: **9/9 static PASS, 26/26 functional PASS**.

## Đổi giao diện: nền đen + xám trong suốt (v5.0 NOIR → bản MONO)

Đổi toàn bộ bảng màu sang **trung tính** (R = G = B), chỉ giữ lại màu nhấn vàng của thương hiệu
và các màu chức năng (xanh chạy / đỏ dừng / cam cảnh báo):

| Thành phần | Trước | Sau | Độ trong suốt |
|---|---|---|---|
| Nền menu `main` | (11,12,17) xanh đen | (0,0,0) đen, gradient mép trên (58) → đen | 0.05 |
| `titleBar` | (29,32,43) | (118,118,118) xám | 0.25 |
| `tabBar` | (20,22,30) | (58,58,58) xám | 0.30 |
| `PageHeader` | (29,32,43) | (86,86,86) xám | 0.20 |
| Ô nhập (tên/code/số lần/thời gian/tìm kiếm) | (26,29,38) | (58,58,58) xám | 0.22 |
| Ô code | (28,31,41) | (66,66,66) xám | 0.22 |
| Dòng script trong danh sách | (26,29,38) | (58,58,58) xám | 0.25 |
| Viền / hairline / scrollbar / placeholder | ngả xanh | xám trung tính | — |
| Hoạ tiết nền `CheckeredBG` | vàng (198,141,62) | xám (118,118,118) | 0.955 |
| `D.Edge` (viền sáng) | +0.11/+0.12/+0.16 (ngả xanh) | +0.14/+0.14/+0.14 | — |
| Chữ | ngả xanh nhạt | trắng/xám trung tính | — |

Không mất tính năng nào: 26 test chức năng cũ vẫn PASS, thêm 3 test mới
(E01 nền đen + panel xám trong suốt, E02 không còn màu tối ngả xanh/tím, E03 không mất nút/ô nhập/nhãn nào).

Lỗi test phát hiện trong đợt đổi màu này: mock Roblox viết `ColorSequenceKeypoint.new(value, time)`
sai thứ tự tham số (Roblox thật là `new(time, value)`) → đã sửa trong `tests/roblox_mock.lua`.
CI: `.github/workflows/test-code-only.yml` (GitHub Actions chạy cả 2 bộ test mỗi lần push).
## CI (GitHub Actions) — cần bạn tự thêm file

Tài khoản GitHub App trong sandbox không có quyền ghi file workflow (`403 Resource not accessible by integration`),
nên file `.github/workflows/test-code-only.yml` chưa được đẩy lên. Bạn tạo file này trong repo là CI tự chạy:

```yaml
name: test-code-only

on:
  push:
  pull_request:
  workflow_dispatch:

jobs:
  test:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      - uses: actions/setup-python@v5
        with:
          python-version: "3.12"
      - name: Cài thư viện test
        run: |
          python -m pip install --upgrade pip
          pip install lupa luaparser
      - name: Kiểm tra tĩnh
        run: python3 tests/static_check.py
      - name: Chạy test chức năng (Roblox giả)
        run: python3 tests/run_tests.py
```

Sau khi có file trên, link kết quả test là:
`https://github.com/mncuadaigmailcom/taodepzai/actions/workflows/test-code-only.yml`
