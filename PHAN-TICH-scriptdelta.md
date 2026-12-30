# Phân tích `scriptdelta.js` — hub **taodepzai v5.0 NOIR** (bản "delta")

*Phân tích tĩnh toàn bộ + biên dịch thử thật, trên commit `6cdc693` (nhánh `arena/6d2a1144-taodepzai`), ngày 2026-12-30.*

> `scriptdelta.js` **không phải JavaScript**. Đây là **Luau/Lua** cho executor Roblox — cùng dòng với `script.js`
> trong repo này, nhưng là bản **đầy đủ hơn**: cộng thêm toàn bộ module **Người Chơi / Skin / Ảnh đại diện ảo**
> (`PI`, 78 hàm) và vài hàm phụ ở `S`, `OT`, `MV`, `SV`.

---

## 1. Tóm tắt nhanh

| Hạng mục | Kết luận |
|---|---|
| **Bản chất** | Hub exploit (script gian lận) chạy trên executor Roblox. Tự xưng "taodepzai v5.0 NOIR", tiền thân `BananaCatHub` (dấu vết `_G.BananaCatHub_*` còn nguyên). Không có header chú thích, dòng 1 trống. |
| **Kích thước** | 8.033 dòng · 783.355 byte trên đĩa · 767.280 ký tự UTF-8 · CRLF · không BOM. Trung bình 93,5 ký tự/dòng, dòng dài nhất 550 ký tự (dòng 2609). |
| **Có key system?** | **Không.** Không có `Free_v5_`, không `KiemTraKey`, không HMAC, không đọc IP/mã thiết bị. Cổng key nằm ở `key-system.lua` (tách riêng). Ai có file cũng chạy được. |
| **Có mã hoá / giấu mã?** | **Không.** Mã đọc được hoàn toàn, chỉ bị nén kiểu minify (bỏ khoảng trắng, đổi tên biến ngắn) và bẻ dòng ngẫu nhiên. `string.char` = 0, base64/XOR/`\ddd` escape = 0, không ký tự RTL/zero-width/BOM ẩn. |
| **Mạng** | Chỉ **15 mẫu URL**: 3 URL GitHub raw (Dex Explorer, Infinite Yield, SimpleSpy) + 11 endpoint API công khai của Roblox + 1 link profile `www.roblox.com/users/{id}/profile` (chỉ để copy). **Không** webhook/Discord/Telegram/pastebin/IP-stalker; **không** đọc cookie/token; **không** gửi dữ liệu người dùng đi đâu. |
| **Tính năng** | 8 tab: `Code`, `Code Đã Lưu`, `Script Hub`, `Người Chơi`, `Hỗ Trợ`, `Thiết Lập`, `GUI Ngoài`, `Tạo Tính Năng`. Bao gồm: chạy code lặp/định kỳ, script runner + nhúng GUI, bay/noclip/speed/nhảy vô hạn/nhảy cao/sprint/thảm kính/định vị tốc độ, ESP định vị người + vật (xuyên tường, Highlight, Billboard), spectator/freecam/phát sáng, phân tích vật thể theo tia, tra cứu người chơi + xem 3D + **giả trang phục (Mặc LOCAL)** + nhân vật ảo, **Anti Ban** (hook `Kick` + tự hop server), giảm lag, lưu trữ JSON. |
| **Rủi ro lớn nhất** | **AntiBan** (dòng 2565–2601): `hookfunction(player.Kick, …)` để **nuốt lệnh kick**, theo dõi `LogService/GuiService/PlayerRemoving/TeleportInitFailed/WalkSpeed` để phát hiện "bị nghi", rồi tự `TeleportService` hop sang server khác. Đây là hành vi **né phát hiện**, vi phạm ToS Roblox và là thứ khiến tài khoản bị ban nhanh nhất. |
| **Rủi ro phụ** | Hook `Instance.new` toàn cục (1352) + ghi đè hook nếu executor cho phép; tải + `loadstring` script từ GitHub **không ghim phiên bản** (560–561); tự tạo part trong `workspace` (shield/thảm kính, 1975/2185/2223) và sửa Material/Color/Shadow/Terrain (Perf 2774) → để lại dấu vết; skin spoofing/avatar ảo (7176–7249). |
| **Độ "sạch" dữ liệu** | Tốt: không trộm cookie/token, không exfil, không key, không obfuscation. Rủi ro nằm ở **hành vi trong game**, không ở việc đánh cắp dữ liệu. |
| **Chất lượng mã** | Rất khó bảo trì: 2.360 `function`, 3.224 `local`, ~0 comment (15 chỗ `--` gần hết nằm trong chuỗi), mã 1 dòng dày đặc. Nhưng logic được viết kỹ: `pcall` bọc gần như mọi thứ (1.386 lần), có lớp tương thích executor, VFS dự phòng, dọn GUI/connections cũ khi chạy lại. Có **1 lỗi rõ** (xem §6): `GuiService` dùng mà chưa khai báo. |

---

## 2. Nhận dạng & kiểm chứng

### 2.1 Thống kê

| Chỉ số | Giá trị |
|---|---|
| Dòng | 8.033 (tách theo CRLF; toàn bộ file CRLF, không có LF lẻ) |
| Bytes / chars | 783.355 B / 767.280 ký tự (UTF-8 không BOM) |
| Dòng > 100 / > 200 ký tự | 3.828 / 76 |
| `function` / `local` / `end` | 2.360 / 3.224 / 6.119 |
| Hàm module | `S` 182 · `MV` 143 · `PI` 78 · `OT` 56 · `D` 17 · `Perf` 16 · `SV` 9 · `Store` 8 · `Hit` 2 · `SF` 1 → **512** |
| Hàm cục bộ (`local function`) | 226 |
| Chuỗi literal | 5.919 (2.853 duy nhất) |
| Comment `--` | 15 (đều là chuỗi/`--` trong chuỗi hoặc marker tự sinh, **không có chú thích thật**) |
| Ký tự không ASCII | 9.615 ký tự / 295 loại — chỉ là tiếng Việt + emoji + dấu câu kiểu chữ; **không** ký tự điều khiển ẩn |
| `pcall(` | 1.386 |
| `Instance.new` / `Destroy()` | 40 / 105 |
| `BindToRenderStep` / `RenderStepped` / `Stepped` / `Heartbeat` | 19 / 2 / 11 / 9 |
| `task.` / `tick()` / `typeof` / `getfenv` / `debug.info` | 95 / 31 / 4 / 4 / 2 |

### 2.2 Biên dịch thử (bằng chứng "là Lua thật")

```
python3 - <<'EOF'
from luaparser import ast
tree = ast.parse(open('scriptdelta.js', encoding='utf-8').read())
print("luaparser: PARSE OK", type(tree).__name__)      # → Chunk

import lupa; from lupa import LuaRuntime
L = LuaRuntime(unpack_returned_tuples=True)
f = L.eval("function(s) return load(s) end")
res = f(open('scriptdelta.js', encoding='utf-8').read())
print("lupa load():", "OK (compiled)" if res else "nil")
EOF
```

Kết quả: **luaparser: PARSE OK** và **lupa `load()`: OK (compiled)** — cả file (~783 KB) biên dịch sạch trên Lua 5.4 (tương thích ngữ pháp Lua 5.1; không dùng cú pháp Luau riêng như `continue`, type annotation, `+=`, chuỗi backtick). Các thứ Luau/Roblox chỉ xuất hiện dưới dạng **hàm/thư viện**: `task.*`, `tick()`, `typeof`, `getfenv`, `debug.info`, `Enum.RenderPriority`, `BindToRenderStep`, `Instance`, `CFrame`, `UDim2`… → đúng môi trường Roblox/Luau.

### 2.3 Các dấu hiệu "ngôn ngữ" trong file

- Dùng `task.spawn`, `task.wait`, `task.defer`, `task.delay`, `task.cancel`; `Enum.*`, `UDim2.new`, `Color3.fromRGB`, `TweenInfo.new`, `Font.new`.
- Bind render step: `Fly`, `Carpet`, `BC_NoClip`, `BC_Speed`, `BC_SpeedMeter`, `BC_AnaAim`, `BC_ObjTrack`, `BC_Loc`, `BC_Spec`, `BC_FreeCam`, `BC_Glow`, `BC_Safe`, `BC_AutoGlass`, `BC_GlassFly`, `BC_PlayerFly`, `BC_ObjFly`, `BC_HubList`, `BC_VirtualAvatarSync`.
- Chuỗi UTF-8 tiếng Việt có dấu, không escape; `\r\n` kết dòng.

---

## 3. Bản đồ kiến trúc

### 3.1 Các khối lớn (theo số dòng)

