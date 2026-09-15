#!/usr/bin/env python3
"""brew-sync: tests for app classification.

These call `classify` directly, so they touch neither /Applications nor
Homebrew. The case that matters most: an App Store app matched below the
confidence threshold must NOT land in the "app-store" bucket, because that
bucket moves its bundle out of /Applications.
"""
from __future__ import annotations

import importlib.machinery
import importlib.util
import os
import sys

sys.dont_write_bytecode = True  # so a stale .pyc cannot pose as fixed code

HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.join(HERE, os.pardir, "brew-sync-cask-index")

# The matcher ships without a .py extension (it lives in Homebrew's bin
# directory), so the loader has to be named explicitly.
_loader = importlib.machinery.SourceFileLoader("cask_index", SRC)
_spec = importlib.util.spec_from_file_location("cask_index", SRC, loader=_loader)
cask_index = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(cask_index)


def app(name="Copilot.app", ver="1.2.3", mas=False) -> dict:
    return {
        "path": "/Applications/" + name,
        "name": name,
        "bid": "com.example." + name[:-4].lower(),
        "ver": ver,
        "mas": mas,
    }


CASK = {"version": "1.2.3"}
APP_KINDS = {"tok": {"app"}}
PKG_KINDS = {"tok": {"pkg"}}

# (description, app, kinds, installed casks, confidence, expected bucket)
CASES = [
    ("App Store below the gate is not 'app-store'", app(mas=True), APP_KINDS, set(), 55, "unsure"),
    ("App Store just under the gate is not 'app-store'", app(mas=True), APP_KINDS, set(), 84, "unsure"),
    ("App Store at the gate is 'app-store'", app(mas=True), APP_KINDS, set(), 85, "app-store"),
    ("App Store with a confident match", app(mas=True), APP_KINDS, set(), 100, "app-store"),
    ("unsure match, not App Store", app(), APP_KINDS, set(), 70, "unsure"),
    ("an installed cask skips the gate", app(), APP_KINDS, {"tok"}, 55, "managed"),
    ("an installed cask beats App Store", app(mas=True), APP_KINDS, {"tok"}, 55, "managed"),
    ("matching version means adoption", app(), APP_KINDS, set(), 100, "adopt"),
    ("cask newer than the local copy", app(ver="1.0.0"), APP_KINDS, set(), 100, "replace"),
    ("cask with a vendor installer", app(), PKG_KINDS, set(), 100, "installer"),
]


def main() -> int:
    failed = 0
    for desc, a, kinds, have, conf, expected in CASES:
        got = cask_index.classify(a, "tok", CASK, kinds, have, conf)
        if got == expected:
            print(f"  ok   {desc}")
        else:
            failed += 1
            print(f"  FAIL {desc}: confidence {conf} -> '{got}', expected '{expected}'")

    print(f"\nclassify: {len(CASES) - failed}/{len(CASES)} passed")
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
