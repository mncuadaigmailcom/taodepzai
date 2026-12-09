# Taodepzai · trang phát key `Free_v5_`

Trang HTML tĩnh `index.html` (GitHub Pages: `https://mncuadaigmailcom.github.io/taodepzai/`) tạo **key
`Free_v5_`** sau khi người dùng nhập tên và "hoàn thành" 4 nhiệm vụ. Key này được **`key-system.lua`**
(script nhập key chạy trên executor Roblox) giải mã và xác thực trước khi tải script chính.
**Hệ thống chỉ có một loại key `Free_v5_`** — mọi key bản cũ (`Free_v2_`, `Free_v4_`…) đều bị từ chối.

Chạy tại máy: `python3 -m http.server 8000` rồi mở `http://localhost:8000`.
Chạy kiểm thử: `node --test tests/portal.test.cjs` (17 test) và
`python3 tests/key_system_lua_test.py` (test Luau thật, cần `pip install lupa`).

## Banana Hub: loader không menu

`banana-loader.lua` kiểm tra `getgenv().Key` bằng cùng định dạng `Free_v5_` của trang,
**kể cả key được tạo khi nhập tên thủ công**. Tên phải là username Roblox (không phải tên hiển thị),
key phải còn hạn 24 giờ. Khác với `key-system.lua`, loader này không yêu cầu cờ tên từ link. Khi key sai,
thiếu, hết hạn hoặc không đúng username, script không tải Banana Hub và thử sao chép link lấy key.
Nếu executor không hỗ trợ clipboard, link được in trong console (`warn`) để sao chép thủ công.
Khi tải/chạy Banana Hub lỗi, xem console executor để biết chi tiết; thông báo Roblox chỉ hiện nếu executor hỗ trợ.
Link có dạng `?mahoa=...#mahoa=...`: query mã hoá username để trang đang phát hành đọc được;
fragment mã hoá username và thời điểm Unix tính bằng giây (bao gồm phút,
giây); trang giải mã để điền username. Thời điểm trong link chỉ để ghi dấu, **không phải hạn link**.
Key vẫn có hạn 24 giờ theo thời điểm hoàn thành nhiệm vụ như trước.

Sau khi đưa `banana-loader.lua` lên nhánh `main` của repo này, ví dụ chạy là:

```lua
repeat task.wait() until game:IsLoaded() and game.Players.LocalPlayer
getgenv().Key = "nhận Key"
loadstring(game:HttpGet("https://raw.githubusercontent.com/mncuadaigmailcom/taodepzai/main/banana-loader.lua"))()
```

Thay `nhận Key` bằng key lấy từ trang. URL trên chỉ hoạt động sau khi tệp được xuất bản lên
`main`; URL `obiiyeuem/vthangsitink` trong yêu cầu là repo khác, không tự động chứa tệp này.
Khi key đúng, loader đặt hai biến Banana theo yêu cầu và tải/chạy loader từ `api.luaw.dev`.
Mã từ xa có thể thay đổi và chưa được kiểm tra ở đây; chỉ chạy khi tin tưởng nguồn và executor.
Script cần executor hỗ trợ `loadstring`, HTTP request và clipboard; không chạy trong Roblox thông thường.

Lưu ý bảo mật: mã hoá link/key dùng bí mật công khai trong HTML và Lua, nên chỉ che thông tin,
không chứng minh người chơi đã làm nhiệm vụ hay ngăn giả mạo. Xem phần giới hạn bảo mật bên dưới.

### Bản tối ưu FPS riêng

`banana-loader-fps.lua` là bản riêng của `banana-loader.lua`: sau khi key hợp lệ, nếu executor
cho phép, script giới hạn chất lượng đồ họa về mức 4 khi mức đang cao hơn. Mức thấp và tự động
được giữ nguyên; bóng, hiệu ứng và gameplay không bị script này trực tiếp thay đổi. Khi nhiều khung
hình chậm liên tục, bộ theo dõi thử giảm thêm từng mức, thấp nhất mức 2. Điều này không thể phục hồi
Roblox hoặc thiết bị đã treo hoàn toàn. Không cam kết FPS tăng hay hình ảnh không thay đổi. Link script bản cũ không thay đổi.

```lua
repeat task.wait() until game:IsLoaded() and game.Players.LocalPlayer
getgenv().Key = "DÁN KEY VÀO ĐÂY"
loadstring(game:HttpGet("https://raw.githubusercontent.com/mncuadaigmailcom/taodepzai/arena/c1779dcf-taodepzai/banana-loader-fps.lua"))()
```

### Kiểm thử key từ HTML nhánh main với Banana loader