| Dòng | Khối | Việc |
|---|---|---|
| 1–5 | Khởi tạo dịch vụ | `Players`, `TweenService`, `RunService`, `UserInputService`, `HttpService`, `TeleportService`, `player`, `playerGui`, `camera` |
| 6–33 | **Dọn dẹp lần chạy trước** | Huỷ `_G.BananaCatHub_MV` (`StopAll`, `_wd`), `_G.BananaCatHub_Perf`, `_G.BananaCatHub_Connections` (disconnect hết), `_G.BananaCatHub_AntiBanUnhook`, `_G.BananaCatHub_Free`, `_G.BananaCatHub_SpecCam`; xoá GUI cũ (`BananaCatHub_Crosshair`, `BC_FlyHud`, `BC_ObjTrackESP`, `BananaCatHub_AnaAimDot`); xoá part `BC_OT_HL/BB/BOX`; unbind mọi render step; `trackConn()` gom connection (tự lọc khi > 300) |
| 35–130 | UI cơ bản | Bảng màu `C` (theme "OBSIDIAN NOIR"), hàm `New(cls, props, parent)` dựng Instance + font Gothic, `Corner`, `Stroke`, `Tween`, gradient, nút nổi `togBtn` (36×36, góc phải dưới), kéo thả cửa sổ |
| 131–250 | Hệ thống tab | `Hit` (kiểm tra chuột nằm trên hub), `AddTab` (248), `SwitchTab` (217), `MakeTabFrame/MakeTabButton`, `OpenFirstPage`, nút ẩn/hiện, phím `RightControl` |
| 251–282 | Tab `💻 Code` + `💾 Code Đã Lưu` | Ô nhập code, ô tên, ô số lần chạy / giây, nút `▶ Chạy Code`, `⏹ Dừng`, trạng thái, đếm lần chạy |
| 282–381 | **Store** (lưu trữ) + `S` helpers | `banana_cat_saved.json` (v3), load/save/saveSoon, VFS, `SanitizeCode`, `EnsureCompat`, `CompatRequest`, `CompatDrawing`, `HasGlobal/SetGlobal/IsRealExecutorFn`, `__BC_SHIMMED_MAP` |
| 382–426 | Tương thích executor + chạy code | `EnsureCompat` (giả lập hàm thiếu), `NormalizeRunnable` (tự bọc link → `loadstring(game:HttpGet(...))()`), `RunReportText`, `ExecOnce` (419) |
| 426–557 | `RunCode` + tab Code + Code Đã Lưu | Chạy lặp N lần/định kỳ, `Debounce`, `RebuildScripts` (danh sách script đã lưu), tìm kiếm, chạy/sửa/xoá |
| 558–1048 | **Tab `🛠 Hỗ Trợ`** | Script nhanh (Dex/IY/SimpleSpy), `S.Coord` (POS/SIZE/ROT/LOOK/HP/State), `PickByRayScan` (715) + `NearestParts` (870) + `FillObjPanel` (879), Highlight tím, `AnaAim` (dot tâm, 928–975), `SV` = SpeedMeter (1049) |
| 1049–1694 | **GUI embedding** + `🧩 GUI Ngoài` + `➕ Tạo Tính Năng` | `RegisterEmbed`/`SnapSubtree`/`RestoreSnap`/`FitEmbedded`/`FitToTab` (1155–1228), `HookInstanceNew` (1352), `WatchNewGuis` (1367), `EmbedRecorded` (1377), `RescueScan` (1396), `ReembedFeature` (1402), `ParkHost` (1413), `CreateFeatureTab` (1501), `AddTab("GUI Ngoài")` (1413), `AddTab("Tạo Tính Năng")` (1549) |
| 1683–2442 | **Module `MV` = di chuyển** | `S.Move` (1683) → `local MV = S.Move` (1695): noclip (1740), nhảy vô hạn (1757), tốc độ (1771), bay (1785/1818), sprint (1858), nhảy cao (1881), **Safe** (1916–2160), thảm kính (2160–2222), kính cố định (2223–2328), bay tới người/vật (2329–2442) |
| 2443–2617 | Server + **AntiBan** + `ScriptHubList` | `FetchServers` (2443), `ParseServerCode` (2454), `TeleportToServer` (2497), `ResetServer` (2511), `JoinServer` (2520), `HopServer` (2533), `HopLowServer` (2543), `HopEmptyServer` (2554), `AntiBanIsMsg` (2567), `AntiBanHop` (2573), `AntiBanArm` (2585), `RunHubAction` (2618), `ScriptHubList` (2600–2614) |
| 2618–3302 | **Tab `📚 Script Hub`** + `Perf` | Danh sách tiện ích (crosshair, trả GUI, sửa chuột, reload, prune, reset/hop server, lấy JobId, bay, tốc độ, thảm kính, noclip, nhảy, khán giả, phát sáng, bay an toàn), tìm kiếm, ghim; `Perf` (2774): CPU/quality/range (Material/Color/Shadow/fog/Terrain) |
| 3303–4570 | **Tab `👥 Người Chơi`** (phần 1) | `S.Loc` (2514), `S.Spec` (3317), `S.Free` (3586), `S.Glow` (3641), `S.SetCrosshair`/`ToggleCrosshair` (1331/1334), danh sách người chơi trong server (trạng thái ☠️/🪑/🦘/🪂/🏃…), định vị xuyên tường, spectator, freecam, glow |
| 3977–4570 | **Module `OT` = ObjTrack** | `local OT = S.ObjTrack` (3977): định vị vật theo tên/path (ESP vật: Highlight/Box/Billboard/nhãn toạ độ, bỏ qua người chơi, lưu/ghi ghim nhiều mục, chuyển "vật trong server", bay tới vật) — 56 hàm |
| 4571–7866 | **Module `PI` = PlayerInfo / Skin** | `PI` (4571): tra cứu hồ sơ, presence, bạn bè, ảnh đại diện, server của người chơi, xem 3D, phân loại skin, Mặc LOCAL, Avatar ảo, lưu/tự mặc skin (78 hàm) |
| 7867–8033 | **Tab `⚙️ Thiết Lập`** + kết thúc | Trạng thái lưu trữ (đĩa thật/RAM), Lưu ngay/Đọc lại, Xuất/Import clipboard, Môi trường executor (danh sách hàm còn thiếu), Vùng nguy hiểm (xoá sạch dữ liệu); cuối file: dọn tab, kéo `togBtn`, `print` thông báo khởi động |

### 3.2 Bảng module

| Module | Dòng bắt đầu | Số hàm | Vai trò |
|---|---|---|---|
| `D` | ~88 | 17 | Vẽ/họa UI: `Say`, `Paint`, `Grad`, `Glow`, `SetBg`, `CardBtn`, `HoverText`… |
| `S` | 130+ | 182 | Lõi: `PagePerf` (giảm tải theo tab), `SanitizeCode`, `NormalizeRunnable`, `RunReportText`, `Coord`, `Ana*` (phân tích vật thể), `Embed*`/`Park*`/`Hook*`, `FetchServers`/`Teleport*`/`Hop*`, `AntiBan*`, `Spec`, `Free`, `Glow`, `Loc`, `Rebuild` |
| `MV` | 1695 | 143 | Di chuyển: `fly`, `noclip`, `speed`, `infJump`, `highJump`, `sprint`, `Safe`, `Carpet`, `Glass`, `FlyToPlayer`, `FlyToObject` |
| `OT` | 3977 | 56 | Định vị vật thể theo tên (ESP vật) + lưu/ghi ghim mục |
| `PI` | 4571 | 78 | Hồ sơ người chơi, server, 3D viewer, skin, avatar ảo, lưu skin |
| `Perf` | 2774 | 16 | Giảm lag: CPU (material/shadow/hiệu ứng), chất lượng (material/màu), tầm nhìn (fog/atmosphere) |
| `SV` (`S.SpeedMeter`) | 1049 | 9 | Đo tốc độ thật (studs/s) so với WalkSpeed mặc định của game |
| `Store` | 286 | 8 | `banana_cat_saved.json` v3 + VFS |
| `Hit` | 134 | 2 | Hit-test chuột trên hub |
| `SF` | 1916 | 1 | `MV.Safe` (bay an toàn + khiên + tự né) |

### 3.3 Tám tab

| Thứ tự | Tab | Dòng | Nội dung chính |
|---|---|---|---|
| 1 | `💾 Code Đã Lưu` | 251 | Danh sách script đã lưu, tìm kiếm, chạy/sửa/xoá, ghim |
| 2 | `💻 Code` | 251 | Chạy code tùy ý, lặp N lần / định kỳ (giây/phút), dừng, báo cáo |
| 3 | `📚 Script Hub` | 2715 | Tiện ích nhanh (crosshair, trả GUI, sửa chuột, reload, dọn host, reset/hop server, lấy JobId, bay, tốc độ, thảm kính, noclip, nhảy vô hạn/cao, khán giả, phát sáng, bay an toàn) + Anti Ban |
| 4 | `👥 Người Chơi` | 3303 | Tra cứu hồ sơ/3D/skin, định vị xuyên tường, spectator, freecam, glow, định vị vật (OT), bay tới người/vật |
| 5 | `🛠 Hỗ Trợ` | 558 | Script nhanh (Dex/IY/SimpleSpy), phân tích vật thể, toạ độ, highlight tím, ngắm tâm, định vị tốc độ |
| 6 | `⚙️ Thiết Lập` | 7867 | Lưu trữ, xuất/nhập clipboard, môi trường executor, xoá dữ liệu |
| 7 | `➕ Tạo Tính Năng` | 1549 | Tạo tab chứa script (tên + icon + code), tự lưu, nhúng GUI, mẫu code cho AI, "cứu GUI" |
| 99 | `🧩 GUI Ngoài` | 1413 | Nơi chứa GUI của script đã chạy mà được "mượn" vào menu; trả về game |

