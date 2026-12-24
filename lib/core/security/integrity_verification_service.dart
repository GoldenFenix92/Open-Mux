import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';

import 'integrity_probe_stub.dart'
    if (dart.library.io) 'integrity_probe_io.dart'
    as probe;

enum IntegrityStatus {
  matched,
  mismatch,
  manifestUnavailable,
  unsupportedEnvironment,
}

class IntegrityReport {
  const IntegrityReport({
    required this.status,
    required this.message,
    required this.signatureStatus,
    required this.checkedAt,
    this.executablePath,
    this.computedSha256,
    this.expectedSha256,
    this.manifestFileName,
  });

  final IntegrityStatus status;
  final String message;
  final String signatureStatus;
  final DateTime checkedAt;
  final String? executablePath;
  final String? computedSha256;
  final String? expectedSha256;
  final String? manifestFileName;
}

/// Verifica la integridad SHA-256 del ejecutable en ejecución contra el
/// manifiesto empaquetado (`assets/security/SHA256SUMS.txt`).
class IntegrityVerificationService {
  IntegrityVerificationService(
    this._preferences, {
    Future<String?> Function()? manifestLoader,
    Future<({String? executablePath, String? sha256Hex, bool isDesktop})>
    Function()?
    executableProbe,
  }) : _manifestLoader = manifestLoader ?? _defaultManifestLoader,
       _executableProbe = executableProbe ?? probe.probeRunningExecutable;

  static const String manifestAssetPath = 'assets/security/SHA256SUMS.txt';
  static const String firstRunDoneKey = 'open_mux.integrity_checked_once.v1';
  static const String verifyAlwaysKey = 'open_mux.integrity_verify_always.v1';

  final SharedPreferences _preferences;
  final Future<String?> Function() _manifestLoader;
  final Future<({String? executablePath, String? sha256Hex, bool isDesktop})>
  Function()
  _executableProbe;

  bool get verifyOnEveryLaunch =>
      _preferences.getBool(verifyAlwaysKey) ?? false;

  bool get hasCheckedOnce => _preferences.getBool(firstRunDoneKey) ?? false;

  Future<void> setVerifyOnEveryLaunch(bool value) async {
    await _preferences.setBool(verifyAlwaysKey, value);
  }

  /// Ejecuta la verificación automáticamente en el primer arranque o si el
  /// usuario activó la comprobación en cada inicio.
  Future<IntegrityReport?> verifyOnStartupIfNeeded() async {
    if (!hasCheckedOnce || verifyOnEveryLaunch) {
      final report = await verifyNow();
      await _preferences.setBool(firstRunDoneKey, true);
      return report;
    }
    return null;
  }

  Future<IntegrityReport> verifyNow() async {
    final now = DateTime.now();
    final probed = await _executableProbe();
    if (!probed.isDesktop ||
        probed.executablePath == null ||
        probed.sha256Hex == null) {
      return IntegrityReport(
        status: IntegrityStatus.unsupportedEnvironment,
        message:
            'La verificación de binario nativo solo aplica a ejecutables de escritorio (Windows/Linux).',
        signatureStatus: 'No aplica en este entorno',
        checkedAt: now,
        executablePath: probed.executablePath,
        computedSha256: probed.sha256Hex,
      );
    }

    final rawManifest = await _manifestLoader();
    final entries = parseSha256Manifest(rawManifest ?? '');
    final exeName = p.basename(probed.executablePath!).toLowerCase();

    String? expected;
    String? matchedFile;
    for (final entry in entries.entries) {
      final candidate = p.basename(entry.key).toLowerCase();
      if (candidate == exeName ||
          (exeName == 'open_mux.exe' && candidate.endsWith('.exe')) ||
          (exeName == 'open_mux' && candidate == 'open_mux')) {
        expected = entry.value;
        matchedFile = entry.key;
        break;
      }
    }

    const signatureNote =
        'Sin firma CA comercial (revisar SHA256SUMS.txt / firma GPG o Authenticode de CI según el release).';

    if (expected == null) {
      return IntegrityReport(
        status: IntegrityStatus.manifestUnavailable,
        message:
            'No se encontró una entrada para "$exeName" en $manifestAssetPath (común en builds de desarrollo o antes de empaquetar el release).',
        signatureStatus: signatureNote,
        checkedAt: now,
        executablePath: probed.executablePath,
        computedSha256: probed.sha256Hex,
      );
    }

    final matches = expected.toLowerCase() == probed.sha256Hex!.toLowerCase();
    return IntegrityReport(
      status: matches ? IntegrityStatus.matched : IntegrityStatus.mismatch,
      message: matches
          ? 'Integridad verificada: el hash SHA-256 del ejecutable coincide con $manifestAssetPath.'
          : '¡Alerta! El hash SHA-256 del ejecutable NO coincide con $manifestAssetPath.',
      signatureStatus: signatureNote,
      checkedAt: now,
      executablePath: probed.executablePath,
      computedSha256: probed.sha256Hex,
      expectedSha256: expected,
      manifestFileName: matchedFile,
    );
  }

  /// Parsea líneas estándar de `sha256sum` (`<64-hex>  <archivo>`).
  static Map<String, String> parseSha256Manifest(String raw) {
    final map = <String, String>{};
    final regex = RegExp(r'^([A-Fa-f0-9]{64})\s+\*?(.+)$');
    for (final line in raw.split('\n')) {
      final trimmed = line.trim();
      if (trimmed.isEmpty || trimmed.startsWith('#')) continue;
      final match = regex.firstMatch(trimmed);
      if (match != null) {
        map[match.group(2)!.trim()] = match.group(1)!.toLowerCase();
      }
    }
    return map;
  }

  static Future<String?> _defaultManifestLoader() async {
    try {
      return await rootBundle.loadString(manifestAssetPath);
    } catch (_) {
      return null;
    }
  }
}

final Provider<IntegrityVerificationService?> integrityServiceProvider =
    Provider<IntegrityVerificationService?>((ref) => null);
