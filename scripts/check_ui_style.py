#!/usr/bin/env python3
"""UI style guardrail for lib/features/ in ChillEast.

Detects:
  1. Hardcoded Color(0x...) literals.
  2. Hardcoded Colors.<name> (excluding Colors.transparent).
  3. Magic BorderRadius.circular(<number>) literals.
  4. Raw Switch( / SwitchListTile( widgets instead of BrandSwitch.

Modes:
  Default:     Print report and exit 0.
  --baseline:  Fail if any metric exceeds DEFAULT_BASELINE.
  --strict:    Fail if any metric is non-zero.
"""

from __future__ import annotations

import argparse
import re
import sys
from pathlib import Path

DEFAULT_BASELINE: dict[str, int] = {
    "hardcoded_hex_colors": 782,
    "hardcoded_material_colors": 1520,
    "magic_border_radius": 361,
    "raw_switch_widgets": 4,
}

HEX_COLOR_RE = re.compile(r"\bColor\s*\(\s*0x[0-9A-Fa-f]+\s*\)")
MAT_COLOR_RE = re.compile(r"\bColors\.(?!transparent\b)[A-Za-z_][A-Za-z0-9_]*")
RADIUS_CIRCULAR_RE = re.compile(r"\bBorderRadius\.circular\s*\(\s*[0-9]+(?:\.[0-9]+)?\s*\)")
RAW_SWITCH_RE = re.compile(r"\bSwitch(?:ListTile)?(?:\.adaptive)?\s*\(")
LINE_COMMENT_RE = re.compile(r"//[^\n]*")


def scan_features(features_dir: Path) -> dict[str, int]:
    counts: dict[str, int] = {
        "hardcoded_hex_colors": 0,
        "hardcoded_material_colors": 0,
        "magic_border_radius": 0,
        "raw_switch_widgets": 0,
    }
    if not features_dir.is_dir():
        return counts

    for dart_file in sorted(features_dir.rglob("*.dart")):
        if dart_file.name.endswith((".g.dart", ".freezed.dart")):
            continue
        text = LINE_COMMENT_RE.sub("", dart_file.read_text(encoding="utf-8"))
        counts["hardcoded_hex_colors"] += len(HEX_COLOR_RE.findall(text))
        counts["hardcoded_material_colors"] += len(MAT_COLOR_RE.findall(text))
        counts["magic_border_radius"] += len(RADIUS_CIRCULAR_RE.findall(text))
        counts["raw_switch_widgets"] += len(RAW_SWITCH_RE.findall(text))
    return counts


def main() -> int:
    parser = argparse.ArgumentParser(description="Check UI style tokens in lib/features/.")
    group = parser.add_mutually_exclusive_group()
    group.add_argument("--baseline", action="store_true", help="Enforce baseline limits.")
    group.add_argument("--strict", action="store_true", help="Enforce zero violations.")
    args = parser.parse_args()

    repo_root = Path(__file__).resolve().parent.parent
    counts = scan_features(repo_root / "lib" / "features")

    print("=== UI Style Report (lib/features/) ===")
    for key, val in counts.items():
        print(f"  {key:<28}: {val}")

    if args.strict:
        failures = [f"{k}={v} (strict=0)" for k, v in counts.items() if v > 0]
        if failures:
            print("Strict failure: " + ", ".join(failures), file=sys.stderr)
            return 1
    elif args.baseline:
        failures = [
            f"{k}={v} exceeds baseline {DEFAULT_BASELINE[k]}"
            for k, v in counts.items()
            if v > DEFAULT_BASELINE[k]
        ]
        if failures:
            print("Baseline failure: " + ", ".join(failures), file=sys.stderr)
            return 1

    return 0


if __name__ == "__main__":
    raise SystemExit(main())