---

## 4. Tính năng chi tiết

### 4.1 Tab `💻 Code` — chạy code

- `RunCode(code, name, ind, times, delay, noPark)` (dòng 426): bọc `SanitizeCode` → `NormalizeRunnable` → `ExecOnce` → `loadstring` (hoặc `load`) → chạy; hỗ trợ chạy lặp `times` lần, giãn `delay` giây/phút, hủy giữa chừng (`Cancel()`), cập nhật báo cáo (`S.RunReportText`, 414).
- `SanitizeCode` (274): lọc BOM `\239\187\191`, zero-width `\226\128\139`, bidi `\226\128\142/143`; xoá đoạn `-- ===== AUTO-GENERATED SIZE WRAPPER` cũ.
- `NormalizeRunnable` (407): nếu người dùng dán **link trần** `https://…` → tự bọc `loadstring(game:HttpGet("<url>"))()`; nếu dán `game:HttpGet(...)` trần → bọc `loadstring(...)()`; nếu `loadstring(...)` thiếu `()` → thêm `()`. **Đây là điểm rủi ro**: một link bất kỳ dán vào là được tải và chạy.
- `ExecOnce` (419) → `RunReportText` (414): in kết quả, số lần chạy/lỗi, số GUI đã nhúng, ghi chú compat.
- Nút `▶ Chạy Code`, `⏹ Dừng`, ô "Tổng số lần đã chạy".

### 4.2 Tab `💾 Code Đã Lưu`

- `Store` (286): `SAVE_FILE = "banana_cat_saved.json"`, `SAVE_VERSION = 3`, lưu trong **workspace của executor** (sống qua rejoin).
- Dữ liệu: `scripts` (tên + code), `waypoints` (tên + pos), `featureTabs` (tên/icon/code), `savedObjTracks` (mục định vị vật), `savedSkins`/`autoUseSkin` (skin), cờ cài đặt.
- Fallback **VFS** (`S.VRead/VWrite/VAppend/VExists/VDel/VList`, 365–369) khi executor thiếu `writefile`/`readfile` — chế độ `memory`, cảnh báo "REJOIN LÀ MẤT".
- `Store.canWrite()` (298) phát hiện executor đã bù hàm giả (`S.Shimmed`).

### 4.3 Tab `📚 Script Hub`

`S.ScriptHubList` (2600–2614) — danh sách tiện ích, chia nhóm `Tiện ích / Server / Di chuyển`:

- Tiện ích: 🎯 Niêm tâm (crosshair), 🧩 Trả GUI về màn hình, 🖱 Sửa kẹt chuột, 🔄 Nạp lại hub từ đĩa, 🧹 Dọn host nhúng rác.
- Server: 🔄 Reset Server, 🔀 Hop Server, 👥 Hop Server Ít Người, 🌙 Hop Server Siêu Vắng (≤3), 🔐 Anti Ban, 🌐 Lấy mã server (JobId).
- Di chuyển: 🚀 Bay theo camera, 💨 Tốc độ theo camera, 🪩 Thảm kính bám chân, 🧱 Xuyên Tường, 🦘 Nhảy Vô Hạn, 🦘 Nhảy Cao, 🎥 Khán giả, ✨ Phát Sáng, 🛡 Bay An Toàn.

Kèm ô tìm kiếm, lọc nhóm, ghim `⭐`, và bảng "Anti Ban" riêng (`S.SyncAntiBanPanel`, 3056).

### 4.4 Tab `👥 Người Chơi` — tra cứu + skin + định vị

**A. Hồ sơ người chơi (`PI`, 4571):**

- `PI.Http` (4595): gọi API qua hàm request thật của executor (`request`, `http_request`, `syn.request`, `http.request`, `fluxus.request`, `getgenv()/getfenv()`) rồi fallback `HttpService:RequestAsync` → `game:HttpGet` → `game:HttpPost`. Không gắn header auth/cookie.
- `PI.ResolveUser` (4621): tên → UserId qua `Players:GetPlayers()` (chính xác), `GetFriendsOnline`, `POST https://users.roblox.com/v1/usernames/users`, `GetUserIdFromNameAsync`, cuối cùng là tìm gần đúng theo tên/DisplayName trong server.
- `PI.FetchProfile` (4656): `GET https://users.roblox.com/v1/users/{id}` — tên, DisplayName, ngày tạo, mô tả, đã xác minh/bị cấm.
- `PI.FetchPresence` (4669): `POST https://presence.roblox.com/v1/presence/users` — Offline/Online/Trong game/Studio + PlaceId/JobId.
- `PI.FetchPlayerFriends` (4808): `GET https://friends.roblox.com/v1/users/{id}/friends` (lấy 200 bạn, có thể lấy tiếp qua cursor).
- `PI.FetchThumb`/`FetchHeadshotUrl`/`FetchTargetHeadshotKeys`: `GET/POST thumbnails.roblox.com/v1/users/avatar…`, `/v1/batch`.
- `PI.GetUniversePlaces` (4753): `GET https://apis.roblox.com/universes/v1/places/{universeId}/places`, `GET https://games.roblox.com/v1/games?universeIds=…`, `GET https://develop.roblox.com/v1/universes/{id}`.
- `PI.FindPlayerServerByTokens` (4882) / `JoinPlayerServer` (5198): quét server công khai của game để tìm JobId của người chơi (dùng `S.FetchServers` → `games.roblox.com/v1/games/{placeId}/servers/Public`), rồi `TeleportService:TeleportToPlaceInstance` (2465–2466).
- `PI.Lookup` (5290), `PI.FetchDesc` (5280), `PI.ViewerBuild` (6095): bảng 3D xoay/zoom/drag để xem nhân vật.
- `PI.ClassifyCharacterSkin` (6474), `EnsureSkinItems`, `ParseSkinItems/ParseAccessories`: phân loại skin theo nhóm (Mũ, Tóc, Kính/Mặt, Cổ, Ngực, Lưng, Eo, Áo 3D, Quần 3D, Giày, Váy, Thân/Tay/Chân, Da, Dáng, Hoạt ảnh) — dữ liệu lấy từ `GetHumanoidDescriptionFromUserId` (5 lần) + API thumbnails.

**B. Skin spoofing / avatar ảo (điểm nhạy cảm):**

- `PI.SaveOriginalState`, `PI.SaveVisuals`, `PI.ApplyVisuals`, `PI.CleanupVisuals`: lưu/khôi phục trạng thái nhân vật gốc để "trả skin".
- `PI.ApplyLocalToChar` (7176) → `PI.CopyOutfit` → `PI.ApplyLocal` (7222): **mặc trang phục của người khác lên nhân vật của mình ở phía client** (dựng model nguồn bằng `Players:CreateHumanoidModelFromDescription`, sao chép `Accessory`/`Shirt`/`Pants`/`BodyColors`/`Mesh`, hoặc `Humanoid:ApplyDescription(desc)`). Gọi là "👕 Mặc LOCAL"; có `EnsureCharacterVisible` để ép nhân vật hiện lại nếu bị ẩn.
- `PI.SpawnVirtualAvatar` (7249): dựng **nhân vật ảo** từ dữ liệu người chơi khác và đặt cạnh mình trong map (cục bộ) — "👥 Đặt Nhân Vật Ảo Ra Map", kèm `StartVirtualAvatarSync`/`SyncSkinFakePose` để đồng bộ tư thế giả; `ClearVirtualAvatar`, `ResetSkin` để xoá.
- `PI.ServerOutfitAction` (7244): gọi `ReplicatedStorage.BC_OutfitRequest:InvokeServer(action, uid)` — **cần người dùng tự cài `OutfitServer.server.lua` (không có trong repo)** mới đổi skin phía server; mặc định chỉ là LOCAL.
- `PI.SaveSkin` (5925) / `PersistSkins` (5917) / `SaveSkinForAutoUse` / `AutoApplySavedUseSkin` (5979): lưu skin (kèm danh sách món đã xoá) vào `banana_cat_saved.json`, tự mặc khi khởi động script ("⚡ Lưu Skin Dùng").
- Lưu ý: `PI.GetCharacterAndHumanoid`, `CloneLiveCharacter`, `GetVisualSubRigs`, `AttachAccessoryClient` — kỹ thuật nhân bản nhân vật client; không dùng remote nào cho việc này.

**C. Định vị / ESP (`OT`, `S.Loc`, `S.Spec`, `S.Free`, `S.Glow`):**

