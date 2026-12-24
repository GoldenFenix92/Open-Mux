import 'download_gateway_stub.dart'
    if (dart.library.io) 'download_gateway_io.dart'
    if (dart.library.js_interop) 'download_gateway_web.dart'
    as implementation;

import 'download_gateway_base.dart';

export 'download_gateway_base.dart';

DownloadGateway createDownloadGateway() =>
    implementation.createDownloadGateway();
