/// Notificaciones locales best-effort al completar o fallar tareas.
abstract interface class NotificationGateway {
  Future<void> notify({required String title, required String body});
}

class NoopNotificationGateway implements NotificationGateway {
  const NoopNotificationGateway();

  @override
  Future<void> notify({required String title, required String body}) async {}
}
