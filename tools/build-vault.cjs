#!/usr/bin/env node
// Xây dựng key-vault.html (Trang 2 — Lõi tạo key Free_v5_ ẩn + màn hình trắng đánh lừa + mã hoá RC4/Obfuscator).
// Chạy lại lệnh: node tools/build-vault.cjs
'use strict';

const fs = require('node:fs');
const path = require('node:path');
const JavaScriptObfuscator = require('javascript-obfuscator');

// Mã nguồn gốc của lõi tạo key (chỉ nằm trong công cụ build, khi xuất ra key-vault.html sẽ bị mã hoá toàn bộ)
const vaultCoreSource = String.raw`
(function () {
    'use strict';

    // === LỚP KHOÁ CHỐNG COPY MÃ NGUỒN (DOMAIN LOCK + IFRAME LOCK) ===
    // 1. Phải chạy bên trong khung ẩn của Trang 1 (window.self !== window.top)
    // 2. Phải chạy đúng trên tên miền cho phép (không được tải file về mở bằng file:// hay up lên web lạ!)
    var TEN_MIEN_CHO_PHEP = [
        'https://mncuadaigmailcom.github.io',
        'http://localhost:8000',
        'http://127.0.0.1:8000'
    ];
    function kiemTraMienHopLe(origin) {
        if (!origin || origin === 'null') return false;
        for (var i = 0; i < TEN_MIEN_CHO_PHEP.length; i++) {
            if (origin === TEN_MIEN_CHO_PHEP[i]) return true;
        }
        // Cho phép môi trường xem trước trực tiếp (*.e2b.app)
        if (/^https:\/\/[a-z0-9-]+\.e2b\.app$/i.test(origin)) return true;
        return false;
    }

    var laKhungNhung = false;
    var dungTenMienChinhChu = false;
    try {
        laKhungNhung = (window.self !== window.top) && !!window.parent && (window.parent !== window);
        dungTenMienChinhChu = kiemTraMienHopLe(String(location.origin || ''));
    } catch (_) {
        laKhungNhung = false;
        dungTenMienChinhChu = false;
    }
    if (!laKhungNhung || !dungTenMienChinhChu) {
        try {
            document.documentElement.style.background = '#ffffff';
            if (document.body) {
                document.body.innerHTML = '';
                document.body.style.cssText = 'margin:0;background:#ffffff;min-height:100vh;';
            }
            // Xoá sạch dấu vết thẻ <script> trong DOM để người mở F12 -> Elements chỉ thấy <body> trắng rỗng!
            var dsScript = document.getElementsByTagName ? document.getElementsByTagName('script') : [];
            while (dsScript && dsScript.length > 0) {
                var the = dsScript[0];
                if (the && the.parentNode) the.parentNode.removeChild(the);
                else break;
            }
        } catch (_) {}
        return; // Dừng hẳn: kẻ gian lấy mã nguồn đem về máy hoặc up lên web khác sẽ KHÔNG THỂ tạo ra key!
    }

    function nguonHopLe(origin) {
        return kiemTraMienHopLe(origin);
    }

    // === THUẬT TOÁN MÃ HOÁ FREE_V5_ (KHỚP 100% TRANG 1 & KEY-SYSTEM.LUA) ===
    var MA_DEMO_PREFIX = 'Free_v5_';
    var BI_MAT = 'z!V~~RO3mS2dCMvW-GE@#v2XYYuLsNoQKS5U0pGeAY5EOkd_';
    var BANG_THIET_BI = '0123456789ABCDEFGHJKMNPQRSTVWXYZ';
    var THOI_GIAN_RESET = 3 * 60 * 1000;
    var THOI_GIAN_CHO_NV = 5 * 1000;
    var DS_NV = [
        { id: 'nv1', so: '01' },
        { id: 'nv2', so: '02' },
        { id: 'nv3', so: '03' },
        { id: 'nv4', so: '04' }
    ];
    var NGUON_IP = ['https://api.ipify.org', 'https://ipv4.icanhazip.com', 'https://v4.ident.me'];
    var IP_DU_PHONG = '0.0.0.0';

    var PLAYER_NAME_KEY = 'taodepzai_player_name';
    var PLAYER_NAME_SOURCE_KEY = 'taodepzai_ten_tu_link';
    var SO_QUAY_KEY = 'taodepzai_so_quay';
    var NONCE_KEY = 'taodepzai_nonce';
    var VAULT_SIG_KEY = 'taodepzai_vault_sig';

    var SHA256_K = [
        0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5, 0x3956c25b, 0x59f111f1, 0x923f82a4, 0xab1c5ed5,
        0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3, 0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174,
        0xe49b69c1, 0xefbe4786, 0x0fc19dc6, 0x240ca1cc, 0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da,
        0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7, 0xc6e00bf3, 0xd5a79147, 0x06ca6351, 0x14292967,
        0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13, 0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85,
        0xa2bfe8a1, 0xa81a664b, 0xc24b8b70, 0xc76c51a3, 0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070,
        0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5, 0x391c0cb3, 0x4ed8aa4a, 0x5b9cca4f, 0x682e6ff3,
        0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208, 0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2
    ];

    function xoay(x, n) { return (x >>> n) | (x << (32 - n)); }

    function sha256(dsByte) {
        var n = dsByte.length;
        var tongDai = Math.ceil((n + 9) / 64) * 64;
        var m = new Uint8Array(tongDai);
        m.set(dsByte);
        m[n] = 0x80;
        var soBit = n * 8;
        for (var i = 0; i < 4; i++) {
            m[tongDai - 1 - i] = (soBit >>> (8 * i)) & 255;
            m[tongDai - 5 - i] = (Math.floor(soBit / 4294967296) >>> (8 * i)) & 255;
        }
        var h = [0x6a09e667, 0xbb67ae85, 0x3c6ef372, 0xa54ff53a, 0x510e527f, 0x9b05688c, 0x1f83d9ab, 0x5be0cd19];
        var w = new Array(64);
        for (var khoi = 0; khoi < tongDai; khoi += 64) {
            for (var k = 0; k < 16; k++) {
                var j = khoi + k * 4;
                w[k] = ((m[j] << 24) | (m[j + 1] << 16) | (m[j + 2] << 8) | m[j + 3]) >>> 0;
            }
            for (var t = 16; t < 64; t++) {
                var s0 = xoay(w[t - 15], 7) ^ xoay(w[t - 15], 18) ^ (w[t - 15] >>> 3);
                var s1 = xoay(w[t - 2], 17) ^ xoay(w[t - 2], 19) ^ (w[t - 2] >>> 10);
                w[t] = (w[t - 16] + s0 + w[t - 7] + s1) >>> 0;
            }
            var a = h[0], b = h[1], c = h[2], d = h[3], e = h[4], f = h[5], g = h[6], hh = h[7];
            for (var r = 0; r < 64; r++) {
                var t1 = (hh + (xoay(e, 6) ^ xoay(e, 11) ^ xoay(e, 25)) + (g ^ (e & (f ^ g))) + SHA256_K[r] + w[r]) >>> 0;
                var t2 = ((xoay(a, 2) ^ xoay(a, 13) ^ xoay(a, 22)) + ((a & (b ^ c)) ^ (b & c))) >>> 0;
                hh = g; g = f; f = e; e = (d + t1) >>> 0; d = c; c = b; b = a; a = (t1 + t2) >>> 0;
            }
            h[0] = (h[0] + a) >>> 0; h[1] = (h[1] + b) >>> 0; h[2] = (h[2] + c) >>> 0; h[3] = (h[3] + d) >>> 0;
            h[4] = (h[4] + e) >>> 0; h[5] = (h[5] + f) >>> 0; h[6] = (h[6] + g) >>> 0; h[7] = (h[7] + hh) >>> 0;
        }
        var out = [];
        for (var idx = 0; idx < 8; idx++) {
            var v = h[idx];
            out.push(v >>> 24, (v >>> 16) & 255, (v >>> 8) & 255, v & 255);
        }
        return out;
    }

    function hmacSha256(khoa, thongDiep) {
        if (khoa.length > 64) khoa = sha256(khoa);
        var trong = [], ngoai = [];
        for (var i = 0; i < 64; i++) {
            trong.push((khoa[i] || 0) ^ 0x36);
            ngoai.push((khoa[i] || 0) ^ 0x5c);
        }
        return sha256(ngoai.concat(sha256(trong.concat(thongDiep))));
    }

    function utf8(chuoi) { return Array.from(new TextEncoder().encode(chuoi)); }
    function base64Url(dsByte) {
        var bin = '';
        for (var i = 0; i < dsByte.length; i++) bin += String.fromCharCode(dsByte[i]);
        return btoa(bin).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
    }
    function sangHex(dsByte) {
        return dsByte.map(function (b) { return b.toString(16).padStart(2, '0'); }).join('');
    }

    function layBit(dsByte, tu, so) {
        var v = 0;
        for (var i = tu; i < tu + so; i++) v = v * 2 + ((dsByte[i >> 3] >> (7 - (i & 7))) & 1);
        return v;
    }

    function kyTuKiemTraThietBi(than) {
        var h = sha256(utf8('taodepzai|kiem-tra|' + than));
        return BANG_THIET_BI[layBit(h, 0, 5)] + BANG_THIET_BI[layBit(h, 5, 5)];
    }

    function chuanHoaMaThietBi(ma) {
        var t = String(ma ?? '').toUpperCase().replace(/[\s-]/g, '').replace(/O/g, '0').replace(/[IL]/g, '1');
        if (!/^[0-9A-HJKMNP-TV-Z]{12}$/.test(t)) return null;
        return kyTuKiemTraThietBi(t.slice(0, 10)) === t.slice(10) ? t.slice(0, 10) : null;
    }

    function dinhDangMaThietBi(than) {
        var d = than + kyTuKiemTraThietBi(than);
        return d.slice(0, 4) + '-' + d.slice(4, 8) + '-' + d.slice(8);
    }

    function taoNonce(so) {
        if (so === undefined) so = 16;
        var nonce = new Uint8Array(so);
        try { crypto.getRandomValues(nonce); }
        catch (_) { for (var i = 0; i < so; i++) nonce[i] = Math.floor(Math.random() * 256); }
        return Array.from(nonce);
    }

    function soNgauNhien3() {
        try {
            var so = new Uint32Array(1);
            crypto.getRandomValues(so);
            return so[0] % 1000;
        } catch (_) { return Math.floor(Math.random() * 1000); }
    }

    function ngayGioUtc(ms) {
        var d = new Date(ms);
        var so = function (n, dai) { return String(n).padStart(dai || 2, '0'); };
        return so(d.getUTCFullYear(), 4) + '-' + so(d.getUTCMonth() + 1) + '-' + so(d.getUTCDate()) + ' ' +
            so(d.getUTCHours()) + ':' + so(d.getUTCMinutes()) + ':' + so(d.getUTCSeconds()) + '.' + so(d.getUTCMilliseconds(), 3);
    }

    function chuoiTron(banRo, co) {
        var soQuay = banRo[2] * 256 + banRo[3];
        var ms = banRo.slice(4, 10).reduce(function (v, b) { return v * 256 + b; }, 0);
        return utf8('tdz5|tron|')
            .concat(banRo.slice(11, 21), [124], banRo.slice(21),
                utf8('|' + ngayGioUtc(ms) + '|' + String(soQuay).padStart(3, '0') + '|' + co));
    }

    function taoMaDemo(ten, lanCuoi, soQuay, maThietBi, tuRoblox, nonce) {
        if (!nonce) nonce = taoNonce();
        var than = chuanHoaMaThietBi(maThietBi);
        if (!than) throw new Error('Mã thiết bị không hợp lệ');
        var co = tuRoblox ? 1 : 0;
        var timeBytes = [5, 4, 3, 2, 1, 0].map(function (k) { return Math.floor(lanCuoi.time / Math.pow(256, k)) % 256; });
        var banRo = [5, co, soQuay >> 8, soQuay & 255]
            .concat(timeBytes, [Number(lanCuoi.id.slice(2))], utf8(than), utf8(ten.trim()));
        var biMat = utf8(BI_MAT);
        var khoaCon = hmacSha256(biMat, chuoiTron(banRo, co));
        var tag = hmacSha256(khoaCon, utf8('tdz5|tag|').concat(nonce, banRo));
        var khoa = hmacSha256(biMat, utf8('tdz5|enc|').concat(nonce, tag));
        var dong = [];
        for (var j = 0; dong.length < banRo.length; j++) dong = dong.concat(sha256(khoa.concat([j])));
        var maHoa = banRo.map(function (b, i) { return b ^ dong[i]; });
        return MA_DEMO_PREFIX + base64Url(nonce.concat(tag, maHoa));
    }

    function tuBase64Url(chuoi) {
        var t = String(chuoi ?? '').replace(/-/g, '+').replace(/_/g, '/');
        if (!/^[A-Za-z0-9+/]*$/.test(t) || t.length % 4 === 1) return null;
        try {
            var chu = atob(t + '='.repeat((4 - (t.length % 4)) % 4));
            var ra = [];
            for (var i = 0; i < chu.length; i++) ra.push(chu.charCodeAt(i));
            return ra;
        } catch (_) { return null; }
    }

    function giaiMaTen(ma) {
        var ds = tuBase64Url(ma);
        if (!ds || ds.length < 20) return null;
        var nonce = ds.slice(0, 8);
        var tag = ds.slice(8, 20);
        var banMa = ds.slice(20);
        var biMat = utf8(BI_MAT);
        var khoa = hmacSha256(biMat, utf8('tdz4|ten|enc|').concat(nonce, tag));
        var dong = [];
        for (var j = 0; dong.length < banMa.length; j++) dong = dong.concat(sha256(khoa.concat([j])));
        var chu = banMa.map(function (b, i) { return b ^ dong[i]; });
        var tagThat = hmacSha256(biMat, utf8('tdz4|ten|tag|').concat(nonce, chu)).slice(0, 12);
        for (var k = 0; k < 12; k++) {
            if (tagThat[k] !== tag[k]) return null;
        }
        var ten;
        try { ten = new TextDecoder('utf-8', { fatal: true }).decode(new Uint8Array(chu)); }
        catch (_) { return null; }
        if (!ten || ten !== ten.trim() || ten.length > 32) return null;
        return ten;
    }

    function chuanHoaIp(chuoi) {
        var m = String(chuoi ?? '').trim().match(/^(\d{1,3})\.(\d{1,3})\.(\d{1,3})\.(\d{1,3})$/);
        if (!m) return null;
        var so = m.slice(1).map(Number);
        return so.every(function (n) { return n <= 255; }) ? so.join('.') : null;
    }

    function thanTuIp(ip) {
        var h = sha256(utf8('taodepzai|thiet-bi|ip:' + ip));
        var than = '';
        for (var i = 0; i < 10; i++) than += BANG_THIET_BI[layBit(h, i * 5, 5)];
        return than;
    }

    // === BỘ LƯU TRỮ & CHỮ KÝ CHỐNG SỬA LOCALSTORAGE ===
    var boNhoTam = new Map();
    var luu = {
        get: function (key) {
            try { return localStorage.getItem(key); }
            catch (_) { return boNhoTam.get(key) ?? null; }
        },
        set: function (key, value) {
            boNhoTam.set(key, String(value));
            try { localStorage.setItem(key, String(value)); } catch (_) {}
        },
        remove: function (key) {
            boNhoTam.delete(key);
            try { localStorage.removeItem(key); } catch (_) {}
        }
    };

    // Chữ ký HMAC nội bộ bảo vệ trạng thái nhiệm vụ khỏi việc sửa tay localStorage bằng F12
    function chuoiTrangThaiKy() {
        var phan = [
            luu.get('session_expire') || '',
            luu.get(PLAYER_NAME_KEY) || '',
            luu.get(PLAYER_NAME_SOURCE_KEY) || '0'
        ];
        DS_NV.forEach(function (nv) {
            phan.push(
                (luu.get('status' + nv.id) || 'idle') + ':' +
                (luu.get('completedAt' + nv.id) || '')
            );
        });
        return phan.join('|');
    }

    function tinhChuKyPhien() {
        return sangHex(hmacSha256(utf8(BI_MAT), utf8('tdz5|vault-sig|' + chuoiTrangThaiKy())).slice(0, 16));
    }

    function capNhatChuKyPhien() {
        luu.set(VAULT_SIG_KEY, tinhChuKyPhien());
    }

    function xacThucChuKyPhien() {
        var coTienTrinh = DS_NV.some(function (nv) { return (luu.get('status' + nv.id) || 'idle') === 'success'; });
        if (!coTienTrinh) return true;
        var sigLuu = luu.get(VAULT_SIG_KEY);
        if (!sigLuu) return false;
        return sigLuu === tinhChuKyPhien();
    }

    // === TRẠNG THÁI PHIÊN TRONG VAULT ===
    var thanThietBi = thanTuIp(IP_DU_PHONG);
    var dangLayIp = false;
    var lanLayIpCuoi = 0;
    var congVuaMo = null;
    var loiHenGio = new Map();

    async function layIp() {
        for (var i = 0; i < NGUON_IP.length; i++) {
            var hetGio;
            try {
                var huaHetGio = new Promise(function (_, loi) {
                    hetGio = setTimeout(function () { loi(new Error('timeout')); }, 7000);
                });
                var res = await Promise.race([fetch(NGUON_IP[i], { cache: 'no-store' }), huaHetGio]);
                var ip = res.ok ? chuanHoaIp(await res.text()) : null;
                if (ip) return ip;
            } catch (_) {}
            finally { clearTimeout(hetGio); }
        }
        return null;
    }

    async function capNhatIp(batBuoc) {
        if (dangLayIp || (!batBuoc && Date.now() - lanLayIpCuoi < 30000)) return;
        dangLayIp = true;
        lanLayIpCuoi = Date.now();
        var ip = await layIp();
        var cu = thanThietBi;
        thanThietBi = ip ? thanTuIp(ip) : (cu || thanTuIp(IP_DU_PHONG));
        dangLayIp = false;
        if (thanThietBi !== cu) guiTrangThai();
    }

    function trangThai(nv) { return luu.get('status' + nv.id) || 'idle'; }
    function daRoiTrang(nv) { return luu.get('leftAt' + nv.id) !== null; }
    function thoiGianHetHan() {
        var raw = luu.get('session_expire');
        return raw === null ? null : Number(raw);
    }

    function lanHoanThanhCuoi() {
        var cuoi = null;
        DS_NV.forEach(function (nv) {
            if (trangThai(nv) !== 'success') return;
            var raw = luu.get('completedAt' + nv.id);
            var time = raw === null ? NaN : Number(raw);
            if (Number.isFinite(time) && time > 0 && (!cuoi || time > cuoi.time)) {
                cuoi = { id: nv.id, time: time };
            }
        });
        return cuoi;
    }

    function layNonce() {
        var raw = luu.get(NONCE_KEY);
        if (raw && /^[0-9a-f]{32}$/.test(raw)) {
            return raw.match(/../g).map(function (h) { return parseInt(h, 16); });
        }
        var moi = taoNonce(16);
        luu.set(NONCE_KEY, sangHex(moi));
        return moi;
    }

    function laySoQuay() {
        var raw = luu.get(SO_QUAY_KEY);
        var so = Number(raw);
        if (raw !== null && raw !== '' && Number.isInteger(so) && so >= 0 && so <= 999) return so;
        var moi = soNgauNhien3();
        luu.set(SO_QUAY_KEY, moi);
        return moi;
    }

    function tenTuLink() { return luu.get(PLAYER_NAME_SOURCE_KEY) === '1'; }

    function resetPhien(lyDo) {
        DS_NV.forEach(function (nv) {
            luu.remove('status' + nv.id);
            luu.remove('startTime' + nv.id);
            luu.remove('leftAt' + nv.id);
            luu.remove('completedAt' + nv.id);
            clearTimeout(loiHenGio.get(nv.id));
            loiHenGio.delete(nv.id);
        });
        luu.remove('session_expire');
        luu.remove(SO_QUAY_KEY);
        luu.remove(NONCE_KEY);
        luu.remove(VAULT_SIG_KEY);
        congVuaMo = null;
        var toast = null;
        if (lyDo === 'manual') toast = { message: '🔄 Đã làm mới phiên và cả 4 cổng!', type: 'success' };
        else if (lyDo === 'expired') toast = { message: '⌛ Phiên 3 phút đã hết hạn. Các cổng đã được làm mới.', type: 'info' };
        else if (lyDo === 'tampered') toast = { message: '⚠ Phát hiện dữ liệu phiên không hợp lệ. Đã đặt lại các cổng.', type: 'error' };
        guiTrangThai(toast);
    }

    function kiemTraHanSuDung() {
        if (!xacThucChuKyPhien()) {
            resetPhien('tampered');
            return true;
        }
        var hetHan = thoiGianHetHan();
        if (hetHan !== null && (!Number.isFinite(hetHan) || Date.now() >= hetHan)) {
            resetPhien('expired');
            return true;
        }
        return false;
    }

    function taoKeyHienTai() {
        if (!xacThucChuKyPhien()) return '';
        var hetHan = thoiGianHetHan();
        if (hetHan === null || !Number.isFinite(hetHan) || Date.now() >= hetHan) return '';
        var duBon = DS_NV.every(function (nv) { return trangThai(nv) === 'success'; });
        var lanCuoi = lanHoanThanhCuoi();
        var ten = (luu.get(PLAYER_NAME_KEY) || '').trim();
        if (!duBon || !lanCuoi || !ten || !thanThietBi) return '';
        return taoMaDemo(ten, lanCuoi, laySoQuay(), dinhDangMaThietBi(thanThietBi), tenTuLink(), layNonce());
    }

    function dongGoiTrangThai(toast) {
        var ten = (luu.get(PLAYER_NAME_KEY) || '').trim();
        var tasks = {};
        DS_NV.forEach(function (nv) {
            tasks[nv.id] = {
                status: trangThai(nv),
                startTime: luu.get('startTime' + nv.id) ? Number(luu.get('startTime' + nv.id)) : null,
                completedAt: luu.get('completedAt' + nv.id) ? Number(luu.get('completedAt' + nv.id)) : null
            };
        });
        var hetHan = thoiGianHetHan();
        var soXong = DS_NV.filter(function (nv) { return trangThai(nv) === 'success'; }).length;
        var coMoc = !!lanHoanThanhCuoi();
        var moKhoa = soXong === DS_NV.length && !!ten && !!thanThietBi && coMoc &&
            hetHan !== null && Number.isFinite(hetHan) && Date.now() < hetHan;
        return {
            source: 'tdz-vault-v5',
            type: 'STATE',
            playerName: ten,
            tuRoblox: tenTuLink(),
            sessionExpire: hetHan,
            tasks: tasks,
            hasTimestamp: coMoc,
            hasDevice: !!thanThietBi,
            unlocked: moKhoa,
            key: moKhoa ? taoKeyHienTai() : '',
            toast: toast || null
        };
    }

    var dichOriginCuoi = '*';
    function guiTrangThai(toast) {
        try {
            window.parent.postMessage(dongGoiTrangThai(toast), dichOriginCuoi);
        } catch (_) {}
    }

    function batDauNhiemVu(nvId) {
        kiemTraHanSuDung();
        var nv = DS_NV.find(function (item) { return item.id === nvId; });
        if (!nv || trangThai(nv) === 'success') {
            guiTrangThai();
            return;
        }
        if (thoiGianHetHan() === null) luu.set('session_expire', Date.now() + THOI_GIAN_RESET);
        clearTimeout(loiHenGio.get(nv.id));
        luu.set('startTime' + nv.id, Date.now());
        luu.remove('leftAt' + nv.id);
        luu.remove('completedAt' + nv.id);
        luu.set('status' + nv.id, 'checking');
        congVuaMo = nv.id;
        capNhatChuKyPhien();
        guiTrangThai();
    }

    function ghiNhanRoiTrang() {
        if (!congVuaMo) return;
        var nv = DS_NV.find(function (item) { return item.id === congVuaMo; });
        if (nv && trangThai(nv) === 'checking' && !daRoiTrang(nv)) {
            luu.set('leftAt' + nv.id, Date.now());
        }
    }

    function henXoaLoi(nv) {
        clearTimeout(loiHenGio.get(nv.id));
        loiHenGio.set(nv.id, setTimeout(function () {
            if (trangThai(nv) === 'error') {
                luu.remove('status' + nv.id);
                luu.remove('startTime' + nv.id);
                capNhatChuKyPhien();
                guiTrangThai();
            }
            loiHenGio.delete(nv.id);
        }, 2500));
    }

    function kiemTraTienTrinhNhiemVu() {
        if (kiemTraHanSuDung()) return;
        var toast = null;
        var thayDoi = false;
        DS_NV.forEach(function (nv) {
            if (trangThai(nv) !== 'checking' || !daRoiTrang(nv)) return;
            var roiLuc = Number(luu.get('leftAt' + nv.id));
            var daQua = Date.now() - roiLuc;
            luu.remove('leftAt' + nv.id);
            if (Number.isFinite(roiLuc) && roiLuc > 0 && daQua >= THOI_GIAN_CHO_NV) {
                luu.set('status' + nv.id, 'success');
                luu.set('completedAt' + nv.id, Date.now());
                var conThieu = DS_NV.filter(function (item) { return trangThai(item) !== 'success'; }).length;
                var coTen = !!(luu.get(PLAYER_NAME_KEY) || '').trim();
                toast = {
                    message: conThieu === 0
                        ? (coTen ? '✓ Đã hoàn thành 4 nhiệm vụ. Key Free_v5_ đã sẵn sàng!' : '✓ Đã hoàn thành 4 nhiệm vụ. Hãy nhập tên để tạo key.')
                        : ('✓ Nhiệm vụ ' + nv.so + ' đã xong. Còn ' + conThieu + ' nhiệm vụ nữa.'),
                    type: 'success'
                };
            } else {
                luu.set('status' + nv.id, 'error');
                henXoaLoi(nv);
                toast = {
                    message: '⚠ Cổng ' + nv.so + ': hãy ở tab liên kết ít nhất 5 giây rồi thử lại.',
                    type: 'error'
                };
            }
            thayDoi = true;
        });
        congVuaMo = null;
        if (thayDoi) {
            capNhatChuKyPhien();
            guiTrangThai(toast);
        }
    }

    // Tự lắng nghe sự kiện chuyển tab ngay cả trên iframe
    document.addEventListener('visibilitychange', function () {
        if (document.visibilityState === 'hidden') ghiNhanRoiTrang();
        else { kiemTraTienTrinhNhiemVu(); capNhatIp(false); }
    });

    setInterval(function () {
        kiemTraHanSuDung();
    }, 1000);

    // Giao tiếp với Trang 1 qua postMessage
    window.addEventListener('message', function (event) {
        if (event.source !== window.parent) return;
        if (!nguonHopLe(event.origin)) return;
        var msg = event.data;
        if (!msg || msg.target !== 'tdz-vault-v5') return;
        if (event.origin && event.origin !== 'null') dichOriginCuoi = event.origin;

        var toast = null;

        if (msg.action === 'INIT') {
            var tenMaHoa = String(msg.mahoa || '').trim();
            var tenThuong = String(msg.ten || '').trim();

            if (thoiGianHetHan() === null) {
                resetPhien('');
            } else if (!kiemTraHanSuDung()) {
                DS_NV.forEach(function (nv) {
                    var batDau = luu.get('startTime' + nv.id);
                    if (trangThai(nv) === 'error' ||
                        (trangThai(nv) === 'checking' &&
                            (batDau === null || !Number.isFinite(Number(batDau)) || Number(batDau) <= 0))) {
                        luu.remove('status' + nv.id);
                        luu.remove('startTime' + nv.id);
                        luu.remove('leftAt' + nv.id);
                        luu.remove('completedAt' + nv.id);
                    }
                });
            }

            if (tenMaHoa) {
                var giai = giaiMaTen(tenMaHoa);
                if (giai) {
                    luu.set(PLAYER_NAME_KEY, giai);
                    luu.set(PLAYER_NAME_SOURCE_KEY, '1');
                } else {
                    toast = { message: '⚠ Link lấy key không hợp lệ hoặc đã hỏng. Hãy nhập tên thủ công.', type: 'error' };
                }
            } else if (tenThuong && tenThuong.length <= 32) {
                luu.set(PLAYER_NAME_KEY, tenThuong);
                luu.set(PLAYER_NAME_SOURCE_KEY, '0');
            }

            if (thoiGianHetHan() !== null) capNhatChuKyPhien();
            guiTrangThai(toast);
            if (thoiGianHetHan() !== null && document.visibilityState === 'visible') kiemTraTienTrinhNhiemVu();
            capNhatIp(true).catch(function () {});
            return;
        }

        if (msg.action === 'SET_NAME') {
            var tenMoi = String(msg.name || '').trim().slice(0, 32);
            if (tenMoi) luu.set(PLAYER_NAME_KEY, tenMoi);
            else luu.remove(PLAYER_NAME_KEY);
            luu.set(PLAYER_NAME_SOURCE_KEY, '0');
            capNhatChuKyPhien();
            guiTrangThai();
            return;
        }

        if (msg.action === 'START_TASK') {
            batDauNhiemVu(String(msg.taskId || ''));
            return;
        }

        if (msg.action === 'PAGE_LEAVE') {
            ghiNhanRoiTrang();
            return;
        }

        if (msg.action === 'PAGE_RETURN') {
            kiemTraTienTrinhNhiemVu();
            capNhatIp(false).catch(function () {});
            return;
        }

        if (msg.action === 'CHANGE_KEY') {
            if (kiemTraHanSuDung() || !lanHoanThanhCuoi()) return;
            luu.set(SO_QUAY_KEY, soNgauNhien3());
            luu.set(NONCE_KEY, sangHex(taoNonce(16)));
            guiTrangThai({ message: '🔄 Đã đổi key mới! Hãy sao chép key vừa hiện.', type: 'success' });
            return;
        }

        if (msg.action === 'RESET') {
            resetPhien('manual');
            return;
        }

        if (msg.action === 'SYNC') {
            if (!kiemTraHanSuDung()) guiTrangThai();
        }
    });

    // Trang 2 đang chạy đúng trong khung ẩn của Trang 1 -> cũng tự dọn sạch thẻ <script> trên DOM sau khi nạp xong
    try {
        var theSc = document.getElementsByTagName ? document.getElementsByTagName('script') : [];
        while (theSc && theSc.length > 0) {
            var s = theSc[0];
            if (s && s.parentNode) s.parentNode.removeChild(s);
            else break;
        }
    } catch (_) {}

    // Báo cho Trang 1 biết Vault đã sẵn sàng nhận INIT
    try {
        window.parent.postMessage({ source: 'tdz-vault-v5', type: 'READY' }, '*');
    } catch (_) {}
})();
`;

