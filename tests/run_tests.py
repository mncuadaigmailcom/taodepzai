#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
Chạy bộ test chức năng cho script-code-only.js trong môi trường Roblox giả.

    python3 tests/run_tests.py

- Nạp tests/roblox_mock.lua (Roblox giả: Instance, Enum, task, TweenService...)
- Chạy tests/test_code_only.lua (nạp lại script cho từng test, bấm nút thật,
  kiểm tra kết quả qua UI + _G.BananaCatHub_SavedData + clipboard giả)
- Exit code 0 nếu mọi test PASS, 1 nếu có test FAIL.
"""
import pathlib
import sys

from lupa import LuaRuntime

ROOT = pathlib.Path(__file__).resolve().parent.parent
MOCK = ROOT / "tests" / "roblox_mock.lua"
TESTS = ROOT / "tests" / "test_code_only.lua"
SCRIPT = ROOT / "script-code-only.js"


def main() -> int:
    lua = LuaRuntime(unpack_returned_tuples=True)
    lua.execute(MOCK.read_text(encoding="utf-8"))
    lua.globals()["__SRC"] = SCRIPT.read_text(encoding="utf-8")
    lua.execute(TESTS.read_text(encoding="utf-8"))

    summary = lua.globals()["TEST_SUMMARY"]
    passed = int(summary["pass"])
    failed = int(summary["fail"])
    print("")
    print(f"File test: {SCRIPT.name} ({SCRIPT.stat().st_size} bytes)")
    if failed:
        print(f"KẾT QUẢ: {passed} PASS / {failed} FAIL -> CÓ LỖI")
        return 1
    print(f"KẾT QUẢ: {passed} PASS / 0 FAIL -> OK")
    return 0


if __name__ == "__main__":
    sys.exit(main())