- `OT` (3977): ESP **vật thể theo tên/path** — `OT.Make` (4155), `OT.Step` (4261), `ScanBegin` (4217), `ScanHit/ScanSlice/ScanFinish`, `RefreshPaths`, `Candidate`, `Nearest`; vẽ bằng `Highlight`, `SelectionBox`, `BillboardGui` (5 lần), hộp bao, nhãn toạ độ, bỏ qua người chơi, giới hạn khoảng cách, đổi màu, lưu nhiều mục (`OT.Save` 4075, `UseSaved`, `UseAllSaved`, `RemoveSaved`, `SyncStore`), chuyển "Vật Trong SV" ↔ "Đã Lưu".
- `S.Loc` (2514): định vị người chơi xuyên tường (Highlight/Box/nhãn) + "Định vị lẻ" (chỉ một người) + "Tắt ĐV".
- `S.Spec` (3317): **spectator** — camera bám theo người khác (`CameraType = Scriptable`, `BC_Spec`), tự chuyển khi người xem thoát, nút ảo.
- `S.Free` (3586): **freecam** — camera bay tự do (WASD + Space/Shift), nhân vật đứng yên; có HUD.
- `S.Glow` (3641): phát sáng **nhân vật của mình** — `Highlight` `BC_GlowHL` (DepthMode `AlwaysOnTop` khi "xuyên tường", `Occluded` khi không) + `PointLight` `BC_GlowLight` (đèn thật, Shadows=false) gắn vào `HumanoidRootPart`; đổi màu, rộng/sáng, tắt đèn.
- `S.SetCrosshair`/`ToggleCrosshair` (1331/1334): niêm tâm giữa màn hình (`BananaCatHub_Crosshair`).
- `S.AnaAim*` (928–975): **không phải aimbot** — chỉ là dot đỏ giữa màn hình + nút "Phân tích tâm" gọi `PickObjectAt` ở giữa màn hình. Không có `mousemoverel`, không tự bắn, không tự ngắm.

### 4.5 Tab `🛠 Hỗ Trợ`

- **Script nhanh** (560–561): 3 nút chạy `loadstring(game:HttpGet(...))()` cho:
  - `https://raw.githubusercontent.com/infyiff/backup/main/dex.lua` (Dex Explorer)
  - `https://raw.githubusercontent.com/EdgeIY/infiniteyield/master/source` (Infinite Yield)
  - `https://raw.githubusercontent.com/78n/SimpleSpy/main/SimpleSpyBeta.lua` (SimpleSpy v3)
- **Phân tích vật thể** (`S.PickByRayScan`, 715): chiếu tia từ camera; dựng `OverlapParams` + `workspace:GetPartBoundsInBox` (hộp dài 10000 studs, rộng 12) để lấy mọi part trên tia; với part **không raycast được** (`CanQuery=false`, `nonQueryableHits`) thì tự tính giao tia–hộp (ray-box) để vẫn nhận diện được → **nhìn xuyên vật cản để biết vật gì đứng sau**; có `S.GuiBlockAt` (bỏ qua GUI game/HUD), `S.NearestParts` (870), `S.FillObjPanel` (879) hiển thị tên/path/tọa độ/kích thước/màu/material, `Highlight` tím (`BananaCatHub_Highlight`), nút `🧹 Xóa KQ`, `💜 Highlight Tím`.
- **Toạ độ** (`S.Coord`, 655): POS/SIZE/ROT/LOOK/HP/State cập nhật 0,15 s/lần, có raycast xuống đất (`GetGroundPosition`) để hiện toạ độ chân.
- **Định vị tốc độ** (`SV`, 1049): đo studs/s thật so với WalkSpeed, mặc định game, cao nhất; gắn render step `BC_SpeedMeter`.
- **Ngắm tâm** (`AnaAim`): dot + nút phân tích tâm màn hình.

### 4.6 Tab `🧩 GUI Ngoài` + `➕ Tạo Tính Năng` (cơ chế "nhúng GUI")

Đây là phần kỹ thuật phức tạp nhất và cũng rủi ro nhất về mặt UI:

- `S.HookInstanceNew` (1352): hook `Instance.new` (ghi đè trực tiếp, hoặc `hookfunction(Instance.new, recorder)`) để **bắt mọi `ScreenGui` mới được tạo**; thử nghiệm bằng cách tạo 1 `ScreenGui` mồi rồi xoá; nếu không hook được thì ghi nhận `hooked=false`.
- `S.WatchNewGuis` (1367): nghe `ChildAdded` trên `PlayerGui`, `gethui()`/`targetGui`, `CoreGui` để bắt GUI mới (chế độ "watcher").
- `S.IsEmbeddable` (1344): lọc GUI — loại GUI của chính hub, GUI trùng tên `ExMenu`, GUI của game/hệ thống (theo heuristic), GUI là overlay `BCHub_External`.
- `S.EmbedGui` (1305) + `SnapSubtree/RestoreSnap/FitEmbedded/FitToTab`: **reparen** GUI của script vào `ScriptHost` trong tab, đo kích thước, tự co giãn (`AUTO-GENERATED FIT WRAPPER`), lưu ảnh chụp cấu trúc để trả về.
- `S.EmbedRecorded` (1377): chấm điểm tin cậy (`certain` = đúng coroutine chạy hub, `duringRun`, `age`), chỉ nhúng GUI "chắc chắn" hoặc "trong lúc chạy" (tuỳ chế độ `strict/run/any/all`), có cờ "🕵 Đoán GUI trễ" — **có thể nhầm GUI của game** (chính UI cảnh báo điều này).
- `S.RescueScan` (1396) / `S.ReembedFeature` (1402): quét `PlayerGui`/`CoreGui` cứu GUI còn sót, nhúng lại khi mở tab.
- `S.ParkHost` (1413) + tab `🧩 GUI Ngoài`: nơi chứa GUI đã trả về, mỗi GUI có nút `↩ Trả về game` (giữ nguyên, không `Destroy`).
- `➕ Tạo Tính Năng` (1549): người dùng dán **một script hoàn chỉnh hoặc link raw** → tạo tab riêng có tên/icon, lưu tự động vào Store, chạy bằng `▶ Chạy Script`; GUI của script được nhúng vào tab; có nút `📋 Copy Code Mẫu Cho AI` (mẫu khung + niêm tâm), `🔁 Cứu GUI`, `🧹 Dọn host nhúng rác`.

### 4.7 Module `MV` — di chuyển (client-side physics)

| Tính năng | Dòng | Cơ chế |
|---|---|---|
| 🧱 Xuyên Tường | 1740 (`SetNoclip`), 1710–1739 | Đặt `CanCollide=false` cho mọi part của nhân vật (kể cả part mới thêm qua `DescendantAdded`), ghi nhớ giá trị gốc để trả lại; `_NcAssist` (1713) nếu bị kẹt thì **tự dịch `CFrame`** theo hướng di chuyển (nhảy qua vật cản); bind `RunService.Stepped` + `BC_NoClip` |
| 🦘 Nhảy Vô Hạn | 1752–1770 | Bắt `JumpRequest` + `Space/ButtonA`, `Humanoid:ChangeState(Jumping)` + `h.Jump=true`, 0,08 s sau đặt `AssemblyLinearVelocity.Y` = tốc độ nhảy nếu chưa lên; `_JumpGuard` ép `JumpPower`/`JumpHeight`; bind theo render step |
| 💨 Tốc độ | 1771–1784 | `h.WalkSpeed = MV.WantSpeed()` (hoặc × tốc độ mặc định nếu chế độ `x`); `_baseWS` ghi nhớ tốc độ game; tự học lại nếu game đổi tốc độ |
| 🚀 Bay theo camera | 1787–1845 | `_EnsureFly` (1787) gắn `BodyVelocity` `BC_FlyVel` + `BodyGyro` `BC_FlyGyro` vào `HumanoidRootPart`, thêm `Part` `BC_FlyFloor` trong `workspace`, đặt `PlatformStand`/`AutoRotate`; bind `Fly` ở `RenderPriority.Camera+1`; hướng theo `cam.CFrame` (WASD/Space/Shift + joystick ảo), `FlyVelocity` (1805) chuẩn hoá vector; tốc độ 1–2000; HUD `BC_FlyHud`; `StopAll` dọn sạch |
| 👟 Sprint | 1858–1880 | `WalkSpeed` nhân hệ số (kiểu `x`), tự khôi phục |
| 🦘 Nhảy Cao | 1871–1915 | `JumpPower`/`JumpHeight` theo số nhập (1–500), trả về game khi tắt |
| 🛡 Bay An Toàn | 1916–2160 (`SF = MV.Safe`) | Tự bay + né: quét xung quanh `MV.Safe.Scan` (1940) tìm vật/người lao tới, `Repel`/`rep` vector đẩy, `BodyVelocity`+`BodyGyro` (`_EnsureBV`), **4 part khiên trong suốt** `BC_Shield1..4` trong `workspace` (`BuildShield`, 1975), tự bật noclip khi bị đẩy, bay vòng tròn, joystick ảo `BC_SafeHud`; sống qua respawn; `Set` 2034, `Step` 2002 |
| 🪩 Thảm kính bám chân | 2160–2222 | Tạo `Part` `BC_GlassCarpet_Follow` trong `workspace` (Anchored, CanCollide, Glass, Transparency 0.42), bind `Carpet` theo nhân vật; chỉnh rộng/dài/dày/khe hở; `SelectionBox` viền |
| 🧱 Tấm kính cố định | 2223–2328 | `PlaceGlass`/`_CreateGlassAt`: tạo tối đa 250 part `BC_GlassCarpet_%03d` trong `workspace` (có Attribute `BananaCatGlass`), tự đặt khi đi (`SetAutoGlass`, 2241, bind `BC_AutoGlass`), liệt kê/xoá/bay tới từng tấm (`FlyToGlass`, `NearestGlassIndex`) |
| 🚀 Bay tới người chơi | 2329–2372 | `FlyToPlayer(p)`: BodyVelocity + `LinearVelocity`, tốc độ 0–500 (0=auto), dừng khi tới gần, HUD |
| 🚀 Bay tới vật | 2373–2442 | `FlyToObject(target)`: theo `Instance`/part, tự dừng nếu vật biến mất |