```bash
python3 -m venv .venv
.venv/bin/pip install lupa
mkdir -p .cache
git show origin/main:index.html > .cache/main-index.html
PORTAL_HTML="$PWD/.cache/main-index.html" BANANA_TEST_PYTHON="$PWD/.venv/bin/python" \
  node --test --test-name-pattern='key nhập tên thủ công trên trang được Banana loader nhận' tests/portal.test.cjs
```

Test mô phỏng các thao tác trình duyệt và executor; HTTP Banana Hub được giả lập, không kiểm tra
mạng thật hay giao diện Banana Hub trong Roblox. Cập nhật `origin/main` trước khi tạo snapshot nếu cần.

## Luồng lấy key (thiết kế lại)

1. Trong game chạy lệnh tải `key-system.lua` (mục "Câu lệnh mẫu" trên trang, hoặc
   `loadstring(game:HttpGet("https://raw.githubusercontent.com/mncuadaigmailcom/taodepzai/main/key-system.lua"))()`).
2. Nhấn nút **Lấy key** (1 lần): script sao chép **link trực tiếp**
   `https://mncuadaigmailcom.github.io/taodepzai/?mahoa=<tên đã mã hoá>` — **không** qua link rút gọn /
   trang trung gian — và thử tự mở trình duyệt. Không tự mở được thì dán link đã sao chép vào trình duyệt.
3. Trang web tự điền đúng tên Roblox; hoàn thành 4 nhiệm vụ → nhận key `Free_v5_` (hạn 24 giờ).
4. Dán key vào game: `key-system.lua` kiểm tra tag 256 bit, đúng username, cờ "tên từ link Roblox"
   (`YEU_CAU_TEN_TU_ROBLOX = true` — key gõ tay trên web bị từ chối), còn hạn → chạy script chính.

| Tệp | Việc |
|---|---|
| `index.html` | Trang phát key (HTML + CSS + JS nội tuyến, không phụ thuộc thư viện ngoài) |
| `key-system.lua` | **Luau/Lua** — script nhập key cho executor: chỉ nhận `Free_v5_`, nút Lấy key sao chép link trực tiếp |
| `script.js` | Script chính (hub) mà người dùng chạy sau khi qua cổng key (không chứa key system) |
| `PHAN-TICH.md` | Phân tích 2 tệp trên: kiến trúc, lỗi, rủi ro, bằng chứng chạy thật |
| `LUA_HOP_DONG.md` | Hợp đồng kỹ thuật của `script.js`: cờ cấu hình, định dạng key, `KiemTraKey`, checklist đồng bộ |
| `tools/decode-demo.cjs` | Đọc tên / nhiệm vụ / số quay / mã thiết bị / thời điểm trong key `Free_v5_` |
| `tools/kiem-tra-key.cjs` | Mô phỏng `KiemTraKey` của `key-system.lua`: cho biết script có chấp nhận key hay không |
| `tests/portal.test.cjs` | 17 test: luồng nhiệm vụ, phiên 3 phút, `?mahoa=`, round-trip v5, từ chối v4/v2/key sửa, khớp cấu hình với `key-system.lua` |
| `tests/key_system_lua_test.py` | Test Luau thật (lupa): biên dịch `key-system.lua`, key JS tạo → Lua giải đúng, key cũ/sửa bị từ chối |

## Cách hoạt động

Bốn nhiệm vụ xếp một cột. Người dùng **phải nhập tên** (≤ 32 ký tự) và hoàn thành **đủ 4 nhiệm vụ** trong
phiên 3 phút (không cần theo thứ tự); mỗi nhiệm vụ theo dõi riêng 5 giây rời tab, quay lại sớm chỉ báo lỗi
nhiệm vụ đó. Sau 4/4, trang lấy **thời điểm của nhiệm vụ hoàn thành cuối cùng** + thông số trộn nội bộ (đổi bằng nút "Đổi key mới", không hiển thị trên trang) + mã mạng + tên để tạo key.

Key **ổn định sau F5** nếu vẫn cùng tên và cùng phiên; đổi tên / bấm "Đổi key mới" / làm mới phiên sẽ tạo key khác.
Tên được lưu trong trình duyệt và **giữ lại khi làm mới phiên**; trạng thái nhiệm vụ và mốc thời gian thì bị
xoá sau 3 phút hoặc khi bấm nút làm mới. Key đã sao chép đi vẫn đọc lại được sau khi làm mới.

### Key `Free_v5_` là gì

