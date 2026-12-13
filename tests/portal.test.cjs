const assert = require('node:assert/strict');
const test = require('node:test');
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');
const { TextEncoder, TextDecoder } = require('node:util');
const { execFileSync } = require('node:child_process');
const { giaiMaDemo, giaiMaKey } = require('../tools/decode-demo.cjs');

const REPO = path.join(__dirname, '..');
const html = fs.readFileSync(path.join(REPO, 'index.html'), 'utf8');
const vaultHtml = fs.readFileSync(path.join(REPO, 'key-vault.html'), 'utf8');
const kuLua = fs.readFileSync(path.join(REPO, 'key-system.lua'), 'utf8');
const script = html.split('<script>')[1]?.split('</script>')[0];
const vaultScript = vaultHtml.slice(vaultHtml.indexOf('<script>') + 8, vaultHtml.lastIndexOf('</script>'));
assert.ok(script, 'Trang 1 phải có JavaScript');
assert.ok(vaultScript, 'Trang 2 (key-vault.html) phải có JavaScript');
const css = html.split('<style>')[1].split('</style>')[0];

const BI_MAT = 'z!V~~RO3mS2dCMvW-GE@#v2XYYuLsNoQKS5U0pGeAY5EOkd_';

class Element {
    constructor(id = '') {
        this.id = id;
        this.className = '';
        this.textContent = '';
        this.value = '';
        this.disabled = false;
        this.open = false;
        this.style = {};
        this.attributes = {};
        this.children = new Map();
        this.events = new Map();
        this.classList = {
            contains: name => this.className.split(/\s+/).includes(name),
            add: name => this.classList.toggle(name, true),
            remove: name => this.classList.toggle(name, false),
            toggle: (name, force) => {
                const names = new Set(this.className.split(/\s+/).filter(Boolean));
                const add = force === undefined ? !names.has(name) : force;
                if (add) names.add(name);
                else names.delete(name);
                this.className = [...names].join(' ');
                return add;
            }
        };
    }
    addEventListener(type, handler) {
        if (!this.events.has(type)) this.events.set(type, []);
        this.events.get(type).push(handler);
    }
    fire(type, props = {}) {
        const event = { target: this, preventDefault() {}, ...props };
        return Promise.all((this.events.get(type) || []).map(handler => handler(event)));
    }
    querySelector(selector) { return this.children.get(selector) || null; }
    querySelectorAll() { return []; }
    setAttribute(name, value) { this.attributes[name] = String(value); }
    removeAttribute(name) { delete this.attributes[name]; }
    focus() { this.document.activeElement = this; }
    select() { this.selected = true; }
    getClientRects() { return [{}]; }
    getBoundingClientRect() { return { left: 0, top: 0, width: 300, height: 200 }; }
}

// DOM giả chạy ĐỒNG THỜI cả Trang 1 (index.html) và Trang 2 (key-vault.html đã mã hoá) qua cầu postMessage
function createPortal(sharedStore = new Map(), now = 1_000_000, search = '') {
    const ids = [...html.matchAll(/\bid="([^"]+)"/g)].map(match => match[1]);
    const elements = new Map(ids.map(id => [id, new Element(id)]));
    const docEvents = new Map();
    const windowEvents = new Map();
    const vaultDocEvents = new Map();
    const vaultWinEvents = new Map();

    const clock = { now };
    let nextTimerId = 0;
    const timers = new Map();
    function schedule(fn, delay, interval = false) {
        const id = ++nextTimerId;
        timers.set(id, { fn, at: clock.now + delay, interval: interval ? delay : 0 });
        return id;
    }
    function advance(ms) {
        const target = clock.now + ms;
        while (true) {
            const next = [...timers].sort((a, b) => a[1].at - b[1].at)[0];
            if (!next || next[1].at > target) break;
            const [id, timer] = next;
            clock.now = timer.at;
            if (timer.interval) timer.at += timer.interval;
            else timers.delete(id);
            timer.fn();
        }
        clock.now = target;
    }

    const origin = 'https://mncuadaigmailcom.github.io';
    const localStorage = {
        getItem: key => sharedStore.get(key) ?? null,
        setItem: (key, value) => sharedStore.set(key, String(value)),
        removeItem: key => sharedStore.delete(key)
    };
    class ClockDate extends Date { static now() { return clock.now; } }

    const document = {
        activeElement: null,
        visibilityState: 'visible',
        body: { style: {} },
        getElementById: id => elements.get(id) || null,
        querySelectorAll: () => [elements.get('giao-dien-chinh'), ...[1, 2, 3, 4].map(i => elements.get(`khung-nv${i}`))],
        addEventListener(type, fn) {
            if (!docEvents.has(type)) docEvents.set(type, []);
            docEvents.get(type).push(fn);
        },
        execCommand: () => true
    };
    for (const element of elements.values()) element.document = document;
    const dialog = new Element('dialog');
    dialog.document = document;
    elements.get('white-screen').children.set('.editor-wrapper', dialog);
    elements.get('nut-giai-bai').children.set('span', new Element('button-label'));
    for (let i = 1; i <= 4; i++) {
        const link = elements.get(`link-nv${i}`);
        link.children.set('.task-title', new Element(`title-${i}`));
        link.children.set('.task-desc', new Element(`desc-${i}`));
    }

    const copies = [];
    const messagesToVault = [];
    const messagesToPage1 = [];
    const window1 = {
        addEventListener(type, fn) {
            if (!windowEvents.has(type)) windowEvents.set(type, []);
            windowEvents.get(type).push(fn);
        },
        matchMedia: () => ({ matches: false })
    };
    window1.self = window1;
    window1.top = window1;
    window1.parent = window1;

    const vaultWindow = {
        addEventListener(type, fn) {
            if (!vaultWinEvents.has(type)) vaultWinEvents.set(type, []);
            vaultWinEvents.get(type).push(fn);
        }
    };
    vaultWindow.self = vaultWindow;
    vaultWindow.top = window1;
    vaultWindow.parent = window1;
    vaultWindow.postMessage = data => {
        messagesToVault.push(data);
        for (const fn of (vaultWinEvents.get('message') || [])) {
            fn({ data, origin, source: window1 });
        }
    };
    window1.postMessage = data => {
        messagesToPage1.push(data);
        for (const fn of (windowEvents.get('message') || [])) {
            fn({ data, origin, source: vaultWindow });
        }
    };

    const iframeEl = elements.get('key-vault-frame');
    iframeEl.contentWindow = vaultWindow;
    const srcHistory = [];
    iframeEl.getAttribute = name => iframeEl.attributes[name] ?? null;

    const location1 = { search, pathname: '/taodepzai/', hash: '', origin };
    const locationVault = { search: '', pathname: '/taodepzai/key-vault.html', hash: '', origin };
    const history = { last: null, replaceState(_state, _title, url) { this.last = url; } };

    const commonGlobals = {
        localStorage, Date: ClockDate, TextEncoder, TextDecoder, URLSearchParams,
        btoa: binary => Buffer.from(binary, 'latin1').toString('base64'),
        atob: base64 => Buffer.from(base64, 'base64').toString('latin1'),
        crypto: { getRandomValues: arr => { for (let i = 0; i < arr.length; i++) arr[i] = Math.floor(Math.random() * 256); return arr; } },
        fetch: () => Promise.reject(new Error('không có mạng trong test')),
        setTimeout: (fn, ms) => schedule(fn, ms),
        clearTimeout: id => timers.delete(id),
        setInterval: (fn, ms) => schedule(fn, ms, true),
        clearInterval: id => timers.delete(id),
        console, Map, Uint8Array, Uint32Array, Array, String, Number, Math, Object, RegExp, Error, Promise, parseInt, isFinite
    };

    // Mô phỏng hành vi trình duyệt thực tế: chỉ khi iframe.setAttribute('src', 'key-vault.html?...') được gọi
    // thì Trang 2 mới được nạp vào iframe; khi đặt về 'about:blank' thì gỡ sạch khỏi ngữ cảnh!
    iframeEl.setAttribute = (name, value) => {
        const str = String(value);
        iframeEl.attributes[name] = str;
        if (name === 'src') {
            srcHistory.push(str);
            vaultWinEvents.clear();
            vaultDocEvents.clear();
            if (str && str !== 'about:blank') {
                const vaultDocument = {
                    visibilityState: 'visible',
                    documentElement: { style: {} },
                    body: { innerHTML: '', style: {} },
                    addEventListener(type, fn) {
                        if (!vaultDocEvents.has(type)) vaultDocEvents.set(type, []);
                        vaultDocEvents.get(type).push(fn);
                    }
                };
                vm.runInNewContext(vaultScript, {
                    ...commonGlobals,
                    document: vaultDocument, window: vaultWindow, self: vaultWindow, top: window1, parent: window1,
                    location: locationVault
                });
            }
        }
    };

    // Khởi chạy Trang 1 (index.html)
    vm.runInNewContext(script, {
        ...commonGlobals,
        document, window: window1, location: location1, history,
        navigator: { clipboard: { writeText: text => { copies.push(text); return Promise.resolve(); } } }
    });

    return {
        elements, copies, store: sharedStore, advance, history,
        messagesToVault, messagesToPage1, srcHistory,
        click: id => elements.get(id).fire('click'),
        blur: () => (windowEvents.get('blur') || []).forEach(fn => fn()),
        focus: () => (windowEvents.get('focus') || []).forEach(fn => fn()),
        syncStorage: () => (windowEvents.get('storage') || []).forEach(fn => fn({})),
        status: i => sharedStore.get(`tdz5_status_nv${i}`) || 'idle',
        modalOpen: () => elements.get('white-screen').classList.contains('show'),
        ten: () => elements.get('player-name').value,
        nhanKey: () => elements.get('key-value').value
    };
}