Tất cả là **client-side**: không `FireServer`/`InvokeServer` cho di chuyển (chính UI ghi "Không FireServer"); cơ chế là sửa thuộc tính nhân vật + `CFrame`/vận tốc + part cục bộ.

### 4.8 Server: `S.FetchServers` → Hop / Reset / Join

- `S.FetchServers` (2443): `GET https://games.roblox.com/v1/games/{placeId}/servers/Public?sortOrder=Asc|Desc&limit=100&cursor=…` → danh sách server công khai (trang 100, có `nextPageCursor`).
- `S.HopServer` (2533): lấy 3 trang, lọc server khác JobId hiện tại, chọn ngẫu nhiên; `S.HopLowServer` (2543): quét tối đa **8 trang/800 server** tìm server ít người nhất; `S.HopEmptyServer` (2554): tìm server ≤3 người; `S.JoinServer` (2520): theo JobId/tên người chơi/`PlaceId:JobId`/UUID; `S.ResetServer` (2511): vào lại đúng server cũ; `S.TeleportToServer` (2497) / `S.RawTeleportAttempt` (2463): `TeleportService:TeleportToPlaceInstance(placeId, jobId)` hoặc `Teleport(placeId)`; có hàng đợi tự động thử lại `StartAutoJoinQueue` (2469), xử lý `TeleportInitFailed`.
- `S.ParseServerCode` (2454): nhận diện `PlaceId:JobId`, UUID, token, `PlaceId=…`.

### 4.9 Anti Ban (dòng 2567–2616) — ⚠ điểm rủi ro nhất

- `S.AntiBan` (dòng 2565): `on` (mặc định theo `_G.BananaCatHub_AntiBan`), `cooldown = 10`, `hops`, `busy`, `armed`, `snaps`.
- `S.AntiBanIsMsg` (2567): so khớp chuỗi cảnh báo (không phân biệt hoa thường): `"you have been banned"`, `"you have been kicked"`, `"banned from this"`, `"kicked from this"`, `"exploit detected"`, `"cheat detected"`, `"cheats detected"`, `"anti-cheat"`, `"anticheat"`, `"kicked by"`, `"banned by"`, `"you are banned"`, `"account banned"`, `"game banned"`, `"server banned"`, `"client kicked"`.
- `S.AntiBanArm` (2585) khi BẬT:
  1. `old = hookfunction(player.Kick, function(...) if a.on then S.AntiBanHop("kick") return end ... end)` (2588–2590) → **nuốt lệnh kick của server** khi Anti Ban bật.
  2. `Players.PlayerRemoving` — nếu chính mình bị remove (không phải do chủ động teleport) → hop.
  3. `GuiService.ErrorMessageChanged` — nếu thông báo lỗi khớp danh sách trên → hop.
  4. `TeleportService.TeleportInitFailed` — đợi 1,2 s → hop.
  5. `LogService.MessageOut` — nếu log khớp danh sách → hop.
  6. `Humanoid:GetPropertyChangedSignal("WalkSpeed")` (`watchHum`, 2598) — nếu đang bật fly/noclip/sprint/infJump/highJump/Safe và **WalkSpeed bị đổi 3 lần trong 4 giây** → coi như "bị reset để bắt gian" → hop.
- `S.AntiBanHop` (2573): giới hạn cooldown 10 s; gọi `S.HopServer()`; nếu không lấy được danh sách server → `TeleportService:Teleport(game.PlaceId, player)` (rời PlaceId, không reset đúng server cũ); cập nhật `_G.BananaCatHub_AntiBan = true`.
- `S.AntiBanDisarm` (2578): unhook `player.Kick`, disconnect mọi connection.
- UI: bảng "🔐 ANTI BAN — tự hop server khác khi bị nghi / định ban" (`S.SyncAntiBanPanel`, 3056).

### 4.10 `Perf` — giảm lag / đổi đồ họa (2774)

- 3 chế độ: `cpu` (🧠 CPU), `quality` (🎨 Giảm lag nhẹ), `range` (🌫 Giảm tầm nhìn, 5–1000 m, 1 m ≈ 3,57 studs).
- `Perf.ApplyInstance` (2810): duyệt `workspace` theo lô (yield mỗi N instance, token chống chạy chồng): `cpu` → `Material=Plastic`, `Reflectance=0`, `CastShadow=false`, `RenderFidelity=Performance` cho MeshPart, tắt hiệu ứng (`PostEffect`, `ParticleEmitter`, `Trail`, `Beam`, `Fire`, `Smoke`, `Sparkles`, `Light`); `quality` → `Material=Plastic` + trộn màu với màu nhạt (22%); bỏ qua nhân vật người chơi (`instance:IsDescendantOf(player.Character)`).
- `Perf.UpdateGlobals` (2834): `Lighting.GlobalShadows=false` (cpu), `Terrain.Decoration/WaterWaveSize/WaterWaveSpeed=0` (cpu), fog (`FogStart/FogEnd`) hoặc tăng `Atmosphere.Density` (range).
- `Perf.Saved` (weak table) lưu giá trị gốc để `RestoreProperty/RestoreInstance/RestoreAll` (2800–2806); `QueueScan` (2859) huỷ worker cũ bằng token; `SyncPanel` (2838); FPS `HubPerfFPS`.
- Rủi ro: thay đổi **toàn workspace** (dù cục bộ) có thể bị server/game khác phát hiện hoặc làm hỏng hiển thị của game.

### 4.11 Lưu trữ & tương thích

- `Store` (286): `SAVE_VERSION = 3`; `Store.serialize/save/saveSoon/load` (302–345); `Store.write` → `pcall(writefile, "banana_cat_saved.json", json)`; nếu không ghi được → chế độ `memory` + `_G.BananaCatHub_SavedData`; `Store.load` đọc file, kiểm tra JSON, lọc dữ liệu hỏng.
- `EnsureCompat` (382): nếu executor thiếu hàm, **tự bịa hàm** rồi `rawset(_G, …)`: `loadstring` (qua `load`), `getgenv/getrenv` (→ `_G`), `identifyexecutor` → `"taodepzai v5.0 NOIR-Compat", "4.7"`, `getexecutorname`, `getscript/getcallingscript`, `checkcaller`, `isourclosure`, `is_synapse_function`, `setclipboard/toclipboard/set_clipboard` (ghi vào `S.clipboardTxt`), `readfile/writefile/appendfile/isfile/delfile/listfiles/makefolder/isfolder/delfolder` (→ VFS), `getcustomasset/getsynasset`, `request/http_request/http/HttpRequest` (→ `CompatRequest`), `hookfunction` (trả nguyên hàm mới), `hookmetamethod`, `getrawmetatable/setrawmetatable/setreadonly/isreadonly`, `newcclosure`, `getnamecallmethod/setnamecallmethod`, `getconnections`, `fireclickdetector/firetouchinterest/fireproximityprompt`, `gethui` (→ `targetGui`), `Drawing` (→ `CompatDrawing`), `setfpscap/getfpscap`, `iswindowactive`, `queue_on_teleport`.
- `S.SetGlobal` (362) + `S.HasGlobal` (357) + `S.IsRealExecutorFn` (355): chỉ ghi khi chưa có hàm thật; đánh dấu `_G.__BC_SHIMMED_MAP[fn] = true`; khởi động **dò và xoá shim cũ** của lần chạy trước bằng `debug.info(fn, "s")` (nếu nguồn là Lua `[C]`/không phải `[C]` thì coi là giả) — tránh nhầm hàm giả với hàm thật của executor.
- `S.CompatRequest` (370): HTTP qua `HttpService:RequestAsync` → `game:HttpPost` → `game:HttpGet`.
- `S.CompatDrawing` (378): lớp `Drawing` giả (chỉ để không lỗi; `Visible=false`).
- `Hit` (134): `Hit.inObject`, `Hit.onHub` (kiểm tra chuột có nằm trên hub/aim overlay không).

---

## 5. Bảo mật: dữ liệu & mạng

### 5.1 Toàn bộ endpoint trong file (15 mẫu, đã đối chiếu từng chuỗi)

