import 'dart:async';
import 'dart:io';

import 'package:receive_sharing_intent/receive_sharing_intent.dart';

import 'share_intent_gateway_base.dart';

/// Recibe texto/enlaces compartidos en Android e iOS.
class MobileShareIntentGateway implements ShareIntentGateway {
  final StreamController<Uri> _links = StreamController<Uri>.broadcast();
  StreamSubscription<List<SharedMediaFile>>? _subscription;
  bool _initialized = false;

  @override
  bool get isSupported => Platform.isAndroid || Platform.isIOS;

  @override
  Stream<Uri> get links => _links.stream;

  @override
  Future<void> initialize() async {
    if (_initialized || !isSupported) return;
    _initialized = true;
    try {
      final initial = await ReceiveSharingIntent.instance.getInitialMedia();
      _emit(initial);
    } catch (_) {
      // Sin actividad de compartir inicial o plugin no registrado.
    }
    try {
      _subscription = ReceiveSharingIntent.instance.getMediaStream().listen(
        _emit,
        onError: (_) {},
      );
    } catch (_) {
      // La plataforma no soporta el stream de compartir.
    }
  }

  void _emit(List<SharedMediaFile> files) {
    for (final file in files) {
      for (final candidate in <String>[file.path, ?file.message]) {
        final text = candidate.trim();
        if (text.isEmpty) continue;
        final uri = Uri.tryParse(text);
        if (uri != null &&
            (uri.scheme == 'http' || uri.scheme == 'https') &&
            uri.host.isNotEmpty) {
          _links.add(uri);
        }
      }
    }
  }

  @override
  Future<void> dispose() async {
    await _subscription?.cancel();
    _subscription = null;
    await _links.close();
  }
}

ShareIntentGateway createShareIntentGateway() => MobileShareIntentGateway();
