import 'share_intent_gateway_stub.dart'
    if (dart.library.io) 'share_intent_gateway_io.dart'
    as implementation;

import 'share_intent_gateway_base.dart';

export 'share_intent_gateway_base.dart';

ShareIntentGateway createShareIntentGateway() =>
    implementation.createShareIntentGateway();