| Dòng | Endpoint | Phương thức | Mục đích |
|---|---|---|---|
| 560 | `https://raw.githubusercontent.com/infyiff/backup/main/dex.lua` | GET | Dex Explorer (script người dùng bấm chạy) |
| 561 | `https://raw.githubusercontent.com/EdgeIY/infiniteyield/master/source` | GET | Infinite Yield |
| 561 | `https://raw.githubusercontent.com/78n/SimpleSpy/main/SimpleSpyBeta.lua` | GET | SimpleSpy v3 |
| 2444 | `https://games.roblox.com/v1/games/{placeId}/servers/Public?...` | GET | Danh sách server công khai (hop/reset/join) |
| 4642 | `https://users.roblox.com/v1/usernames/users` | POST | Tên → UserId |
| 4656 | `https://users.roblox.com/v1/users/{id}` | GET | Hồ sơ |
| 4671/5101 | `https://presence.roblox.com/v1/presence/users` | POST | Trạng thái online/game |
| 4714/4728 | `https://thumbnails.roblox.com/v1/users/avatar-headshot?userIds=…` | GET | Avatar |
| 4717/5005/5151 | `https://thumbnails.roblox.com/v1/batch` | POST | Avatar batch |
| 4777 | `https://apis.roblox.com/universes/v1/places/{id}` | GET | Places của universe |
| 4781 | `https://games.roblox.com/v1/games?universeIds=…` | GET | Game root place |
| 4784 | `https://develop.roblox.com/v1/universes/{id}` | GET | Tên universe |
| 4808 | `https://friends.roblox.com/v1/users/{id}/friends` | GET | Danh sách bạn bè |
| 5286 | `https://thumbnails.roblox.com/v1/users/avatar?userIds=…` | GET | Avatar đầy đủ |
| 7482 | `https://www.roblox.com/users/{id}/profile` | (chỉ copy link) | Nút copy link profile |

Không có domain lạ nào khác (đã quét regex domain trên toàn file: chỉ `*.roblox.com`, `raw.githubusercontent.com`, và `debug.info` do khớp nhầm). Không có `webhook`, `discord`, `telegram`, `ngrok`, `pastebin`, `bit.ly`, `t.me`, `gofile`, `mediafire`, `dropbox`, `token`, `cookie`, `Authorization`, `Bearer` nào.

### 5.2 Hành vi nhạy cảm (bảng rủi ro)

| # | Hành vi | Dòng | Mức | Tác động |
|---|---|---|---|---|
| 1 | **Hook `player.Kick`** để chặn bị kick | 2588–2590 | 🔴 Cao | Né kiểm soát của server; server/game có thể coi là can thiệp client; vi phạm ToS; dễ bị ban tài khoản |
| 2 | **Tự động hop server** khi thấy dấu hiệu bị nghi (kick/ban/đổi tốc độ) | 2573–2616 | 🔴 Cao | `TeleportService` liên tục, quét hàng trăm server → spam dịch vụ Roblox, lộ hành vi |
| 3 | **Hook `Instance.new`** toàn cục + ghi đè nếu executor cho phép | 1352–1366 | 🟠 Trung bình–cao | Ảnh hưởng mọi script khác (cùng game) tạo `ScreenGui`; có thể bị executor chặn/báo; nếu hook lỗi có thể phá UI game |
| 4 | **Nhúng GUI của script khác** (heuristic "đoán GUI trễ") | 1377–1408, 1549–1694 | 🟠 Trung bình | Có thể "bắt nhầm" GUI của game vào tab, làm game khó chơi; reparen GUI làm thay đổi hành vi UI |
| 5 | **Chạy code tải từ mạng** (`loadstring(game:HttpGet(...))`) | 407, 419–426, 560–561 | 🟠 Trung bình | Script bên thứ ba (Dex/IY/SimpleSpy) không ghim phiên bản; ai kiểm soát được URL đó có thể chạy code tuỳ ý trong game |
| 6 | **Tự tạo part trong `workspace`** (khiên, thảm kính, kính cố định) | 1975, 2185, 2223 | 🟠 Trung bình | Dù cục bộ, part mới trong workspace có thể bị game khác/server phát hiện (hoặc người khác thấy nếu server cho phép); ảnh hưởng vật lý |
| 7 | **Sửa Material/Color/Shadow/Terrain** toàn workspace | 2810–2834 | 🟠 Trung bình | Thay đổi hiển thị game; khôi phục khi tắt nhưng dễ lỗi nếu game reload |
| 8 | **Skin spoofing / Avatar ảo** (`ApplyDescription`, `CreateHumanoidModelFromDescription`) | 5703, 6337, 6366, 7176–7249 | 🟠 Trung bình | Giả trang phục người khác; có thể bị game phát hiện nếu game kiểm tra nhân vật; avatar ảo cạnh người chơi dễ bị report |
| 9 | **Quét 800 server công khai** + `TeleportToPlaceInstance` | 2443, 2520–2565 | 🟠 Trung bình | Tốn request, có thể bị rate-limit; join server người khác không xin phép |
| 10 | **Lưu trữ JSON trong workspace executor** | 286–345 | 🟡 Thấp | Chứa script/tên người chơi/skin người dùng; nếu dùng chung máy có thể lộ |
| 11 | **Giả lập hàm executor** (`identifyexecutor` = "taodepzai v5.0 NOIR-Compat", `setclipboard` → biến nhớ, `hookfunction` no-op) | 382–405 | 🟡 Thấp | Có thể khiến script khác nhận diện sai executor; `queue_on_teleport` bị shim ghi vào `S.queued` (không thực sự re-inject) |
| 12 | **`setclipboard`** copy link/profile/code | 2446, 7482 | 🟢 Thấp | Chỉ khi người dùng bấm; không tự động |

### 5.3 Những gì **không** có (rất quan trọng khi đánh giá)

- ❌ Không có key system / không có `Free_v5_` / không có HMAC / không có `KiemTraKey`.
- ❌ Không có mã hoá, không có `string.char`, không có base64/XOR, không có `\ddd` escape (chỉ 12 chỗ là escape hợp lệ trong chuỗi).
- ❌ Không có ký tự ẩn (RTL override, zero-width, BOM, soft hyphen).
- ❌ Không đọc `cookie`, `token`, `RobloxSecurity`, không đọc file ngoài `banana_cat_saved.json`, không có `getgenv` để đọc dữ liệu executor khác (chỉ để lấy hàm request).
- ❌ Không có webhook/Discord/Telegram, không có domain lạ, không có `http://` nào (1 chỗ `http://` chỉ là chuỗi kiểm tra trong `NormalizeRunnable`).
- ❌ Không có aimbot (`mousemoverel` = 0), không có auto-farm/remote abuse cho di chuyển (chính UI ghi "Không FireServer").
- ❌ Không tự gọi `queue_on_teleport`; nếu executor thiếu hàm này thì bị shim ghi vào `S.queued` (không re-inject).

---

## 6. Lỗi & vấn đề chất lượng mã

| # | Vấn đề | Dòng | Mức | Ghi chú |
|---|---|---|---|---|
| 1 | **`GuiService` dùng nhưng chưa khai báo** | 2464, 2480 | 🟡 | `pcall(function() GuiService:ClearError() end)` — `GuiService` không có trong `_G` (Roblox không expose dịch vụ dưới dạng global), nên `pcall` luôn fail → **không xoá được thông báo lỗi teleport** như ý định. Sửa: `local GuiService = game:GetService("GuiService")` |
| 2 | `tick()` đã deprecated (còn 31 chỗ) | nhiều | 🟡 | Luau khuyên dùng `os.clock()`; file có chỗ dùng `os.clock()` lẫn `tick()` → hai mốc thời gian khác nhau trong cùng một logic (vd: `S.AntiBan.lastHop` dùng `tick()` trong khi `MV` dùng `os.clock()`) |
| 3 | Không comment, không tên hàm tài liệu | toàn file | 🟡 | 15 chỗ `--` gần hết nằm trong chuỗi; 2.360 `function` trong 8.033 dòng; khó audit/bảo trì |
| 4 | Mã 1 dòng, bẻ dòng ngẫu nhiên giữa token | toàn file | 🟡 | Dòng 2609 dài 550 ký tự; 76 dòng > 200 ký tự; diff/merge khó; git blame vô nghĩa |
| 5 | Không có test cho `scriptdelta.js` | `tests/` | 🟡 | Repo chỉ có test cho `index.html`/`key-system.lua`; không có kiểm thử parse hành vi cho hub |
| 6 | `S.PagePerf` và `Perf` trùng vai trò "perf" | 256, 2774 | 🟢 | `S.PagePerf` = giảm tải theo tab ẩn/hiện; `Perf` = giảm lag đồ họa. Dễ nhầm khi đọc |
| 7 | Rất nhiều state đặt trên `_G` (`BananaCatHub_*`, `__BC_SHIMMED_MAP`) | 6–33, 345, 1695, 2776, 4571 | 🟡 | Dọn dẹp khi chạy lại nhưng nếu crash giữa chừng có thể để lại GUI/connections; phụ thuộc vào `_G` của executor |
| 8 | `S.CompatDrawing` chỉ là lớp giả, không vẽ | 378–381 | 🟢 | Nếu executor thiếu `Drawing`, các tính năng dùng Drawing (nếu có) sẽ im lặng không hiển thị |
| 9 | `HookInstanceNew` ghi đè `Instance.new` trực tiếp nếu không có `hookfunction` | 1364–1366 | 🟠 | Trong Luau, gán `Instance.new = recorder` có thể bị chặn (Roblox readonly) hoặc bị executor phát hiện; nếu được thì ảnh hưởng toàn bộ script khác |
| 10 | `setclipboard` shim ghi vào `S.clipboardTxt` rồi trả `true` | 391–393 | 🟢 | Người dùng tưởng đã copy nhưng thực ra không có clipboard thật; UI có cảnh báo nhưng nút copy vẫn báo "đã copy" ở một số chỗ |
| 11 | `S.AntiBanHop` gọi `S.HopServer()` khi chưa chắc có nhân vật/đang teleport | 2573–2577 | 🟡 | Có thể gây vòng lặp teleport nếu `TeleportInitFailed` liên tục; `cooldown=10` giảm nhưng không chặn hết |
| 12 | `MV._NcAssist` tự dịch `CFrame` khi kẹt | 1713–1728 | 🟠 | Có thể đẩy nhân vật xuyên qua vật cản không chủ đích; nếu game kiểm tra CFrame sẽ bị phát hiện |
| 13 | `Perf` không khôi phục nếu người dùng thoát game giữa chừng | 2800–2806 | 🟢 | Chỉ là client-side, vào lại game là reset; nhưng nếu chạy lại hub thì `Perf` load lại từ đầu |
| 14 | Phụ thuộc `OutfitServer.server.lua` không có trong repo | 7244–7248 | 🟢 | Tính năng "Mặc SERVER" luôn báo lỗi nếu người dùng không tự cài script server; cần ghi rõ trong tài liệu |

