import 'dart:js_interop';

import 'package:web/web.dart' as web;

import 'notification_gateway_base.dart';

/// Notificaciones del navegador mediante la API Notification.
class WebNotificationGateway implements NotificationGateway {
  const WebNotificationGateway();

  @override
  Future<void> notify({required String title, required String body}) async {
    try {
      var permission = web.Notification.permission;
      if (permission == 'default') {
        permission = (await web.Notification.requestPermission().toDart).toDart;
      }
      if (permission == 'granted') {
        web.Notification(title, web.NotificationOptions(body: body));
      }
    } catch (_) {
      // El navegador puede denegar o no soportar notificaciones.
    }
  }
}

NotificationGateway createNotificationGateway() =>
    const WebNotificationGateway();
