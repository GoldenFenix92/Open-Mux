import 'notification_gateway_base.dart';

/// En escritorio/móvil sin plugin nativo las notificaciones son no-op.
NotificationGateway createNotificationGateway() =>
    const NoopNotificationGateway();