---

## 7. So sánh với `script.js` (đúng nghĩa "delta")

| | `script.js` | `scriptdelta.js` |
|---|---|---|
| Kích thước | 624.545 B · 8.472 dòng | 783.355 B · 8.033 dòng |
| Header | Có `--[[ taodepzai v5.0 NOIR — FULL CODE … ]]` (dòng 1–8) | Không có header, dòng 1 trống |
| Module `S` | 162 hàm | 182 hàm (+20: `Coord`, `PagePerf`, `IsRealExecutorFn`, `ParseServerCode`, `TeleportToServer`, `ResetServer`, `JoinServer`, `HopServer/Low/Empty`, `FetchServers`, `LocateJobPlace`, `RawTeleportAttempt`, `Start/StopAutoJoinQueue`, `TryJoinCandidates`, `DoHubJoinByInput`…) |
| Module `MV` | 143 | 143 (thêm `InvalidateCache`, bỏ `_BuildFlyHud`) |
| Module `PI` | **0** | **78** — toàn bộ Người Chơi / Skin / Avatar ảo |
| Module `OT` | 49 | 56 (+`Save`, `UseSaved`, `UseAllSaved`, `RemoveSaved`, `SyncStore`, `ToggleViewMode`, `OnPerfTick`) |
| `Perf` / `SV` / `Store` / `Hit` / `SF` / `D` | 16 / 8 / 8 / 2 / 1 / 17 | 16 / 9 / 8 / 2 / 1 / 17 |
| `AntiBan` | Có | Có (giống) |
| Key system | Không | Không |
| Mạng | Roblox API + 3 GitHub raw | Roblox API + 3 GitHub raw + thêm API skin/avatar |

**Kết luận:** `scriptdelta.js` = `script.js` **+ module Người Chơi/Skin/Avatar ảo** (PI 78 hàm, OT thêm lưu mục định vị, S thêm tìm/vào server) **+ vài hàm phụ**, đồng thời bỏ 1 hàm cục bộ `MV._BuildFlyHud` và thay bằng `MV.SyncFlyHud`. Hai file **cùng dòng**, cùng tên `_G.BananaCatHub_*`, cùng theme NOIR; chỉ khác ở phần "Người Chơi". `scriptdelta.js` **không** phải bản vá bảo mật cho `script.js`; cũng **không** chứa key system (key nằm ở `key-system.lua`, còn `key-system.lua` trỏ `SCRIPT_URL` sang repo khác `…/aiaiaitao2/script.js`).

---

## 8. Khuyến nghị

### 8.1 Nếu mục tiêu là **an toàn cho người chạy script**

1. **Bỏ AntiBan** (hoặc ít nhất bỏ `hookfunction(player.Kick)` + tự động hop server): đây là hành vi dễ bị phát hiện và là lý do chính khiến tài khoản bị ban. Nếu vẫn giữ, thêm ghi chú cảnh báo rõ trong UI.
2. **Không chạy code/link từ người lạ**: `NormalizeRunnable` tự bọc link trần thành `loadstring(game:HttpGet(...))()` — chỉ nên chạy code đã đọc, hoặc tắt tự bọc.
3. **Ghim phiên bản** cho 3 script GitHub (dùng commit SHA thay vì `main`/`master`) và kiểm tra mã nguồn trước khi chạy.
4. **Không bật skin spoofing/avatar ảo** trong server có kiểm tra nhân vật; không bật Perf khi đang chơi game có anti-cheat.
5. **Dùng tài khoản phụ** nếu vẫn muốn chạy; không lưu mật khẩu/token nào vào executor.

### 8.2 Nếu mục tiêu là **chất lượng mã / bảo trì**

1. Sửa `GuiService` (khai báo `local GuiService = game:GetService("GuiService")`).
2. Thay `tick()` bằng `os.clock()` (đồng bộ mốc thời gian với `MV`).
3. Tách module thành các file `.luau` riêng (`core`, `ui`, `mv`, `ot`, `pi`, `perf`, `store`, `antiban`) và thêm header/comment ngắn cho từng hàm công khai.
4. Thêm kiểm thử parse (luaparser/lupa như đã làm ở §2) vào CI; thêm test tĩnh cho các hàm thuần (`SanitizeCode`, `NormalizeRunnable`, `ParseServerCode`, `Serialize/Deserialize`).
5. Bỏ hoặc làm rõ `S.CompatDrawing` (hiện là lớp giả, không vẽ) và `queue_on_teleport` shim (không thực sự re-inject).
6. Tách `S.PagePerf` và `Perf` (đổi tên để tránh nhầm).

### 8.3 Nếu mục tiêu là **phát hành / phân phối**

1. Nếu muốn có cổng key như `index.html` + `key-system.lua`, **phải nối `scriptdelta.js` sau cổng key** (hiện `key-system.lua` tải `aiaiaitao2/script.js`, không phải file này).
2. Cập nhật `README.md` / `PHAN-TICH.md`: repo hiện mô tả `script.js` là "script chính" và `key-system.lua` tải script từ repo khác; `scriptdelta.js` chưa được nhắc tới.
3. Ghi rõ yêu cầu: executor có `loadstring`/`getgenv`/`writefile` (hoặc chấp nhận chế độ VFS), có `request`/`HttpService`; tính năng "Mặc SERVER" cần `OutfitServer.server.lua` (không có trong repo).
4. Cảnh báo ToS: đây là script gian lận, không nên dùng trên tài khoản chính; việc phân phối/chạy có thể vi phạm điều khoản Roblox.

---

## 9. Phụ lục

### 9.1 Danh sách hàm theo module (rút gọn)