```
Free_v5_ + base64url( nonce 16 byte | tag 32 byte | bản mã )
bản rõ = [5, cờ tên-từ-Roblox, số quay (2B), thời điểm hoàn thành ms (6B), nhiệm vụ, mã thiết bị (10), tên UTF-8]
tag    = HMAC-SHA256(khoá con, 'tdz5|tag|' + nonce + bản rõ)          -- 256 bit, sửa 1 ký tự là hỏng
khoá   = HMAC-SHA256(BI_MAT, 'tdz5|enc|' + nonce + tag)
```

- Nhìn key **không đọc được** tên, ngày giờ hay mã thiết bị; mỗi lần quay (nonce mới) cho key khác hẳn.
- Hạn **24 giờ** tính từ lúc hoàn thành nhiệm vụ cuối; `key-system.lua` lấy giờ máy chủ Roblox nên chỉnh đồng hồ
  máy không gia hạn được.
- Mở trang bằng nút **Lấy key** trong script (`…/?mahoa=<tên đã mã hoá>`) thì tên tự điền và key được đánh
  dấu "tên lấy từ Roblox". Bản mới đặt `YEU_CAU_TEN_TU_ROBLOX = true` nên **chỉ** loại key này được nhận;
  key tạo bằng tên gõ tay trên web (hoặc link `?ten=` cũ) sẽ bị từ chối trong game.
- Trang tự lấy IP công khai qua 3 nguồn (ipify → icanhazip → ident.me) để trộn mã hoá; **không hiện ở đâu cả**
  và không gửi đi nơi khác.

## Công cụ

```bash
# Đọc thông tin trong key (không cần Roblox)
node tools/decode-demo.cjs 'Free_v5_...'

# Script Roblox có chấp nhận key này không? (đọc cấu hình thẳng từ script.js)
node tools/kiem-tra-key.cjs 'Free_v5_...' "TenTaiKhoan" --ip=203.0.113.7
```

`decode-demo.cjs` chỉ đọc `Free_v5_`; key bản cũ bị báo không hỗ trợ. Mã `Free_` 14 ký tự hash đời đầu **không thể đọc ngược tên**.

## Cấu hình trang

Tìm ở đầu khối `<script>` trong `index.html`:

- `NHIEM_VU`: thay bốn `url` và `ten` bằng liên kết thật.
- `DANG_LA_BAN_MAU = false` sau khi thay liên kết (chỉ đổi nhãn "Liên kết mẫu").
- `SCRIPT_CUA_BAN`: câu lệnh mẫu hiện trong mục "Câu lệnh mẫu tải script (tùy chọn)" — **kiểm tra nguồn
  trước khi chạy**; đây chỉ là ô sao chép, trang không tự chạy gì.
- `BI_MAT` **phải giống `BI_MAT` trong `key-system.lua`** (test số 2 sẽ báo nếu lệch).

## ⚠ Giới hạn bảo mật — đọc trước khi dùng thật

1. **Bí mật nằm trong mã nguồn công khai** (`index.html`, `script.js`, `tools/`). Ai đọc code cũng tự tạo
   được key `Free_v4_`/`Free_v5_` hợp lệ cho bất kỳ tên/ngày giờ/mạng nào — **đã kiểm chứng bằng thực nghiệm**
   (xem `PHAN-TICH.md` §6.4). Key không chứng minh người chơi đã làm nhiệm vụ.
2. ~~`script.js` còn nhận key `Free_v2_` cũ~~ — **đã vá ở bản thiết kế lại**: `key-system.lua` chỉ nhận
   `Free_v5_`, không còn cờ chấp nhận bản cũ.
3. ~~`CHAP_NHAN_TEN_HIEN_THI = true`~~ — **đã vá**: bản mới đặt `false`, chỉ so username Roblox.
4. Thời gian/trạng thái nhiệm vụ nằm trong `localStorage` trình duyệt và **có thể bị sửa**; trang không xác
   minh nội dung của liên kết nhiệm vụ.
5. `key-system.lua` tải script chính từ **repo khác** (`SCRIPT_URL`) rồi `loadstring` chạy thẳng — nên ghim
   commit/tag và kiểm tra nội dung nếu phát hành cho người khác dùng.

Muốn key **dùng được thật, thu hồi được, chỉ chủ trang tra được tên**: cần máy chủ cấp key (key ngẫu nhiên
128+ bit, lưu hash + trạng thái trong DB, API xác minh nhiệm vụ, trang quản trị có xác thực). Không thể đạt
được điều đó bằng mã chạy hoàn toàn trong trình duyệt / trên máy người chơi.

Danh sách lỗi chi tiết và thứ tự khắc phục: `PHAN-TICH.md` §7.