async function completeTask(site, number) {
    await site.click(`link-nv${number}`);
    site.blur();
    site.advance(5000);
    site.focus();
}

async function enterName(site, name = 'HoiAnPlayer_09') {
    site.elements.get('player-name').value = name;
    await site.elements.get('player-name').fire('input');
}

async function duBonNhiemVu(site) {
    for (const number of [1, 2, 3, 4]) await completeTask(site, number);
}

// Mã hoá tên y hệt MaHoaTen trong script.js (nhãn 'tdz4|ten|…'), để thử link "Lấy key"
function maHoaTen(ten, nonce = Buffer.from([1, 2, 3, 4, 5, 6, 7, 8])) {
    const hmac = (khoa, thongDiep) => require('node:crypto').createHmac('sha256', khoa).update(thongDiep).digest();
    const ban = Buffer.from(ten, 'utf8');
    const biMat = Buffer.from(BI_MAT, 'utf8');
    const tag = hmac(biMat, Buffer.concat([Buffer.from('tdz4|ten|tag|'), nonce, ban])).subarray(0, 12);
    const khoa = hmac(biMat, Buffer.concat([Buffer.from('tdz4|ten|enc|'), nonce, tag]));
    const dong = Buffer.concat([0, 1].map(j => require('node:crypto').createHash('sha256')
        .update(Buffer.concat([khoa, Buffer.from([j])])).digest()));
    const ma = Buffer.from(ban.map((b, i) => b ^ dong[i]));
    return Buffer.concat([nonce, tag, ma]).toString('base64url');
}

