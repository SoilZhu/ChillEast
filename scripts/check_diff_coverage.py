#!/usr/bin/env python3
"""PR diff coverage guardrail for core non-UI state machines in ChillEast.

Parses coverage/lcov.info and git diff against --base, then verifies that
changed executable lines inside core non-UI directories meet --min-coverage
(default: 80%).
"""

from __future__ import annotations

import argparse
import re
import subprocess
import sys
from pathlib import Path

CORE_PREFIXES = (
    "lib/features/auth/",
    "lib/core/state/",
    "lib/features/cloudisk/",
    "lib/features/campus_bus/",
    "lib/features/exam/",
    "lib/features/homework/",
)

HUNK_RE = re.compile(r"^@@ -\d+(?:,\d+)? \+(\d+)(?:,(\d+))? @@")


def is_core_non_ui_file(path: str) -> bool:
    if not path.endswith(".dart"):
        return False
    if path.endswith((".g.dart", ".freezed.dart")):
        return False
    if "/widgets/" in path or "/screens/" in path:
        return False
    return path.startswith(CORE_PREFIXES)


def get_changed_lines(base_ref: str) -> dict[str, set[int]]:
    cmd = ["git", "diff", "-U0", f"{base_ref}...HEAD", "--", *CORE_PREFIXES]
    proc = subprocess.run(cmd, capture_output=True, text=True, check=False)
    if proc.returncode != 0:
        fallback = ["git", "diff", "-U0", base_ref, "HEAD", "--", *CORE_PREFIXES]
        proc = subprocess.run(fallback, capture_output=True, text=True, check=False)
        if proc.returncode != 0:
            raise RuntimeError(proc.stderr.strip() or "git diff failed")

    changed: dict[str, set[int]] = {}
    current_file: str | None = None
    for line in proc.stdout.splitlines():
        if line.startswith("+++ b/"):
            candidate = line[6:]
            current_file = candidate if is_core_non_ui_file(candidate) else None
            if current_file is not None:
                changed.setdefault(current_file, set())
            continue
        if current_file is None:
            continue
        match = HUNK_RE.match(line)
        if match:
            start = int(match.group(1))
            count = int(match.group(2) or "1")
            if count > 0:
                changed[current_file].update(range(start, start + count))
    return {k: v for k, v in changed.items() if v}


def parse_lcov(lcov_path: Path) -> dict[str, dict[int, int]]:
    coverage: dict[str, dict[int, int]] = {}
    current_file: str | None = None
    for line in lcov_path.read_text(encoding="utf-8").splitlines():
        if line.startswith("SF:"):
            sf = line[3:].replace("\\", "/")
            if "lib/" in sf:
                sf = sf[sf.index("lib/"):]
            current_file = sf
            coverage.setdefault(current_file, {})
        elif line.startswith("DA:") and current_file is not None:
            parts = line[3:].split(",")
            if len(parts) >= 2:
                line_no = int(parts[0])
                hits = int(parts[1])
                coverage[current_file][line_no] = hits
        elif line == "end_of_record":
            current_file = None
    return coverage


def main() -> int:
    parser = argparse.ArgumentParser(description="Check PR diff coverage for core non-UI files.")
    parser.add_argument("--base", default="origin/main", help="Git base ref (default: origin/main).")
    parser.add_argument("--lcov", default="coverage/lcov.info", help="Path to lcov.info.")
    parser.add_argument("--min-coverage", type=float, default=80.0, help="Minimum percentage (default: 80).")
    args = parser.parse_args()

    try:
        changed = get_changed_lines(args.base)
    except RuntimeError as exc:
        print(f"Error computing diff against '{args.base}': {exc}", file=sys.stderr)
        return 2

    if not changed:
        print("No core non-UI Dart lines changed; diff coverage check skipped.")
        return 0

    lcov_path = Path(args.lcov)
    if not lcov_path.is_file():
        print(f"Missing coverage file: {lcov_path}. Run `flutter test --coverage`.", file=sys.stderr)
        return 2

    lcov = parse_lcov(lcov_path)
    total_instrumented = 0
    total_covered = 0

    for file_path, lines in sorted(changed.items()):
        file_cov = lcov.get(file_path, {})
        inst = [ln for ln in lines if ln in file_cov]
        cov = [ln for ln in inst if file_cov[ln] > 0]
        total_instrumented += len(inst)
        total_covered += len(cov)
        if inst:
            pct = (len(cov) / len(inst)) * 100.0
            print(f"  {file_path}: {len(cov)}/{len(inst)} ({pct:.1f}%)")

    if total_instrumented == 0:
        print("No instrumented core non-UI lines in diff; diff coverage check passed.")
        return 0

    overall = (total_covered / total_instrumented) * 100.0
    print(f"Core non-UI diff coverage: {total_covered}/{total_instrumented} ({overall:.1f}%)")
    if overall < args.min_coverage:
        print(
            f"Diff coverage {overall:.1f}% is below threshold {args.min_coverage:.1f}%.",
            file=sys.stderr,
        )
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
