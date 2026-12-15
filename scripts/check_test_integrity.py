#!/usr/bin/env python3
"""Test integrity guardrail for ChillEast PRs.

Inspects the git diff of Dart files under test/ against a base ref and fails if:
  1. Any added line introduces `skip:` (e.g. `skip: true` or `skip: 'reason'`).
  2. Any modified test file has a net decrease in assertion calls
     (`expect(`, `expectLater(`, `verify(`, `verifyNever(`).
"""

from __future__ import annotations

import argparse
import re
import subprocess
import sys

SKIP_RE = re.compile(r"\bskip\s*:")
ASSERTION_RE = re.compile(r"\b(?:expect|expectLater|verify|verifyNever)\s*\(")


def run_git_diff(base_ref: str) -> str:
    """Return unified diff (zero context) for test/**/*.dart against base_ref."""
    cmd = ["git", "diff", "-U0", f"{base_ref}...HEAD", "--", "test/*.dart", "test/**/*.dart"]
    proc = subprocess.run(cmd, capture_output=True, text=True, check=False)
    if proc.returncode != 0:
        # Fallback to two-dot diff when merge-base is unavailable in shallow clones.
        fallback_cmd = ["git", "diff", "-U0", base_ref, "HEAD", "--", "test/*.dart", "test/**/*.dart"]
        proc = subprocess.run(fallback_cmd, capture_output=True, text=True, check=False)
        if proc.returncode != 0:
            raise RuntimeError(proc.stderr.strip() or "git diff failed")
    return proc.stdout


def analyze_diff(diff_text: str) -> list[str]:
    """Return a list of integrity violation descriptions."""
    violations: list[str] = []
    current_file: str | None = None
    added_assertions: dict[str, int] = {}
    removed_assertions: dict[str, int] = {}

    for line in diff_text.splitlines():
        if line.startswith("+++ b/"):
            current_file = line[6:]
            added_assertions.setdefault(current_file, 0)
            removed_assertions.setdefault(current_file, 0)
            continue
        if line.startswith(("diff --git", "--- ", "@@ ")) or current_file is None:
            continue

        if line.startswith("+"):
            content = line[1:]
            stripped = content.lstrip()
            if stripped.startswith("//"):
                continue
            if SKIP_RE.search(content):
                violations.append(f"{current_file}: added `skip:` in test (`{stripped}`)")
            added_assertions[current_file] += len(ASSERTION_RE.findall(content))
        elif line.startswith("-"):
            content = line[1:]
            stripped = content.lstrip()
            if stripped.startswith("//"):
                continue
            removed_assertions[current_file] += len(ASSERTION_RE.findall(content))

    for file_path, removed in removed_assertions.items():
        added = added_assertions.get(file_path, 0)
        if removed > added:
            violations.append(
                f"{file_path}: net assertion count decreased (removed {removed}, added {added})"
            )

    return violations


def main() -> int:
    parser = argparse.ArgumentParser(description="Check test integrity in PR diff.")
    parser.add_argument(
        "--base",
        default="origin/main",
        help="Base git ref to diff against (default: origin/main).",
    )
    args = parser.parse_args()

    try:
        diff_text = run_git_diff(args.base)
    except RuntimeError as exc:
        print(f"Error running git diff against '{args.base}': {exc}", file=sys.stderr)
        return 2

    violations = analyze_diff(diff_text)
    if violations:
        print("Test integrity violations detected:", file=sys.stderr)
        for item in violations:
            print(f"  - {item}", file=sys.stderr)
        return 1

    print("Test integrity check passed.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