- `S` (182): `PagePerf`, `SanitizeCode`, `Shimmed`, `IsRealExecutorFn`, `HasGlobal`, `SetGlobal`, `VRead/VWrite/VAppend/VExists/VDel/VList`, `CompatRequest`, `CompatDrawing`, `EnsureCompat`, `CompatNote`, `NormalizeRunnable`, `RunReportText`, `Debounce`, `Coord`, `AnaCam`, `AnaSay`, `DeviceText`, `RefreshDevLabel`, `GuiBlockAt`, `PickByRayScan`, `NearestParts`, `FillObjPanel`, `AnaAimEnsureDot/AnaAimStep/AnaAimSet/AnaAimAnalyzeOnce/AnaAimBeginButtonDrag/AnaAimDragMove/AnaAimEndButtonDrag`, `RegisterEmbed`, `FindEmbedByHost`, `RemoveEmbedAt`, `DropEmbed`, `RestoreEmbed`, `PruneEmbeds`, `MeasureHost`, `SnapSubtree`, `RestoreSnap`, `FitEmbedded`, `TabArea`, `OnResized`, `NotifyResize`, `FeatureTabHost`, `FitToTab`, `FeatureTemplate`, `SyncAllEmbeds`, `ClearEmbedsUnder`, `EmbedGui`, `_buildCrosshair`, `SetCrosshair`, `ToggleCrosshair`, `RegisterCrosshairBtn`, `IsEmbeddable`, `HookInstanceNew`, `WatchNewGuis`, `EmbedRecorded`, `FindFeatureByHost`, `FindActiveFeature`, `DiagText`, `RescueScan`, `ReembedFeature`, `OnFeatureTabOpened`, `ParkHost`, `ShouldSkipPark`, `RemoveAllParked`, `BeginRunCapture`, `AbortRunCapture`, `EndRunCapture`, `GetJobId`, `CopyToClipboard`, `FetchServers`, `ParseServerCode`, `StopAutoJoinQueue`, `RawTeleportAttempt`, `StartAutoJoinQueue`, `TeleportToServer`, `ResetServer`, `LocateJobPlace`, `JoinServer`, `TryJoinCandidates`, `HopServer`, `HopLowServer`, `HopEmptyServer`, `AntiBanIsMsg`, `AntiBanStatus`, `AntiBanHop`, `AntiBanDisarm`, `AntiBanSet`, `AntiBanArm`, `RunHubAction`, `SyncServerPanel`, `DoHubJoinByInput`, `Rebuild`, `SyncHubPanels`, `RebuildHubList`, `SyncTunePanel`, `SyncAntiBanPanel`, `SyncFlyPanel`, `SyncSpeedPanel`, `SyncHighJumpPanel`, `RefreshMovePanel`, `Loc`, `OpenPlayerTab`, `Spec`, `Free`, `Glow`.
- `MV` (143): `comp`, `Char`, `Hum`, `Root`, `InvalidateCache`, `_NcPart/_NcScan/_NcEnforce/_NcAssist/_NcStep/_NcBind/_NcForgetLost/_NcRestore`, `SetNoclip`, `_JumpGuard/_JumpConfirm/_DoJump`, `SetInfJump`, `WantSpeed`, `ApplyChar`, `SpeedStep`, `SetSpeed`, `_NeedWatch`, `_KeepAlive`, `_Watchdog`, `ClearFlyInput`, `SetFlyVirtual`, `_RestoreFlyHum`, `_DestroyFlyParts`, `_EnsureFly`, `_ReadFlyInput`, `FlyVelocity`, `_FlyStep`, `_FlyFrame`, `_BindFly`, `_StopFly`, `SetFly`, `SetFlySpeed`, `SetFlyHud`, `SyncFlyHud`, `_DestroySpeedParts`, `_EnsureSpeed`, `_ReadSpeedInput`, `SpeedVelocity`, `_SpeedStep`, `_SpeedFrame`, `_BindSpeed`, `_StopSpeed`, `SetSprint`, `SetSprintSpeed`, `WantJumpSpeed`, `HighJumpVelocity`, `_HighJumpApplyPower`, `_DoHighJump`, `_HighJumpBind`, `_HighJumpUnbind`, `SetHighJump`, `SetHighJumpSpeed`, `Safe` (nhiều hàm), `SetCarpetSize`, `SetCarpetGap`, `FootY`, `_StopCarpet`, `CarpetHost`, `_MakeEdge`, `SetCarpetEdge`, `SetCarpetHold`, `SetCarpetSlack`, `CreateCarpet`, `SetCarpet`, `_GlassPart`, `_GlassRecord`, `_GlassChanged`, `_GlassPosition`, `_CreateGlassAt`, `_RecoverPlacedGlasses`, `PlaceGlass`, `ClearPlacedGlasses`, `RemoveGlassAt`, `RemoveGlass`, `GetPlacedGlasses`, `SetAutoGlass`, `_AutoGlassTick`, `SetGlassFlySpeed`, `_EnsureGlassFlyBV`, `StopGlassFly`, `_GlassFlyStep`, `NearestGlassIndex`, `FlyToGlass`, `SetPlayerFlySpeed`, `GetPlayerFlySpeed`, `_EnsurePlayerFlyBV`, `StopPlayerFly`, `_PlayerFlyStep`, `FlyToPlayer`, `SetObjectFlySpeed`, `_ObjFlyPart`, `_EnsureObjFlyBV`, `StopObjectFly`, `_ObjectFlyStep`, `FlyToObject`, `Nudge`, `_HudNudge`, `_BuildHud`, `_HudSay`, `SyncHud`, `SetRunMode`, `StopAll`, `Refresh`, `Status`.
- `OT` (56): `Pal`, `PathOf`, `Info`, `Select`, `CopyCoords`, `CopyPath`, `Norm`, `Split`, `NormCached`, `MatchesNorm`, `SharedNameMatch`, `ResolvePath`, `RefreshPaths`, `Candidate`, `IsPathLike`, `EntryKey`, `RebuildKeys`, `AddEntry`, `RemoveEntry`, `ClearEntries`, `SyncStore`, `Save`, `UseSaved`, `UseAllSaved`, `RemoveSaved`, `ToggleViewMode`, `Matches`, `PartOf`, `RefreshChars`, `Skip`, `Gui`, `Kill`, `Clear`, `_MakeBox`, `Make`, `TickOne`, `Tick`, `ScanBegin`, `ScanHit`, `ScanSlice`, `ScanFinish`, `DrainPending`, `Rescan`, `Step`, `OnPerfTick`, `Bind`, `Unbind`, `Set`, `Toggle`, `SetQuery`, `SetMaxDist`, `CycleColor`, `ApplyStyle`, `Nearest`, `Status`, `OnFlyChange`.
- `PI` (78): `Http`, `ResolveUser`, `FetchProfile`, `GetFriendPresence`, `FetchPresence`, `PresenceText`, `InThisServer`, `FetchTargetHeadshotKeys`, `FetchHeadshotUrl`, `GetUniversePlaces`, `FormatJobAndPlace`, `FetchPlayerFriends`, `CheckPlayerIsPlaying`, `FindPlayerServerByTokens`, `ExtractServerInfo`, `JoinPlayerServer`, `FetchDesc`, `FetchThumb`, `Lookup`, `ProductInfo`, `ParseSkinItems`, `ParseAccessories`, `EnsureSkinItems`, `KeptCount`, `HasRemovedSkinItems`, `FilteredDesc`, `ApplySkinFilterToModel`, `MakeRig`, `DiagnoseClothes`, `GetCharacterAndHumanoid`, `GetVisualSubRigs`, `CloneLiveCharacter`, `SerializeDesc`, `DeserializeDesc`, `SerializeSkinEntry`, `BuildRecFromSavedEntry`, `PersistSkins`, `IsSameSavedSkin`, `SaveSkin`, `ApplySavedSkinEntry`, `SaveSkinForAutoUse`, `SetEntryAsAutoUse`, `ClearAutoUseSkin`, `DeleteSavedSkin`, `AutoApplySavedUseSkin`, `BuildAvatarModel`, `ViewerUpdate`, `ViewerZoom`, `ViewerReset`, `ViewerBuild`, `StandUpFromSit`, `IsInsideHeldItemOrTool`, `IsInvisibleHelperOrHandleBox`, `IsHairItem`, `ForceHideAndRemoveOwnItem`, `AnalyzeUserOwnSkin`, `IsOwnUserSkinItem`, `IsInGameSupportedSkinItem`, `ClassifyCharacterSkin`, `IsInGameSupportedSkinElement`, `OutfitParts`, `VisualChildren`, `SaveVisuals`, `CleanupVisuals`, `ApplyVisuals`, `AttachAccessoryClient`, `CopyOutfit`, `SaveOriginalState`, `ApplyLocalToChar`, `ApplyLocal`, `ServerOutfitAction`, `SpawnVirtualAvatar`, `ClearVirtualAvatar`, `ResetSkin`, `SetKeep`, `SetKeepAll`, `InvertKeep`, `SetCategoryFilter`.
- `Perf` (16): `GetViewDistanceStuds`, `SyncRangeFog`, `HasActive`, `RestoreProperty`, `RestoreInstance`, `RestoreAll`, `Write`, `IsVisualEffect`, `ApplyInstance`, `UpdateGlobals`, `SyncPanel`, `QueueScan`, `Toggle`, `ApplyViewDistance`, `Reset`, `Stop`.
- `SV` (9): `Detect`, `Step`, `Sync`, `OnTabChanged`, `Status`, `Bind`, `Set`, `Toggle`, `Reset`.
- `Store` (8): `canWrite`, `isFinite`, `write`, `read`, `serialize`, `save`, `saveSoon`, `load`.
- `Hit` (2): `inObject`, `onHub`. `SF` (1): `_hudUpdate`.

### 9.2 Lệnh kiểm chứng đã chạy

```bash
# thống kê
wc -l -c scriptdelta.js
python3 - <<'EOF'
raw = open('scriptdelta.js','rb').read()
s = raw.decode('utf-8')
print(len(raw), len(s), s.count('\r\n'), s.startswith('\ufeff'))
EOF

# biên dịch Lua thật
pip install --break-system-packages luaparser lupa
python3 - <<'EOF'
from luaparser import ast
print(ast.parse(open('scriptdelta.js',encoding='utf-8').read()).__class__.__name__)
from lupa import LuaRuntime
L = LuaRuntime(unpack_returned_tuples=True)
print(L.eval("function(s) return load(s) end")(open('scriptdelta.js',encoding='utf-8').read()) is not None)
EOF

# quét domain / từ khoá nhạy cảm
grep -o 'https\?://[^"'"'"' )]*' scriptdelta.js | sort -u
grep -oiE 'webhook|discord|telegram|ngrok|pastebin|bit\.ly|t\.me|token|cookie|authorization|bearer' scriptdelta.js | sort | uniq -c
```

### 9.3 Ghi chú về số dòng

Số dòng trong tài liệu là số dòng **vật lý** của file (tính cả dòng trống, tách theo CRLF). Vì file được bẻ dòng ngẫu nhiên giữa các token, một số "khối" nằm rải rác nhiều dòng; các mốc quan trọng đã được đối chiếu trực tiếp (`sed -n 'Np' scriptdelta.js`).