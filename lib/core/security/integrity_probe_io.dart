import 'dart:io';

import 'package:crypto/crypto.dart';

Future<({String? executablePath, String? sha256Hex, bool isDesktop})>
probeRunningExecutable() async {
  final isDesktop = Platform.isWindows || Platform.isLinux || Platform.isMacOS;
  if (!isDesktop) {
    return (executablePath: null, sha256Hex: null, isDesktop: false);
  }
  try {
    final exePath = Platform.resolvedExecutable;
    final file = File(exePath);
    if (!await file.exists()) {
      return (executablePath: exePath, sha256Hex: null, isDesktop: true);
    }
    final digest = await sha256.bind(file.openRead()).first;
    return (
      executablePath: exePath,
      sha256Hex: digest.toString().toLowerCase(),
      isDesktop: true,
    );
  } catch (_) {
    return (executablePath: null, sha256Hex: null, isDesktop: true);
  }
}
