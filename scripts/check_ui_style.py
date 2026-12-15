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
  --diff:      Inspect only added/modified lines in `git diff` against --base
               under lib/features/ and fail if any new violation is introduced.
"""

from __future__ import annotations

import argparse
import re
import subprocess
import sys
from pathlib import Path

DEFAULT_BASELINE: dict[str, int] = {
    "hardcoded_hex_colors": 782,
    "hardcoded_material_colors": 1520,
    "magic_border_radius": 361,
    "raw_switch_widgets": 4,
}

RULES: list[tuple[str, re.Pattern[str]]] = [
    ("hardcoded_hex_colors", re.compile(r"\bColor\s*\(\s*0x[0-9A-Fa-f]+\s*\)")),
    ("hardcoded_material_colors", re.compile(r"\bColors\.(?!transparent\b)[A-Za-z_][A-Za-z0-9_]*")),
    ("magic_border_radius", re.compile(r"\bBorderRadius\.circular\s*\(\s*[0-9]+(?:\.[0-9]+)?\s*\)")),
    ("raw_switch_widgets", re.compile(r"\bSwitch(?:ListTile)?(?:\.adaptive)?\s*\(")),
]
LINE_COMMENT_RE = re.compile(r"//[^\n]*")


def scan_features(features_dir: Path) -> dict[str, int]:
    counts: dict[str, int] = {name: 0 for name, _ in RULES}
    if not features_dir.is_dir():
        return counts

    for dart_file in sorted(features_dir.rglob("*.dart")):
        if dart_file.name.endswith((".g.dart", ".freezed.dart")):
            continue
        text = LINE_COMMENT_RE.sub("", dart_file.read_text(encoding="utf-8"))
        for name, pattern in RULES:
            counts[name] += len(pattern.findall(text))
    return counts


def scan_diff(repo_root: Path, base_ref: str) -> list[str]:
    cmd = [
        "git",
        "diff",
        "-U0",
        f"{base_ref}...HEAD",
        "--",
        "lib/features/*.dart",
        "lib/features/**/*.dart",
    ]
    proc = subprocess.run(cmd, cwd=repo_root, capture_output=True, text=True, check=False)
    if proc.returncode != 0:
        fallback = [
            "git",
            "diff",
            "-U0",
            base_ref,
            "HEAD",
            "--",
            "lib/features/*.dart",
            "lib/features/**/*.dart",
        ]
        proc = subprocess.run(fallback, cwd=repo_root, capture_output=True, text=True, check=False)
        if proc.returncode != 0:
            raise RuntimeError(proc.stderr.strip() or "git diff failed")

    violations: list[str] = []
    current_file: str | None = None
    for line in proc.stdout.splitlines():
        if line.startswith("+++ b/"):
            candidate = line[6:]
            if candidate.endswith((".g.dart", ".freezed.dart")):
                current_file = None
            else:
                current_file = candidate
            continue
        if line.startswith(("diff --git", "--- ", "@@ ")) or current_file is None:
            continue
        if line.startswith("+"):
            content = LINE_COMMENT_RE.sub("", line[1:]).strip()
            if not content:
                continue
            for name, pattern in RULES:
                if pattern.search(content):
                    violations.append(f"{current_file}: [{name}] `{content}`")
    return violations


def main() -> int:
    parser = argparse.ArgumentParser(description="Check UI style tokens in lib/features/.")
    group = parser.add_mutually_exclusive_group()
    group.add_argument("--baseline", action="store_true", help="Enforce baseline limits.")
    group.add_argument("--strict", action="store_true", help="Enforce zero violations.")
    group.add_argument("--diff", action="store_true", help="Check only added lines in PR diff.")
    parser.add_argument("--base", default="origin/main", help="Git base ref for --diff.")
    args = parser.parse_args()

    repo_root = Path(__file__).resolve().parent.parent

    if args.diff:
        try:
            violations = scan_diff(repo_root, args.base)
        except RuntimeError as exc:
            print(f"Error running git diff against '{args.base}': {exc}", file=sys.stderr)
            return 2
        if violations:
            print("UI style violations in added/modified lines:", file=sys.stderr)
            for item in violations:
                print(f"  - {item}", file=sys.stderr)
            return 1
        print("UI style diff check passed (0 new violations).")
        return 0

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
