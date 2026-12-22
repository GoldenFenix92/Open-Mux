import 'package:flutter/services.dart';

import 'clipboard_gateway_base.dart';

/// Portapapeles nativo (escritorio y móvil) vía `flutter/services`.
class IoClipboardGateway implements ClipboardGateway {
  const IoClipboardGateway();

  @override
  Future<String?> readText() async {
    try {
      final data = await Clipboard.getData(Clipboard.kTextPlain);
      final text = data?.text;
      if (text == null) return null;
      final trimmed = text.trim();
      return trimmed.isEmpty ? null : trimmed;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> writeText(String text) async {
    try {
      await Clipboard.setData(ClipboardData(text: text));
    } catch (_) {
      // El portapapeles puede no estar disponible en entornos sin UI.
    }
  }
}

ClipboardGateway createClipboardGateway() => const IoClipboardGateway();
