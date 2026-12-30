#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
Kiểm tra tĩnh (không cần chạy Roblox) cho script-code-only.js:

    python3 tests/static_check.py

- Biên dịch được bằng luaparser (Lua 5.3 AST) + lupa (Lua 5.5 runtime)
- Chỉ còn đúng 2 tab: Code và Code Đã Lưu
- Không còn chữ/module của các tab đã xoá
- Không có biến toàn cục bị đọc mà không hề được định nghĩa
- Mọi S.* / D.* / Store.* đọc mà không gán đều phải nằm trong danh sách đã biết
  (các nhánh được bảo vệ bằng nil-check/pcall)
- Dung lượng nhỏ hơn nhiều so với scriptdelta.js gốc
"""
from __future__ import annotations

import pathlib
import sys

from lupa import LuaRuntime
from luaparser import ast, astnodes

ROOT = pathlib.Path(__file__).resolve().parent.parent
SCRIPT = ROOT / "script-code-only.js"
ORIGINAL = ROOT / "scriptdelta.js"

# tên chuẩn của Roblox (hằng toàn cục / thư viện)
ROBLOX_GLOBALS = set(
    """
game workspace script Enum Instance CFrame Vector3 Vector2 Color3 UDim2 UDim TweenInfo NumberSequence
ColorSequence Ray Font BrickColor Random task math string table os coroutine utf8 pcall xpcall error assert
type typeof tonumber tostring pairs ipairs next select setmetatable getmetatable rawget rawset rawequal rawlen
print warn tick time wait spawn delay load loadstring require unpack debug bit32 newproxy getfenv setfenv
_G _VERSION ColorSequenceKeypoint NumberSequenceKeypoint
# executor globals (script chỉ đọc có kiểm tra type() == "function")
getgenv getrenv gethui identifyexecutor getexecutorname writefile readfile isfile delfile
appendfile listfiles setclipboard toclipboard set_clipboard hookfunction queue_on_teleport
request http_request http HttpRequest Drawing
""".split()
)

# các nhánh "chết" còn đọc S.x / D.x của module đã xoá — đều đã có nil-check/pcall
ALLOWED_UNSET_S = {"AbortRunCapture", "AnaUi", "Coord", "Loc", "ObjTrack", "SpeedMeter"}
ALLOWED_UNSET_D = {"hubStatus"}

REMOVED_TOKENS = [
    "Hỗ Trợ", "Script Hub", "Người Chơi", "Thiết Lập", "Tạo Tính Năng", "GUI Ngoài",
    "AddTab(\"Hỗ Trợ\"", "AddTab(\"Script Hub\"", "AddTab(\"Người Chơi\"", "AddTab(\"Thiết Lập\"",
    "S.Rebuild", "S.FetchServers", "S.RunHubAction", "S.SyncHubPanels", "S.Loc =", "S.Spec =",
    "S.Free =", "S.Glow =", "S.Coord =", "S.SpeedMeter =", "S.ObjTrack =", "S.AnaUi =",
    "local MV", "local OT", "local PI", "local Perf", "local SV",
    "function S.PruneEmbeds", "function S.ParkHost", "function S.RemoveAllParked",
    "function S.BeginRunCapture", "function S.EndRunCapture", "function S.DoFixMouse",
    "RemoteEvent", "InvokeServer", "FireServer",
]

RESULTS: list[tuple[bool, str, str]] = []


def check(ok: bool, name: str, detail: str = "") -> None:
    RESULTS.append((ok, name, detail))
    print(("[PASS] " if ok else "[FAIL] ") + name + (f"  — {detail}" if detail else ""))


# ----------------------------------------------------------------------------
# AST: tìm biến toàn cục bị đọc mà không được định nghĩa + S/D/Store field
# ----------------------------------------------------------------------------
def _base_name(node):
    cur = node
    while isinstance(cur, astnodes.Index):
        cur = cur.value
    return cur.id if isinstance(cur, astnodes.Name) else None


def _chain_fields(node):
    out = []
    cur = node
    while isinstance(cur, astnodes.Index):
        idx = cur.idx
        if not isinstance(idx, astnodes.Name):
            return None
        out.append(idx.id)
        cur = cur.value
    if not isinstance(cur, astnodes.Name):
        return None
    out.reverse()
    return out


class Checker:
    def __init__(self) -> None:
        self.bound: set[str] = set()
        self.reads: list[tuple[str, int | None]] = []
        self.s_def, self.s_read = set(), set()
        self.d_def, self.d_read = set(), set()
        self.st_def, self.st_read = set(), set()

    def note_read(self, name: str, line) -> None:
        if name not in self.bound:
            self.reads.append((name, line))

    def note_field(self, base: str, field: str, defined: bool) -> None:
        if base == "S":
            (self.s_def if defined else self.s_read).add(field)
        elif base == "D":
            (self.d_def if defined else self.d_read).add(field)
        elif base == "Store":
            (self.st_def if defined else self.st_read).add(field)

    def walk(self, node) -> None:
        if node is None:
            return
        if isinstance(node, (list, tuple)):
            for x in node:
                self.walk(x)
            return
        if not isinstance(node, astnodes.Node):
            return
        cls = type(node).__name__
        line = getattr(node, "line", None)

        if cls == "Block":
            for st in node.body:
                self.walk(st)
        elif cls == "LocalAssign":
            for v in node.values or []:
                self.walk(v)
            for t in node.targets or []:
                self.bind_pattern(t)
        elif cls == "LocalFunction":
            self.bound.add(node.name.id)
            for a in node.args:
                if isinstance(a, astnodes.Name):
                    self.bound.add(a.id)
            self.walk(node.body)
        elif cls == "Function":
            nm = node.name
            if isinstance(nm, astnodes.Name):
                self.bound.add(nm.id)
            elif isinstance(nm, astnodes.Index):
                base = _base_name(nm)
                if base:
                    self.note_read(base, line)
                fields = _chain_fields(nm)
                if base and fields:
                    self.note_field(base, fields[-1], True)
                if isinstance(nm.value, astnodes.Index):
                    self.walk(nm.value)
            for a in node.args:
                if isinstance(a, astnodes.Name):
                    self.bound.add(a.id)
            self.walk(node.body)
        elif cls == "AnonymousFunction":
            for a in node.args:
                if isinstance(a, astnodes.Name):
                    self.bound.add(a.id)
            self.walk(node.body)
        elif cls == "Assign":
            for t in node.targets:
                self.assign_target(t)
            for v in node.values:
                self.walk(v)
        elif cls == "Call":
            self.walk(node.func)
            for a in node.args:
                self.walk(a)
        elif cls == "Invoke":
            self.walk(node.source)
            for a in node.args:
                self.walk(a)
        elif cls == "Index":
            self.walk(node.value)
            if isinstance(node.idx, astnodes.Name) and isinstance(node.value, astnodes.Name):
                self.note_read(node.value.id, line)
                self.note_field(node.value.id, node.idx.id, False)
            elif not isinstance(node.idx, astnodes.Name):
                self.walk(node.idx)
        elif cls == "Name":
            self.note_read(node.id, line)
        elif cls == "Field":
            self.walk(node.value)
            if not isinstance(node.key, astnodes.Name):
                self.walk(node.key)
        elif cls == "Table":
            for f in node.fields or []:
                self.walk(f)
        elif cls in ("If", "ElseIf"):
            self.walk(node.test)
            self.walk(node.body)
            self.walk(getattr(node, "orelse", None))
        elif cls == "While":
            self.walk(node.test)
            self.walk(node.body)
        elif cls == "Repeat":
            self.walk(node.body)
            self.walk(node.test)
        elif cls == "Fornum":
            self.bound.add(node.target.id)
            self.walk(node.start)
            self.walk(node.stop)
            self.walk(node.step)
            self.walk(node.body)
        elif cls == "Forin":
            for t in node.targets:
                self.bound.add(t.id)
            for it in node.iter:
                self.walk(it)
            self.walk(node.body)
        elif cls == "Do":
            self.walk(node.body)
        elif cls == "Return":
            for v in node.values or []:
                self.walk(v)
        elif cls in ("BinOp", "UnOp", "Compare"):
            self.walk(node.left)
            self.walk(node.right)
        elif cls == "BoolOp":
            for v in node.values or []:
                self.walk(v)
        elif cls in ("Number", "String", "Nil", "True", "False", "Varargs", "Vararg", "Comment"):
            pass
        else:
            for k, v in vars(node).items():
                if k.startswith("_") or k in ("comments", "wrapped"):
                    continue
                if isinstance(v, (astnodes.Node, list, tuple)):
                    self.walk(v)

    def bind_pattern(self, t) -> None:
        if isinstance(t, astnodes.Name):
            self.bound.add(t.id)
        elif isinstance(t, astnodes.Index):
            self.walk(t.value)
            if not isinstance(t.idx, astnodes.Name):
                self.walk(t.idx)
        else:
            self.walk(t)

    def assign_target(self, t) -> None:
        if isinstance(t, astnodes.Name):
            self.bound.add(t.id)
        elif isinstance(t, astnodes.Index):
            base = _base_name(t)
            if base:
                self.note_read(base, getattr(t, "line", None))
            fields = _chain_fields(t)
            if base and fields:
                self.note_field(base, fields[-1], True)
            if isinstance(t.value, astnodes.Index):
                self.walk(t.value)
            if not isinstance(t.idx, astnodes.Name):
                self.walk(t.idx)
        else:
            self.walk(t)


def main() -> int:
    src = SCRIPT.read_text(encoding="utf-8")

    # S01 · biên dịch được
    try:
        ast.parse(src)
        parse_ok, parse_msg = True, ""
    except Exception as exc:  # noqa: BLE001
        parse_ok, parse_msg = False, f"{type(exc).__name__}: {exc}"
    lua = LuaRuntime(unpack_returned_tuples=True)
    compiled = lua.eval("function(s) return load(s) ~= nil end")(src)
    check(parse_ok and bool(compiled), "S01 · Biên dịch được (luaparser + lupa)",
          parse_msg or "Lua 5.5 nạp chunk OK")

    # S02 · đúng 2 tab
    import re
    tabs = re.findall(r'AddTab\("([^"]+)",\s*"([^"]+)",\s*(\d+)\)', src)
    check(
        [t[0] for t in tabs] == ["Code", "Code Đã Lưu"] and tabs[0][2] == "1" and tabs[1][2] == "2",
        "S02 · Chỉ còn 2 tab, thứ tự đúng: 💻 Code (1) · 💾 Code Đã Lưu (2)",
        f"{len(tabs)} lời gọi AddTab",
    )

    # S03 · không còn dấu vết tab/module đã xoá
    hits = [tok for tok in REMOVED_TOKENS if tok in src]
    check(not hits, "S03 · Không còn token của tab/module đã xoá", ", ".join(hits[:6]))

    # S04 · không có biến toàn cục bị đọc mồ côi
    c = Checker()
    c.walk(ast.parse(src).body)
    undef = sorted({n for n, _ in c.reads if n not in c.bound and n not in ROBLOX_GLOBALS})
    check(not undef, "S04 · Không có biến toàn cục đọc mà không định nghĩa", ", ".join(undef))

    # S05 · S.*/D.*/Store.* chỉ đọc field đã gán (trừ nhánh chết đã biết)
    bad_s = sorted(c.s_read - c.s_def - ALLOWED_UNSET_S)
    bad_d = sorted(c.d_read - c.d_def - ALLOWED_UNSET_D)
    bad_st = sorted(c.st_read - c.st_def)
    check(
        not bad_s and not bad_d and not bad_st,
        "S05 · S/D/Store field đọc-mà-không-gán chỉ là nhánh chết đã biết",
        f"S:{bad_s} D:{bad_d} Store:{bad_st}" if (bad_s or bad_d or bad_st) else "S/D/Store sạch",
    )

    # S06 · dung lượng
    size = SCRIPT.stat().st_size
    orig = ORIGINAL.stat().st_size
    ratio = size / orig
    check(size < orig * 0.15, "S06 · Dung lượng < 15% bản gốc", f"{size} B / {orig} B = {ratio:.1%}")
    lines = src.count("\n") + 1
    check(lines < 800, "S07 · Số dòng < 800", f"{lines} dòng")

    # S08 · không còn surface mạng/remote nào
    check(not re.search(r"\b(RemoteEvent|InvokeServer|FireServer|RemoteFunction)\b", src),
          "S08 · Không còn RemoteEvent / InvokeServer / FireServer")

    # S09 · còn đủ chức năng cốt lõi của 2 tab
    need = ["S.SanitizeCode", "S.NormalizeRunnable", "S.CopyToClipboard", "S.EnsureCompat",
            "S.Debounce", "Store.serialize", "Store.load", "S.DoReload", "RebuildScripts"]
    missing = [n for n in need if n not in src]
    check(not missing, "S09 · Còn đủ hàm lõi của 2 tab", ", ".join(missing))

    passed = sum(1 for ok, _, _ in RESULTS if ok)
    failed = len(RESULTS) - passed
    print(f"\nKẾT QUẢ: {passed} PASS / {failed} FAIL")
    return 0 if failed == 0 else 1


if __name__ == "__main__":
    sys.exit(main())