import 'dart:js_interop';

import 'package:web/web.dart' as web;

import 'clipboard_gateway_base.dart';

/// Portapapeles del navegador mediante la API asíncrona Clipboard.
class WebClipboardGateway implements ClipboardGateway {
  const WebClipboardGateway();

  @override
  Future<String?> readText() async {
    try {
      final text = await web.window.navigator.clipboard.readText().toDart;
      final trimmed = text.toDart.trim();
      return trimmed.isEmpty ? null : trimmed;
    } catch (_) {
      // Sin permiso o sin gesto de usuario: se ignora la detección automática.
      return null;
    }
  }

  @override
  Future<void> writeText(String text) async {
    try {
      await web.window.navigator.clipboard.writeText(text).toDart;
    } catch (_) {
      // Algunos navegadores bloquean la escritura sin gesto de usuario.
    }
  }
}

ClipboardGateway createClipboardGateway() => const WebClipboardGateway();
