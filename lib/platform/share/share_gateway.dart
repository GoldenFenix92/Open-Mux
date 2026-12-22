import 'package:share_plus/share_plus.dart';

/// Hoja de compartir nativa (Web Share API en navegadores compatibles).
abstract interface class ShareGateway {
  Future<bool> shareText(String text, {String? subject});

  Future<bool> shareFile(String path, {String? text});
}

class PlatformShareGateway implements ShareGateway {
  const PlatformShareGateway();

  @override
  Future<bool> shareText(String text, {String? subject}) async {
    try {
      await SharePlus.instance.share(ShareParams(text: text, subject: subject));
      return true;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool> shareFile(String path, {String? text}) async {
    try {
      await SharePlus.instance.share(
        ShareParams(files: <XFile>[XFile(path)], text: text),
      );
      return true;
    } catch (_) {
      return false;
    }
  }
}

class NoopShareGateway implements ShareGateway {
  const NoopShareGateway();

  @override
  Future<bool> shareText(String text, {String? subject}) async => false;

  @override
  Future<bool> shareFile(String path, {String? text}) async => false;
}

ShareGateway createShareGateway() => const PlatformShareGateway();
