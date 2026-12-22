import 'clipboard_gateway_stub.dart'
    if (dart.library.io) 'clipboard_gateway_io.dart'
    if (dart.library.js_interop) 'clipboard_gateway_web.dart'
    as implementation;

import 'clipboard_gateway_base.dart';

export 'clipboard_gateway_base.dart';

ClipboardGateway createClipboardGateway() =>
    implementation.createClipboardGateway();
