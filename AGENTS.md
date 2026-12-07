# Repository Guidelines for AI Agents

- **Lockfile Hygiene**: Never commit `pubspec_overrides.yaml` or a `pubspec.lock` containing local `source: path` overrides for `chilleast_core`. Always keep `chilleast_core` pinned to a Git ref in `pubspec.yaml` / `pubspec.lock`.
- **Architecture Boundaries**: Do not introduce new `lib/core/` imports into `lib/features/` or new cross-feature imports. Keep `python3 scripts/check_architecture.py` within baseline or lower.
- **No Secrets in Repo**: Never commit keystores, `key.properties`, `local.properties`, `.env*`, or `debug/` captures.
- **Mandatory Checks**: Before finishing any change, run `flutter analyze --no-fatal-infos`, `flutter test`, and `python3 scripts/check_architecture.py`.
