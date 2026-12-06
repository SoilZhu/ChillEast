#!/usr/bin/env python3
"""Architecture guardrail and static metrics checker for ChillEast.

Reports:
  1. Non-l10n Dart files under lib/ exceeding 500 lines and 800 lines.
  2. Reverse imports from lib/core/ into lib/features/ (per file and total).
  3. Cross-feature imports between lib/features/<A>/ and lib/features/<B>/.

Modes:
  Default:     Print the architecture report and exit 0.
  --baseline:  Check current metrics against a baseline (no regressions allowed;
               exits 1 if any metric exceeds the baseline).
  --strict:    Enforce zero-violation targets (0 core->feature imports,
               0 cross-feature imports, 0 non-l10n files > 800 lines,
               0 non-l10n files > 500 lines).
"""

from __future__ import annotations

import argparse
import json
import posixpath
import re
import sys
from collections import defaultdict
from pathlib import Path
from typing import Any

# Post-refactor baseline on refactor/maintainability (prevents regressions in CI).
DEFAULT_BASELINE: dict[str, int] = {
    "files_over_500": 40,
    "files_over_800": 16,
    "core_to_feature_imports": 85,
    "core_to_feature_files": 27,
    "cross_feature_imports": 149,
}

DIRECTIVE_RE = re.compile(
    r"""^\s*(?:import|export)\s+['"]([^'"]+)['"]""",
    re.MULTILINE,
)
BLOCK_COMMENT_RE = re.compile(r"/\*.*?\*/", re.DOTALL)
LINE_COMMENT_RE = re.compile(r"//[^\n]*")
PUBSPEC_NAME_RE = re.compile(r"^\s*name:\s*([A-Za-z0-9_]+)\s*$", re.MULTILINE)


def read_package_name(repo_root: Path) -> str:
    pubspec = repo_root / "pubspec.yaml"
    if pubspec.is_file():
        match = PUBSPEC_NAME_RE.search(pubspec.read_text(encoding="utf-8"))
        if match:
            return match.group(1)
    return "ChillEast"


def strip_comments(source: str) -> str:
    without_block = BLOCK_COMMENT_RE.sub("", source)
    return LINE_COMMENT_RE.sub("", without_block)


def resolve_dart_target(
    file_rel_posix: str,
    uri: str,
    package_name: str,
) -> str | None:
    """Resolve a Dart import/export URI to a repo-relative posix path under lib/."""
    if uri.startswith(("dart:", "flutter:")):
        return None
    pkg_prefix = f"package:{package_name}/"
    if uri.startswith("package:"):
        if uri.startswith(pkg_prefix):
            return posixpath.normpath(f"lib/{uri[len(pkg_prefix):]}")
        return None

    parent_dir = posixpath.dirname(file_rel_posix)
    resolved = posixpath.normpath(posixpath.join(parent_dir, uri))
    return resolved


def collect_metrics(repo_root: Path) -> dict[str, Any]:
    lib_dir = repo_root / "lib"
    package_name = read_package_name(repo_root)

    dart_files = sorted(lib_dir.rglob("*.dart"))

    files_over_500: list[dict[str, Any]] = []
    files_over_800: list[dict[str, Any]] = []
    core_to_feature: dict[str, list[str]] = {}
    cross_feature: list[dict[str, str]] = []

    for abs_path in dart_files:
        rel_posix = abs_path.relative_to(repo_root).as_posix()
        content = abs_path.read_text(encoding="utf-8", errors="replace")

        # 1. File size check (exclude lib/l10n/)
        if not rel_posix.startswith("lib/l10n/"):
            line_count = len(content.splitlines())
            if line_count > 500:
                files_over_500.append({"file": rel_posix, "lines": line_count})
            if line_count > 800:
                files_over_800.append({"file": rel_posix, "lines": line_count})

        # Parse import/export directives
        clean_source = strip_comments(content)
        uris = DIRECTIVE_RE.findall(clean_source)

        # 2. lib/core/ -> lib/features/ reverse imports
        if rel_posix.startswith("lib/core/"):
            hits: list[str] = []
            for uri in uris:
                target = resolve_dart_target(rel_posix, uri, package_name)
                if target and target.startswith("lib/features/"):
                    hits.append(target)
            if hits:
                core_to_feature[rel_posix] = hits

        # 3. Cross-feature imports: lib/features/<A>/ -> lib/features/<B>/
        elif rel_posix.startswith("lib/features/"):
            parts = rel_posix.split("/")
            if len(parts) >= 3:
                source_feature = parts[2]
                for uri in uris:
                    target = resolve_dart_target(rel_posix, uri, package_name)
                    if target and target.startswith("lib/features/"):
                        target_parts = target.split("/")
                        if len(target_parts) >= 3:
                            target_feature = target_parts[2]
                            if target_feature != source_feature:
                                cross_feature.append(
                                    {
                                        "file": rel_posix,
                                        "source_feature": source_feature,
                                        "target_feature": target_feature,
                                        "target": target,
                                    }
                                )

    files_over_500.sort(key=lambda item: (-item["lines"], item["file"]))
    files_over_800.sort(key=lambda item: (-item["lines"], item["file"]))

    core_sorted = sorted(
        (
            {"file": k, "count": len(v), "targets": v}
            for k, v in core_to_feature.items()
        ),
        key=lambda item: (-item["count"], item["file"]),
    )

    cross_pairs: dict[str, int] = defaultdict(int)
    for item in cross_feature:
        cross_pairs[f"{item['source_feature']} -> {item['target_feature']}"] += 1

    summary = {
        "files_over_500": len(files_over_500),
        "files_over_800": len(files_over_800),
        "core_to_feature_imports": sum(item["count"] for item in core_sorted),
        "core_to_feature_files": len(core_sorted),
        "cross_feature_imports": len(cross_feature),
    }

    return {
        "summary": summary,
        "files_over_500": files_over_500,
        "files_over_800": files_over_800,
        "core_to_feature": core_sorted,
        "cross_feature": cross_feature,
        "cross_feature_pairs": dict(sorted(cross_pairs.items())),
    }