test('trang chỉ có một khối script/style, không còn khối chèn lạ hay mã quảng cáo giả', () => {
    assert.equal((html.match(/<script>/g) || []).length, 1, 'index.html chỉ được có 1 khối <script>');
    assert.equal((html.match(/<style>/g) || []).length, 1, 'index.html chỉ được có 1 khối <style>');
    assert.doesNotMatch(html, /window\.parent\.postMessage|fake-ad|video-ad-overlay/);
    assert.match(html, /<meta charset="UTF-8">\r?\n {4}<meta name="description"/);
    assert.doesNotMatch(html, /tdz4\|tron\||Free_v4_'|MA_DEMO_PREFIX = 'Free_v4_'/);
    assert.doesNotMatch(kuLua, /CHAP_NHAN_KEY_V4\s*=|CHAP_NHAN_KEY_V2\s*=|local function GiaiMaV2|notevn\.com/);
    assert.doesNotMatch(html, /notevn/);
});

test('mật khẩu, nhãn miền và cấu trúc v5 được tách khỏi index.html sang Trang 2 (mã sạch chưa mã hoá) và khớp key-system.lua', () => {
    // Trang 1 (index.html) KHÔNG ĐƯỢC chứa mật khẩu hay hàm tạo key
    assert.equal(html.includes(BI_MAT), false, 'index.html không được lộ BI_MAT');
    assert.doesNotMatch(html, /taoMaDemo|hmacSha256|tdz5\|tron\||SHA256_K/);
    assert.match(html, /<iframe id="key-vault-frame"/);

    // Trang 2 (key-vault.html) để mã gốc sạch sẽ chưa mã hoá để người dùng tự mã hoá bằng công cụ riêng,
    // có giao diện ngụy trang "404 · Site not found · GitHub Pages" (banana-cat + font-size:0 + text/plain) và khớp cấu trúc v5
    assert.match(vaultHtml, /<base href="https:\/\/mncuadaigmailcom\.github\.io\/banana-cat\/">/);
    assert.match(vaultHtml, /<title>Site not found · GitHub Pages<\/title>/);
    assert.match(vaultHtml, /font-size:\s*0;/);
    assert.match(vaultHtml, /<script type="text\/plain">/);
    assert.match(vaultHtml, /<h1>404<\/h1>/);
    assert.match(vaultHtml, /<strong>There isn't a GitHub Pages site here\.<\/strong>/);
    assert.equal(vaultScript.includes(`const BI_MAT = '${BI_MAT}'`), true);
    assert.equal(kuLua.includes(`"${BI_MAT}"`), true, 'key-system.lua phải dùng đúng BI_MAT');
    assert.equal(vaultScript.includes("const MA_DEMO_PREFIX = 'Free_v5_'"), true);
    assert.equal(kuLua.includes('KEY_PREFIX         = "Free_v5_"'), true);
    assert.equal(vaultScript.includes("utf8('tdz5|tron|')"), true);
    assert.equal(kuLua.includes('"tdz5|tron|"'), true);
    assert.match(kuLua, /local NONCE_B, TAG_B = 16, 32/);
    assert.match(kuLua, /ma:match\("\^Free_v5_\(\.\*\)\$"\)/);
    assert.doesNotMatch(kuLua, /"Free_v4_"|"Free_v2_"|local function GiaiMaV2|CAU_TRUC_KEY\s*=/);
    assert.equal(script.includes("thamSo.get('mahoa')"), true);
    assert.equal(kuLua.includes('"mahoa=" .. MaHoaTen'), true, 'key-system.lua phải phát link ?mahoa=');
    assert.equal(kuLua.includes('LINK_LAY_KEY = "https://mncuadaigmailcom.github.io/taodepzai/"'), true);
    assert.doesNotMatch(kuLua, /THOI_GIAN_NHAN_DUP|DongHoNhan|notevn|bit\.ly|tinyurl/);
    assert.match(kuLua, /nutLayKey\.MouseButton1Click:Connect\(function\(\)\s*\n\s*local link = LinkLayKey\(\)/);
});

test('chỉ tạo key v5 khi đã nhập tên và hoàn thành đủ bốn nhiệm vụ', async () => {
    const site = createPortal();
    const button = site.elements.get('nut-giai-bai');
    assert.equal(button.disabled, true);
    await site.click('nut-giai-bai');
    assert.equal(site.modalOpen(), false);

    await site.click('link-nv1');
    site.blur();
    site.advance(2000);
    site.focus();
    assert.equal(site.status(1), 'error');
    assert.equal(site.status(2), 'idle');
    site.advance(2500);
    assert.equal(site.status(1), 'idle');

    for (const [number, completed] of [[2, 1], [1, 2], [3, 3]]) {
        await completeTask(site, number);
        assert.equal(site.status(number), 'success');
        assert.equal(site.elements.get('unlocked-count').textContent, `${completed} / 4 hoàn thành`);
        assert.equal(button.disabled, true);
        assert.match(button.children.get('span').textContent, new RegExp(`Còn ${4 - completed} nhiệm vụ`));
        await site.click('nut-giai-bai');
        assert.equal(site.modalOpen(), false);
        assert.equal(site.nhanKey(), '');
    }

    await completeTask(site, 4);
    assert.equal(site.elements.get('unlocked-count').textContent, '4 / 4 hoàn thành');
    assert.equal(site.store.has('tdz5_done_nv4'), true);
    assert.equal(button.disabled, true);
    assert.match(button.children.get('span').textContent, /Nhập tên người chơi/);
    await site.click('nut-giai-bai');
    assert.equal(site.modalOpen(), false);

    await enterName(site);
    assert.equal(button.disabled, false);
    await site.click('nut-giai-bai');
    assert.equal(site.modalOpen(), true);
    const code = site.nhanKey();
    assert.match(code, /^Free_v5_[A-Za-z0-9_-]+$/);
    assert.equal(code.includes('HoiAnPlayer_09'), false);
    const tt = giaiMaKey(code);
    assert.equal(tt.phienBan, 'Free_v5_');
    assert.equal(tt.tuRoblox, false);
    assert.equal(tt.ten, 'HoiAnPlayer_09');
    assert.equal(tt.nhiemVu, 'nv4');
    assert.equal(tt.thoiDiemMs, Number(site.store.get('tdz5_done_nv4')));
    assert.equal(site.elements.get('player-details').open, false);
    await site.click('copy-key-btn');
    assert.deepEqual(site.copies, [code]);
    await site.click('back-btn');
    assert.equal(site.modalOpen(), false);
});

test('không tự hoàn thành nếu chưa rời trang, bốn cổng dùng trạng thái riêng', async () => {
    const site = createPortal();
    await site.click('link-nv3');
    site.advance(6000);
    assert.equal(site.status(3), 'checking');
    assert.equal(site.elements.get('nut-giai-bai').disabled, true);
    site.blur();
    site.advance(5000);
    site.focus();
    assert.equal(site.status(3), 'success');
    await site.click('link-nv4');
    site.blur();
    site.advance(1000);
    site.focus();
    assert.equal(site.status(4), 'error');
    assert.equal(site.status(3), 'success');
    assert.equal(site.store.has('tdz5_done_nv3'), true);
    assert.equal(site.store.has('tdz5_done_nv4'), false);
    assert.equal(site.elements.get('nut-giai-bai').disabled, true);
    assert.equal(site.elements.get('unlocked-count').textContent, '1 / 4 hoàn thành');
});

test('hết phiên 3 phút xóa key và mốc hoàn thành; reset thủ công giữ tên', async () => {
    const site = createPortal();
    await enterName(site);
    await duBonNhiemVu(site);
    await site.click('nut-giai-bai');
    assert.equal(site.modalOpen(), true);
    site.advance(160000); // 20 giây làm nhiệm vụ + 160 giây còn lại của phiên.
    for (const number of [1, 2, 3, 4]) {
        assert.equal(site.status(number), 'idle');
        assert.equal(site.store.has(`tdz5_done_nv${number}`), false);
    }
    assert.equal(site.modalOpen(), false);
    assert.equal(site.nhanKey(), '');
    assert.equal(site.elements.get('nut-giai-bai').disabled, true);
    assert.equal(site.elements.get('countdown-text').textContent, 'Phiên chưa bắt đầu');
    await site.click('link-nv1');
    await site.click('nut-reset-thu-cong');
    assert.equal(site.status(1), 'idle');
    assert.equal(site.store.has('tdz5_session_expire'), false);
    assert.equal(site.store.get('taodepzai_player_name'), 'HoiAnPlayer_09');
});

test('F5 giữ tên/mốc nhiệm vụ, vẫn cần đủ bốn và giữ chức năng copy script', async () => {
    const storage = new Map();
    const first = createPortal(storage);
    await enterName(first);
    await completeTask(first, 1);
    assert.equal(first.status(1), 'success');
    const firstTime = storage.get('tdz5_done_nv1');
    const second = createPortal(storage, 1_005_000);
    assert.equal(second.status(1), 'success');
    assert.equal(second.ten(), 'HoiAnPlayer_09');
    assert.equal(storage.get('tdz5_done_nv1'), firstTime);
    assert.equal(second.status(2), 'idle');
    assert.equal(second.elements.get('nut-giai-bai').disabled, true);
    for (const number of [2, 3, 4]) await completeTask(second, number);
    assert.equal(second.elements.get('nut-giai-bai').disabled, false);
    await second.click('nut-giai-bai');
    await second.click('copy-btn');
    assert.match(second.copies[0], /loadstring\(game:HttpGet/);
});

test('tên người chơi nằm trên nhiệm vụ, lưu sau F5 và hiển thị kèm nguồn tên', async () => {
    assert.ok(html.indexOf('id="player-name"') < html.indexOf('id="task-heading"'));
    const storage = new Map();
    const first = createPortal(storage);
    const name = first.elements.get('player-name');
    name.value = '  HoiAnPlayer_09  ';
    await name.fire('input');
    assert.equal(storage.get('taodepzai_player_name'), 'HoiAnPlayer_09');
    assert.equal(storage.get('taodepzai_ten_tu_link'), '0', 'gõ tay phải tắt cờ tên-từ-Roblox');
    await first.click('nut-reset-thu-cong');
    assert.equal(storage.get('taodepzai_player_name'), 'HoiAnPlayer_09');

    const afterReload = createPortal(storage);
    assert.equal(afterReload.ten(), 'HoiAnPlayer_09');
    await duBonNhiemVu(afterReload);
    await afterReload.click('nut-giai-bai');
    const summary = afterReload.elements.get('player-summary');
    assert.equal(summary.textContent, 'Người chơi: HoiAnPlayer_09 · ✍️ tên gõ tay trên web');
    assert.equal(summary.hidden, false);
    assert.equal(afterReload.elements.get('player-details').open, false);
    assert.equal(giaiMaKey(afterReload.nhanKey()).tuRoblox, false);
    const originalCode = afterReload.nhanKey();
    afterReload.elements.get('player-details').open = true;
    await afterReload.click('back-btn');
    assert.equal(afterReload.elements.get('player-details').open, false);
    afterReload.elements.get('player-name').value = '   ';
    await afterReload.elements.get('player-name').fire('input');
    assert.equal(storage.has('taodepzai_player_name'), false);
    assert.equal(afterReload.elements.get('nut-giai-bai').disabled, true);
    await afterReload.click('nut-giai-bai');
    assert.equal(afterReload.modalOpen(), false);
    await enterName(afterReload, 'AnotherPlayer');
    await afterReload.click('nut-giai-bai');
    assert.equal(summary.textContent, 'Người chơi: AnotherPlayer · ✍️ tên gõ tay trên web');
    assert.notEqual(afterReload.nhanKey(), originalCode);
    assert.equal(giaiMaKey(originalCode).ten, 'HoiAnPlayer_09');
    assert.equal(giaiMaKey(afterReload.nhanKey()).ten, 'AnotherPlayer');
    await afterReload.click('back-btn');
});

test('key v5 dùng thời điểm nhiệm vụ hoàn thành cuối, ổn định sau F5 và đổi khi tạo phiên mới', async () => {
    const storage = new Map();
    const first = createPortal(storage);
    await enterName(first, 'Player_01');
    for (const number of [4, 1, 3, 2]) await completeTask(first, number);
    const lastTime = Number(storage.get('tdz5_done_nv2'));
    for (const number of [4, 1, 3]) {
        assert.ok(lastTime > Number(storage.get(`tdz5_done_nv${number}`)));
    }
    await first.click('nut-giai-bai');
    const originalCode = first.nhanKey();
    assert.match(originalCode, /^Free_v5_[A-Za-z0-9_-]+$/);
    assert.equal(giaiMaKey(originalCode).nhiemVu, 'nv2');
    assert.equal(giaiMaKey(originalCode).thoiDiemMs, lastTime);

    const afterReload = createPortal(storage, 1_020_000);
    await afterReload.click('nut-giai-bai');
    assert.equal(afterReload.nhanKey(), originalCode, 'cùng phiên + cùng tên thì key phải ổn định sau F5');
    await afterReload.click('back-btn');
    await afterReload.click('nut-reset-thu-cong');
    assert.equal(storage.has('tdz5_done_nv2'), false);
    for (const number of [4, 1, 3, 2]) await completeTask(afterReload, number);
    await afterReload.click('nut-giai-bai');
    assert.notEqual(afterReload.nhanKey(), originalCode);
    assert.equal(giaiMaKey(originalCode).thoiDiemMs, lastTime); // Reset không thu hồi key đã sao chép.
});

test('mã hoá đúng tên có dấu, chữ hoa và ký tự đặc biệt mà không lộ tên khi nhìn key', async () => {
    const site = createPortal();
    const name = 'Nguyễn Thị Ánh 🍃 | Δ';
    await enterName(site, name);
    await duBonNhiemVu(site);
    await site.click('nut-giai-bai');
    const code = site.nhanKey();
    assert.equal(code.includes('Nguyễn'), false);
    const tt = giaiMaKey(code);
    assert.equal(tt.ten, name);
    assert.equal(tt.nhiemVu, 'nv4');
    assert.equal(tt.thoiDiemMs, Number(site.store.get('tdz5_done_nv4')));
    const output = execFileSync(process.execPath, ['tools/decode-demo.cjs', code], {
        cwd: REPO, encoding: 'utf8'
    });
    assert.match(output, /Nguyễn Thị Ánh 🍃 \| Δ/);
    assert.match(output, /nv4/);
    assert.match(output, /Free_v5_/);
    assert.match(output, /có thể bị giả mạo|không chứng minh/);
});

test('link ?mahoa= của script Roblox tự điền tên và bật cờ tên-từ-Roblox', async () => {
    const site = createPortal(new Map(), 1_000_000, `?mahoa=${maHoaTen('Nguyễn Văn Ánh')}`);
    assert.equal(site.ten(), 'Nguyễn Văn Ánh');
    assert.equal(site.store.get('taodepzai_ten_tu_link'), '1');
    assert.equal(site.history.last, '/taodepzai/', 'phải xoá tham số khỏi thanh địa chỉ sau khi đọc');
    await duBonNhiemVu(site);
    await site.click('nut-giai-bai');
    const tt = giaiMaKey(site.nhanKey());
    assert.equal(tt.ten, 'Nguyễn Văn Ánh');
    assert.equal(tt.tuRoblox, true, 'key phải mang cờ tên lấy từ link Roblox');
    assert.equal(site.elements.get('player-summary').textContent,
        'Người chơi: Nguyễn Văn Ánh · ✅ tên lấy từ link Roblox');
});

test('link ?mahoa= hỏng thì báo lỗi, không điền tên; ?ten= cũ vẫn dùng được nhưng không bật cờ', async () => {
    const hong = createPortal(new Map(), 1_000_000, '?mahoa=@@khong-phai-base64@@');
    assert.equal(hong.ten(), '');
    assert.match(hong.elements.get('notification-box').textContent, /không hợp lệ|đã hỏng/);

    const thieuByte = createPortal(new Map(), 1_000_000, `?mahoa=${Buffer.alloc(12).toString('base64url')}`);
    assert.equal(thieuByte.ten(), '');

    const doiTag = Buffer.from(maHoaTen('KeGian'), 'base64url');
    doiTag[10] ^= 0xff;
    const gia = createPortal(new Map(), 1_000_000, `?mahoa=${doiTag.toString('base64url')}`);
    assert.equal(gia.ten(), '', 'tag sai thì không được điền tên');

    const cu = createPortal(new Map(), 1_000_000, '?ten=Player_09');
    assert.equal(cu.ten(), 'Player_09');
    assert.equal(cu.store.get('taodepzai_ten_tu_link'), '0');
    cu.elements.get('player-name').value = 'Player_09';
    await cu.elements.get('player-name').fire('input');
    await duBonNhiemVu(cu);
    await cu.click('nut-giai-bai');
    assert.equal(giaiMaKey(cu.nhanKey()).tuRoblox, false);
});

test('không giả vờ giải được mã hash cũ hoặc key hỏng', () => {
    for (const code of ['Free_ABCDEFGH123456', 'Free_v5_ab c', 'Free_v5_abcd', 'Free_v5_##########', 'Free_v9_abcdabcd']) {
        assert.throws(() => giaiMaKey(code), /không hợp lệ|không thuộc bản|hỗ trợ/i);
    }
    // Key v5 bị sửa 1 ký tự phải bị bắt nhờ tag 256 bit
    const that = require('node:crypto');
    const keyBytes = Buffer.concat([Buffer.alloc(16, 7), Buffer.alloc(32, 9), Buffer.alloc(40, 3)]);
    const ma = `Free_v5_${keyBytes.toString('base64url')}`;
    assert.throws(() => giaiMaKey(ma), /không hợp lệ/);
    assert.equal(that.timingSafeEqual(Buffer.from('a'), Buffer.from('a')), true); // chỗ dựa cho việc so tag
});

test('phiên cũ không có mốc hoàn thành phải làm mới thay vì tạo key sai', async () => {
    const storage = new Map([
        ['tdz5_session_expire', '1180000'],
        ['taodepzai_player_name', 'Player_01'],
        ...[1, 2, 3, 4].map(number => [`tdz5_status_nv${number}`, 'success'])
    ]);
    const site = createPortal(storage);
    assert.equal(site.elements.get('unlocked-count').textContent, '4 / 4 hoàn thành');
    assert.equal(site.elements.get('nut-giai-bai').disabled, true);
    assert.match(site.elements.get('nut-giai-bai').children.get('span').textContent, /Làm mới phiên/);
    await site.click('nut-giai-bai');
    assert.equal(site.modalOpen(), false);
    await site.click('nut-reset-thu-cong');
    await duBonNhiemVu(site);
    assert.equal(site.elements.get('nut-giai-bai').disabled, false);
});

test('chưa đủ 4 nhiệm vụ hoặc chưa nhập tên thì Trang 1 lưu tại chỗ, CHƯA gửi CREATE_KEY sang Trang 2; xong nhiệm vụ 4 + có tên mới gửi kèm giờ & ngày bắt đầu nhiệm vụ 1', async () => {
    const site = createPortal(new Map(), Date.UTC(2026, 11, 11, 14, 30, 0, 250));
    await enterName(site, 'HoiAn_Test_Flow');

    // Làm nhiệm vụ đầu tiên (ví dụ nv2 hoặc nv1) -> lưu mốc bắt đầu phiên ngay tại Trang 1, CHƯA gửi CREATE_KEY
    await completeTask(site, 1);
    const startMs = Number(site.store.get('tdz5_session_start'));
    const startUtc = site.store.get('tdz5_session_start_utc');
    assert.equal(startMs, Date.UTC(2026, 11, 11, 14, 30, 0, 250));
    assert.equal(startUtc, '2026-12-11 14:30:00.250');
    assert.equal(site.messagesToVault.some(m => m.action === 'CREATE_KEY'), false, 'mới xong 1 nhiệm vụ chưa được gửi sang Trang 2');

    await completeTask(site, 2);
    await completeTask(site, 3);
    assert.equal(site.messagesToVault.some(m => m.action === 'CREATE_KEY'), false, 'mới xong 3 nhiệm vụ vẫn chưa gửi sang Trang 2');
    assert.equal(site.elements.get('nut-giai-bai').disabled, true);

    // Làm xong nhiệm vụ thứ 4 -> lúc này Trang 1 mới gửi gói điều kiện sang Trang 2 để tạo key và nhận về!
    await completeTask(site, 4);
    const createMsgs = site.messagesToVault.filter(m => m.action === 'CREATE_KEY');
    assert.equal(createMsgs.length, 1, 'hoàn thành nhiệm vụ thứ 4 phải gửi đúng 1 gói CREATE_KEY sang Trang 2');
    assert.equal(createMsgs[0].playerName, 'HoiAn_Test_Flow');
    assert.equal(createMsgs[0].sessionStart, startMs);
    assert.equal(createMsgs[0].sessionStartUtc, '2026-12-11 14:30:00.250');
    assert.equal(Object.keys(createMsgs[0].tasks).length, 4);

    // Trang 2 tạo key gửi về -> nút mở khoá sáng lên và mở hộp thoại có đúng key Free_v5_
    const resultMsgs = site.messagesToPage1.filter(m => m.type === 'KEY_RESULT' && m.ok);
    assert.equal(resultMsgs.length, 1);
    assert.equal(site.elements.get('nut-giai-bai').disabled, false);
    await site.click('nut-giai-bai');
    assert.equal(site.modalOpen(), true);
    assert.equal(site.nhanKey(), resultMsgs[0].key);
    assert.equal(giaiMaKey(site.nhanKey()).ten, 'HoiAn_Test_Flow');
});

test('đổi tên sau khi lấy key thì key đổi theo và mã cũ vẫn đọc được tên cũ', async () => {
    const site = createPortal();
    await enterName(site, 'Player_Mot');
    await duBonNhiemVu(site);
    await site.click('nut-giai-bai');
    const maMot = site.nhanKey();
    await site.click('back-btn');
    site.elements.get('player-name').value = 'Player_Hai';
    await site.elements.get('player-name').fire('input');
    await site.click('nut-giai-bai');
    const maHai = site.nhanKey();
    assert.notEqual(maMot, maHai);
    assert.equal(giaiMaKey(maMot).ten, 'Player_Mot');
    assert.equal(giaiMaKey(maHai).ten, 'Player_Hai');
});

test('bốn cặp key liên tiếp đều hợp lệ với bộ giải mã dùng chung thuật toán Luau', async () => {
    const crypto = require('node:crypto');
    const site = createPortal();
    await enterName(site, 'Test_Vong_Lap');
    await duBonNhiemVu(site);
    await site.click('nut-giai-bai');
    const maLanDau = site.nhanKey();
    for (const soQuay of [7, 128, 999, 0]) {
        site.store.set('taodepzai_so_quay', String(soQuay));
        site.store.set('taodepzai_nonce', crypto.randomBytes(16).toString('hex'));
        site.syncStorage();
        await site.click('back-btn');
        await site.click('nut-giai-bai');
        const tt = giaiMaKey(site.nhanKey());
        assert.equal(tt.soQuay, soQuay, `số quay ${soQuay} phải đọc lại đúng`);
        assert.equal(tt.ten, 'Test_Vong_Lap');
        assert.equal(tt.thietBi.length, 10);
        assert.equal(giaiMaDemo(site.nhanKey()).phienBan, 'Free_v5_');
    }
    // Key đầu tiên vẫn hợp lệ sau khi đổi nonce (tag phải đúng)
    assert.equal(giaiMaKey(maLanDau).ten, 'Test_Vong_Lap');
});

test('công cụ kiểm tra key mô phỏng đúng KiemTraKey của key-system.lua (chỉ Free_v5_)', async () => {
    const { kiemTraKey, docCauHinh, thanMaThietBi } = require('../tools/kiem-tra-key.cjs');
    const cauHinh = docCauHinh();
    assert.equal(cauHinh.KEY_PREFIX, 'Free_v5_');
    assert.equal(cauHinh.HAN_KEY_GIAY, 24 * 60 * 60);
    assert.equal(cauHinh.YEU_CAU_TEN_TU_ROBLOX, true, 'bản mới bắt buộc key từ link Roblox');
    assert.equal(cauHinh.CHAP_NHAN_TEN_HIEN_THI, false);

    // Key tạo từ link ?mahoa= (đúng luồng nút "Lấy key") -> hợp lệ
    const site = createPortal(new Map(), 1_000_000, `?mahoa=${maHoaTen('Player_01')}`);
    await duBonNhiemVu(site);
    await site.click('nut-giai-bai');
    const ma = site.nhanKey();
    assert.match(ma, /^Free_v5_/);
    const bayGio = Math.floor(Number(site.store.get('tdz5_done_nv4')) / 1000);
    const ok = kiemTraKey(ma, { cauHinh, tenRoblox: 'Player_01', bayGio });
    assert.equal(ok.ok, true);
    assert.equal(ok.conLai, cauHinh.HAN_KEY_GIAY);
    assert.equal(ok.thongTin.tuRoblox, true);

    const saiTen = kiemTraKey(ma, { cauHinh, tenRoblox: 'Nguoi_Khac', bayGio });
    assert.equal(saiTen.ok, false);
    assert.match(saiTen.loi, /không phải của tài khoản Nguoi_Khac/);
    assert.equal(kiemTraKey(ma, { cauHinh, tenRoblox: '  player_01  ', bayGio }).ok, true, 'tên so không phân biệt hoa thường');
    // DisplayName trùng cũng KHÔNG được nhận ở bản mới
    assert.equal(kiemTraKey(ma, { cauHinh, tenRoblox: 'Nguoi_Khac', tenHienThi: 'Player_01', bayGio }).ok, false);

    const hetHan = kiemTraKey(ma, { cauHinh, tenRoblox: 'Player_01', bayGio: bayGio + cauHinh.HAN_KEY_GIAY + 1 });
    assert.match(hetHan.loi, /hết hạn/);
    const tuongLai = kiemTraKey(ma, { cauHinh, tenRoblox: 'Player_01', bayGio: bayGio - 3600 });
    assert.match(tuongLai.loi, /tương lai/);

    // Key gõ tay trên web (không qua link Roblox) bị từ chối ở cấu hình mặc định mới
    const tay = createPortal();
    await enterName(tay, 'Player_01');
    await duBonNhiemVu(tay);
    await tay.click('nut-giai-bai');
    const maTay = tay.nhanKey();
    assert.equal(giaiMaKey(maTay).tuRoblox, false);
    assert.match(kiemTraKey(maTay, { cauHinh, tenRoblox: 'Player_01', bayGio }).loi, /tên gõ tay/);
    assert.equal(kiemTraKey(maTay, { cauHinh: { ...cauHinh, YEU_CAU_TEN_TU_ROBLOX: false }, tenRoblox: 'Player_01', bayGio }).ok, true);

    // KIEM_TRA_THIET_BI: trong test trang không lấy được IP nên mã mạng là 0.0.0.0
    const cauHinhMang = { ...cauHinh, KIEM_TRA_THIET_BI: true };
    assert.equal(kiemTraKey(ma, { cauHinh: cauHinhMang, tenRoblox: 'Player_01', bayGio, maThietBiHienTai: thanMaThietBi('0.0.0.0') }).ok, true);
    assert.match(kiemTraKey(ma, { cauHinh: cauHinhMang, tenRoblox: 'Player_01', bayGio, maThietBiHienTai: thanMaThietBi('198.51.100.9') }).loi, /mạng khác/);

    // Mọi key bản cũ đều bị từ chối, kể cả v2 tự bịa và v4
    const banRo = JSON.stringify(['Player_01', 'nv4', Number(site.store.get('tdz5_done_nv4'))]);
    const maV2 = 'Free_v2_' + Buffer.from([...Buffer.from(banRo, 'utf8')].map((b, i) => b ^ ((i * 73 + 0xA5) & 255))).toString('base64url');
    assert.match(kiemTraKey(maV2, { cauHinh, tenRoblox: 'Player_01', bayGio }).loi, /Chỉ nhận key Free_v5_/);
    assert.throws(() => giaiMaKey(maV2), /chỉ nhận Free_v5_|Không hỗ trợ/);
    assert.match(kiemTraKey('Free_v4_' + 'A'.repeat(40), { cauHinh, tenRoblox: 'Player_01', bayGio }).loi, /Chỉ nhận key Free_v5_/);

    // Sửa 1 ký tự của key v5 -> tag lệch -> từ chối
    const giua = Math.floor(ma.length / 2);
    const maSua = ma.slice(0, giua) + (ma[giua] === 'A' ? 'B' : 'A') + ma.slice(giua + 1);
    assert.match(kiemTraKey(maSua, { cauHinh, tenRoblox: 'Player_01', bayGio }).loi, /không hợp lệ/);
});

test('nút Đổi key mới tạo key khác, không còn hiển thị vòng quay/số quay', async () => {
    // Giao diện: không còn reels, nút quay số; chỉ có nút Đổi key mới
    assert.doesNotMatch(html, /reel-|spin-btn|Quay số mới|VÒNG QUAY|🎰/);
    assert.match(html, /id="change-key-btn"[^>]*>🔄 Đổi key mới<\/button>/);
    assert.match(html, /Mỗi lần đổi tạo ra một key Free_v5_ khác/);

    const site = createPortal(new Map(), 1_000_000, `?mahoa=${maHoaTen('Player_01')}`);
    await duBonNhiemVu(site);
    await site.click('nut-giai-bai');
    const keyCu = site.nhanKey();
    assert.match(keyCu, /^Free_v5_/);

    await site.click('change-key-btn');
    const keyMoi = site.nhanKey();
    assert.notEqual(keyMoi, keyCu, 'Đổi key phải cho key khác hẳn');
    assert.match(keyMoi, /^Free_v5_[A-Za-z0-9_-]+$/);
    const tt = giaiMaKey(keyMoi);
    assert.equal(tt.ten, 'Player_01');
    assert.equal(tt.tuRoblox, true);
    // Key cũ vẫn giải được (chỉ giao diện đổi, giao thức Free_v5_ không đổi)
    assert.equal(giaiMaKey(keyCu).ten, 'Player_01');
    // Đổi tiếp lần nữa vẫn cho key khác
    await site.click('change-key-btn');
    assert.notEqual(site.nhanKey(), keyMoi);
});

test('bốn nhiệm vụ xếp thành một cột từ trên xuống dưới ở mọi màn hình', () => {
    assert.equal((html.match(/<article class="task-placeholder"/g) || []).length, 4);
    assert.match(css, /\.main-container\s*\{[^}]*max-width:\s*460px;/);
    assert.match(css, /\.task-grid\s*\{[^}]*display:\s*grid;[^}]*grid-template-columns:\s*minmax\(0,\s*1fr\);/);
    assert.doesNotMatch(css, /grid-template-columns:\s*repeat\(4|scroll-snap-type:|overflow-x:\s*auto/);
    assert.doesNotMatch(html, /scroll-hint/);
    assert.match(html, /class="logo-wrapper"/);
});

test('mở trực tiếp Trang 2 (key-vault.html) hiện đúng giao diện 404 GitHub Pages, tự xóa thẻ script và không lộ bất kỳ xử lý tạo key nào', () => {
    const messages = [];
    const winEvents = new Map();
    const standaloneWindow = {
        addEventListener(type, fn) {
            if (!winEvents.has(type)) winEvents.set(type, []);
            winEvents.get(type).push(fn);
        },
        postMessage(data) { messages.push(data); }
    };
    // Khi người khác lấy mã nguồn Trang 2 mở trực tiếp trên trình duyệt: self === top === window
    standaloneWindow.self = standaloneWindow;
    standaloneWindow.top = standaloneWindow;
    standaloneWindow.parent = standaloneWindow;

    const plainScriptTag = { type: 'text/plain', parentNode: { removed: 0, removeChild() { this.removed += 1; } } };
    const fakeScriptTag = {
        type: '',
        parentNode: {
            removed: 0,
            removeChild(el) {
                this.removed += 1;
                const idx = scriptList.indexOf(el);
                if (idx >= 0) scriptList.splice(idx, 1);
            }
        }
    };
    const scriptList = [plainScriptTag, fakeScriptTag];
    const giaoDien404 = '<div class="container"><h1>404</h1><p><strong>There isn\'t a GitHub Pages site here.</strong></p></div>';
    const standaloneDoc = {
        visibilityState: 'visible',
        documentElement: { style: {} },
        body: { innerHTML: giaoDien404, style: { cssText: '' } },
        getElementsByTagName: tag => (tag === 'script' ? scriptList : []),
        addEventListener() {}
    };
    const fakeStore = new Map();

    vm.runInNewContext(vaultScript, {
        document: standaloneDoc,
        window: standaloneWindow,
        self: standaloneWindow,
        top: standaloneWindow,
        parent: standaloneWindow,
        location: { origin: 'https://trang-web-la.example.com', pathname: '/key-vault.html' },
        localStorage: {
            getItem: k => fakeStore.get(k) ?? null,
            setItem: (k, v) => fakeStore.set(k, String(v)),
            removeItem: k => fakeStore.delete(k)
        },
        Date, TextEncoder, TextDecoder, URLSearchParams,
        btoa: b => Buffer.from(b, 'latin1').toString('base64'),
        atob: b => Buffer.from(b, 'base64').toString('latin1'),
        crypto: { getRandomValues: a => a },
        fetch: () => Promise.reject(new Error('offline')),
        setTimeout: () => 1, clearTimeout: () => {}, setInterval: () => 1, clearInterval: () => {},
        console, Map, Uint8Array, Uint32Array, Array, String, Number, Math, Object, RegExp, Error, Promise, parseInt, isFinite
    });

    // Trang 2 giữ nguyên giao diện 404 GitHub Pages + thẻ <script type="text/plain"> đánh lừa, nhưng gỡ sạch thẻ <script> thực thi!
    assert.equal(standaloneDoc.body.innerHTML, giaoDien404, 'mở trực tiếp phải giữ nguyên giao diện 404 GitHub Pages');
    assert.equal(plainScriptTag.parentNode.removed, 0, 'giữ nguyên thẻ <script type="text/plain"> của mẫu 404');
    assert.equal(fakeScriptTag.parentNode.removed, 1, 'thẻ <script> thực thi phải tự gỡ khỏi DOM khi mở trực tiếp');
    assert.equal(scriptList.length, 1);
    assert.equal(messages.length, 0, 'mở trực tiếp tuyệt đối không phát bất kỳ postMessage nào');
    assert.equal((winEvents.get('message') || []).length, 0, 'không lắng nghe lệnh tạo key khi mở trực tiếp');
    assert.equal(fakeStore.size, 0);

    // Kể cả khi kẻ gian copy CẢ 2 TRANG (index.html + key-vault.html) sang tên miền khác hoặc mở file:// (origin = 'null')
    // thì lõi tạo key cũng tự khoá cứng không chạy!
    for (const clonedOrigin of ['https://ke-gian-clone.github.io', 'null', 'file://']) {
        const parentClone = { postMessage(d) { messages.push(d); } };
        const iframeClone = { addEventListener(t, fn) { winEvents.set('clone_' + t, [fn]); } };
        iframeClone.self = iframeClone;
        iframeClone.top = parentClone;
        iframeClone.parent = parentClone;
        const cloneDoc = {
            visibilityState: 'visible',
            documentElement: { style: {} },
            body: { innerHTML: '', style: { cssText: '' } },
            addEventListener() {}
        };
        vm.runInNewContext(vaultScript, {
            document: cloneDoc, window: iframeClone, self: iframeClone, top: parentClone, parent: parentClone,
            location: { origin: clonedOrigin, pathname: '/key-vault.html' },
            localStorage: { getItem: () => null, setItem() {}, removeItem() {} },
            Date, TextEncoder, TextDecoder, URLSearchParams,
            btoa: b => Buffer.from(b, 'latin1').toString('base64'),
            atob: b => Buffer.from(b, 'base64').toString('latin1'),
            crypto: { getRandomValues: a => a },
            fetch: () => Promise.reject(new Error('offline')),
            setTimeout: () => 1, clearTimeout: () => {}, setInterval: () => 1, clearInterval: () => {},
            console, Map, Uint8Array, Uint32Array, Array, String, Number, Math, Object, RegExp, Error, Promise, parseInt, isFinite
        });
        assert.equal(messages.length, 0, `copy sang ${clonedOrigin} tuyệt đối không được khởi chạy tạo key`);
        assert.equal(winEvents.has('clone_message'), false, `copy sang ${clonedOrigin} không được mở cổng nhận tin nhắn`);
    }
});

test('ngụy trang Cloud API Server trên Trang 1, nạp Trang 2 tức thời rồi tự ngắt về about:blank và chống đụng cache cũ', async () => {
    const site = createPortal();

    // 1. Trang 1 hiển thị thanh trạng thái máy chủ Cloud API giả lập như hệ thống có Backend Server thật,
    //    và lúc đang làm nhiệm vụ 1..3 thì iframe giữ nguyên 'about:blank' (không lộ key-vault.html trong cây Sources!)
    assert.match(site.elements.get('server-node-text').textContent, /Cloud API · ap-southeast-1/);
    assert.match(site.elements.get('server-ping-text').textContent, /ms · TLS 1\.3/);
    assert.equal(site.elements.get('key-vault-frame').getAttribute('src'), 'about:blank');

    // 2. Làm xong nhiệm vụ 1 -> cả thông báo VÀ nhãn nhiệm vụ đều hiện hoàn thành, vẫn chưa nạp Trang 2
    await completeTask(site, 1);
    assert.match(site.elements.get('notification-box').textContent, /Nhiệm vụ 01 đã xong/);
    assert.equal(site.elements.get('nhan-nv1').textContent, '✓ Đã xong');
    assert.equal(site.elements.get('unlocked-count').textContent, '1 / 4 hoàn thành');
    assert.equal(site.elements.get('key-vault-frame').getAttribute('src'), 'about:blank', 'đang làm dở nhiệm vụ thì chưa nạp Trang 2');

    // 3. Giả lập cache/tab cũ xóa các khóa cũ -> nhãn hoàn thành của bản mới không bị ảnh hưởng
    for (const oldKey of ['statusnv1', 'statusnv2', 'startTimenv1', 'completedAtnv1', 'session_expire', 'taodepzai_vault_sig']) {
        site.store.delete(oldKey);
    }
    site.syncStorage();
    assert.equal(site.status(1), 'success');
    assert.equal(site.elements.get('nhan-nv1').textContent, '✓ Đã xong');

    // 4. Hoàn thành nốt nhiệm vụ 2, 3, 4 và nhập tên -> Trang 1 nạp key-vault.html?v=... lấy key rồi tự động ngắt ngay về about:blank!
    await enterName(site, 'CloudTrickPlayer');
    for (const n of [2, 3, 4]) await completeTask(site, n);
    assert.equal(site.srcHistory.some(s => /^key-vault\.html\?v=\d+$/.test(s)), true, 'phải nạp Trang 2 kèm ?v= chống cache khi cấp key');
    assert.equal(site.elements.get('key-vault-frame').getAttribute('src'), 'about:blank', 'nhận key xong phải tự trả iframe về about:blank ngay');
    assert.equal(site.elements.get('nut-giai-bai').disabled, false);
    await site.click('nut-giai-bai');
    assert.match(site.nhanKey(), /^Free_v5_/);
});