const obfuscated = JavaScriptObfuscator.obfuscate(vaultCoreSource, {
    compact: true,
    controlFlowFlattening: true,
    controlFlowFlatteningThreshold: 0.5,
    deadCodeInjection: true,
    deadCodeInjectionThreshold: 0.25,
    disableConsoleOutput: true,
    identifierNamesGenerator: 'hexadecimal',
    numbersToExpressions: true,
    selfDefending: true,
    simplify: true,
    splitStrings: true,
    splitStringsChunkLength: 7,
    stringArray: true,
    stringArrayCallsTransform: true,
    stringArrayEncoding: ['rc4'],
    stringArrayIndexShift: true,
    stringArrayRotate: true,
    stringArrayShuffle: true,
    stringArrayWrappersCount: 2,
    stringArrayWrappersChainedCalls: true,
    stringArrayWrappersType: 'function',
    stringArrayThreshold: 0.9,
    transformObjectKeys: true,
    unicodeEscapeSequence: false
}).getObfuscatedCode();

const vaultHtml = `<!DOCTYPE html>
<html lang="vi">
<head>
<meta charset="UTF-8">
<meta name="robots" content="noindex,nofollow">
<title>about:blank</title>
<style>html,body{margin:0;padding:0;width:100%;height:100%;background:#ffffff;overflow:hidden;}</style>
</head>
<body>
<script>${obfuscated}</script>
</body>
</html>
`;

const outPath = path.join(__dirname, '..', 'key-vault.html');
fs.writeFileSync(outPath, vaultHtml, 'utf8');
console.log(`Đã tạo key-vault.html (${vaultHtml.length} byte, đã mã hoá RC4 + Control Flow Flattening + bẫy màn hình trắng).`);
