import 'dart:io';

/// Architecture boundary checker for ChillEast.
///
/// Fails with exit code 1 if:
/// 1. Any file in `lib/features/<A>/` imports or exports `lib/features/<B>/` (`A != B`),
///    via either `package:<pkg>/features/<B>/...` or relative paths.
/// 2. Any file in `lib/core/` imports or exports `lib/features/`.
void main() {
  final rootDir = Directory.current;
  final libDir = Directory(_joinPath(rootDir.path, 'lib'));
  if (!libDir.existsSync()) {
    stderr.writeln('Error: lib/ directory not found in ${rootDir.path}');
    exitCode = 2;
    return;
  }

  final packageName = _readPackageName(rootDir);
  final featuresRoot = _normalizePath(_joinPath(libDir.path, 'features'));
  final coreRoot = _normalizePath(_joinPath(libDir.path, 'core'));

  final violations = <String>[];

  final featuresDir = Directory(featuresRoot);
  if (featuresDir.existsSync()) {
    for (final entity in featuresDir.listSync()) {
      if (entity is! Directory) continue;
      final featureName = _basename(entity.path);
      _scanDirectory(
        dir: entity,
        rootPath: rootDir.path,
        packageName: packageName,
        featuresRoot: featuresRoot,
        sourceLabel: 'features/$featureName',
        ownFeature: featureName,
        violations: violations,
      );
    }
  }

  final coreDir = Directory(coreRoot);
  if (coreDir.existsSync()) {
    _scanDirectory(
      dir: coreDir,
      rootPath: rootDir.path,
      packageName: packageName,
      featuresRoot: featuresRoot,
      sourceLabel: 'core',
      ownFeature: null,
      violations: violations,
    );
  }

  if (violations.isEmpty) {
    stdout.writeln('OK: No feature boundary violations found.');
    return;
  }

  stderr.writeln(
    'Found ${violations.length} feature boundary violation(s):',
  );
  for (final v in violations) {
    stderr.writeln('  - $v');
  }
  exitCode = 1;
}

void _scanDirectory({
  required Directory dir,
  required String rootPath,
  required String packageName,
  required String featuresRoot,
  required String sourceLabel,
  required String? ownFeature,
  required List<String> violations,
}) {
  final files = dir
      .listSync(recursive: true)
      .whereType<File>()
      .where((f) => f.path.endsWith('.dart'))
      .toList()
    ..sort((a, b) => a.path.compareTo(b.path));

  final directiveRegex = RegExp(
    r'''^\s*(?:import|export)\s+['"]([^'"]+)['"]''',
  );

  for (final file in files) {
    final lines = file.readAsLinesSync();
    final relFile = _relativeTo(file.path, rootPath);

    for (var i = 0; i < lines.length; i++) {
      final line = lines[i];
      final match = directiveRegex.firstMatch(line);
      if (match == null) continue;

      final uri = match.group(1)!;
      if (uri.startsWith('dart:')) continue;

      final targetFeature = _resolveTargetFeature(
        uri: uri,
        filePath: file.path,
        packageName: packageName,
        featuresRoot: featuresRoot,
      );

      if (targetFeature == null) continue;
      if (ownFeature != null && targetFeature == ownFeature) continue;

      violations.add(
        '$relFile:${i + 1}: $sourceLabel must not depend on '
        'features/$targetFeature ($uri)',
      );
    }
  }
}

String? _resolveTargetFeature({
  required String uri,
  required String filePath,
  required String packageName,
  required String featuresRoot,
}) {
  final pkgPrefix = 'package:$packageName/features/';
  if (uri.startsWith(pkgPrefix)) {
    final rest = uri.substring(pkgPrefix.length);
    final slash = rest.indexOf('/');
    return slash == -1 ? rest : rest.substring(0, slash);
  }

  if (uri.startsWith('package:')) {
    return null;
  }

  final resolved = _normalizePath(
    Uri.file(filePath).resolve(uri).toFilePath(),
  );
  final prefix = '$featuresRoot/';
  if (!resolved.startsWith(prefix)) {
    return null;
  }

  final rest = resolved.substring(prefix.length);
  final slash = rest.indexOf('/');
  return slash == -1 ? rest : rest.substring(0, slash);
}

String _readPackageName(Directory rootDir) {
  final pubspec = File(_joinPath(rootDir.path, 'pubspec.yaml'));
  if (!pubspec.existsSync()) return 'ChillEast';
  for (final line in pubspec.readAsLinesSync()) {
    final match = RegExp(r'^name:\s*(\S+)').firstMatch(line.trim());
    if (match != null) return match.group(1)!;
  }
  return 'ChillEast';
}

String _joinPath(String a, String b) {
  final sep = Platform.pathSeparator;
  return a.endsWith(sep) ? '$a$b' : '$a$sep$b';
}

String _normalizePath(String p) {
  return Uri.file(p).normalizePath().toFilePath().replaceAll('\\', '/');
}

String _basename(String p) {
  final normalized = p.replaceAll('\\', '/');
  final parts = normalized.split('/').where((s) => s.isNotEmpty).toList();
  return parts.isEmpty ? '' : parts.last;
}

String _relativeTo(String path, String root) {
  final normPath = _normalizePath(path);
  final normRoot = _normalizePath(root);
  final prefix = normRoot.endsWith('/') ? normRoot : '$normRoot/';
  return normPath.startsWith(prefix)
      ? normPath.substring(prefix.length)
      : normPath;
}
