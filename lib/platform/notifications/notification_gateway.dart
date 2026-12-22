import 'notification_gateway_stub.dart'
    if (dart.library.io) 'notification_gateway_io.dart'
    if (dart.library.js_interop) 'notification_gateway_web.dart'
    as implementation;

import 'notification_gateway_base.dart';

export 'notification_gateway_base.dart';

NotificationGateway createNotificationGateway() =>
    implementation.createNotificationGateway();