def print_report(report: dict[str, Any]) -> None:
    summary = report["summary"]
    print("=== Architecture Report ===")
    print(f"Non-l10n Dart files > 800 lines : {summary['files_over_800']}")
    print(f"Non-l10n Dart files > 500 lines : {summary['files_over_500']}")
    print(
        f"lib/core/ -> lib/features/ imports: "
        f"{summary['core_to_feature_imports']} total across "
        f"{summary['core_to_feature_files']} files"
    )
    print(f"Cross-feature imports           : {summary['cross_feature_imports']}")

    print("\n--- Non-l10n Dart Files > 800 Lines ---")
    if not report["files_over_800"]:
        print("  (none)")
    else:
        for item in report["files_over_800"]:
            print(f"  {item['lines']:5d}  {item['file']}")

    between_500_800 = [
        item for item in report["files_over_500"] if item["lines"] <= 800
    ]
    print("\n--- Non-l10n Dart Files 501-800 Lines ---")
    if not between_500_800:
        print("  (none)")
    else:
        for item in between_500_800:
            print(f"  {item['lines']:5d}  {item['file']}")

    print("\n--- lib/core/ -> lib/features/ Reverse Imports (Per File) ---")
    if not report["core_to_feature"]:
        print("  (none)")
    else:
        for item in report["core_to_feature"]:
            print(f"  {item['count']:4d}  {item['file']}")

    print("\n--- Cross-Feature Imports ---")
    if not report["cross_feature"]:
        print("  (none)")
    else:
        for item in report["cross_feature"]:
            print(
                f"  [{item['source_feature']} -> {item['target_feature']}] "
                f"{item['file']} -> {item['target']}"
            )


def check_thresholds(
    summary: dict[str, int],
    limits: dict[str, int],
    label: str,
) -> list[str]:
    failures: list[str] = []
    for key, max_allowed in limits.items():
        actual = summary.get(key, 0)
        if actual > max_allowed:
            failures.append(
                f"{label} failure: {key}={actual} exceeds limit {max_allowed}"
            )
    return failures


def parse_args(argv: list[str] | None = None) -> argparse.Namespace:
    parser = argparse.ArgumentParser(
        description="Check ChillEast Dart architecture metrics and guardrails."
    )
    parser.add_argument(
        "--root",
        type=Path,
        default=Path(__file__).resolve().parent.parent,
        help="Repository root directory (defaults to script parent's parent).",
    )
    parser.add_argument(
        "--json",
        action="store_true",
        help="Output full report as JSON.",
    )
    parser.add_argument(
        "--strict",
        action="store_true",
        help="Fail (exit 1) if any architecture metric is non-zero.",
    )
    parser.add_argument(
        "--baseline",
        action="store_true",
        help="Fail (exit 1) if any metric regresses above the baseline.",
    )
    parser.add_argument(
        "--baseline-file",
        type=Path,
        default=None,
        help="Optional JSON file containing baseline summary limits.",
    )
    parser.add_argument(
        "--write-baseline",
        type=Path,
        default=None,
        help="Write current summary metrics to a JSON baseline file and exit.",
    )
    return parser.parse_args(argv)


def main(argv: list[str] | None = None) -> int:
    args = parse_args(argv)
    repo_root = args.root.resolve()
    report = collect_metrics(repo_root)

    if args.write_baseline is not None:
        args.write_baseline.write_text(
            json.dumps(report["summary"], indent=2) + "\n",
            encoding="utf-8",
        )
        print(f"Wrote baseline to {args.write_baseline}")
        return 0

    if args.json:
        print(json.dumps(report, indent=2, ensure_ascii=False))
    else:
        print_report(report)

    failures: list[str] = []
    if args.strict:
        strict_limits = {
            "files_over_500": 0,
            "files_over_800": 0,
            "core_to_feature_imports": 0,
            "cross_feature_imports": 0,
        }
        failures.extend(check_thresholds(report["summary"], strict_limits, "Strict"))

    if args.baseline or args.baseline_file is not None:
        limits = dict(DEFAULT_BASELINE)
        if args.baseline_file is not None:
            limits = json.loads(args.baseline_file.read_text(encoding="utf-8"))
        failures.extend(
            check_thresholds(report["summary"], limits, "Baseline")
        )

    if failures:
        print("\n" + "\n".join(failures), file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
