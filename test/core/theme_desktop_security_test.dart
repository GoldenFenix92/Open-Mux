import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:open_mux/core/security/integrity_verification_service.dart';
import 'package:open_mux/core/theme/theme_config_service.dart';
import 'package:open_mux/platform/desktop/desktop_platform_adapter.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('ThemeConfigService', () {
    test('persiste modo, variantes y colores personalizados', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final prefs = await SharedPreferences.getInstance();
      final service = ThemeConfigService(prefs);
      final controller = ThemeController(service: service);

      await controller.setMode(AppThemeModeOption.dark);
      await controller.setDarkVariant(ThemeVariant.indigoDark);
      await controller.updateCustomColors(
        const CustomThemeColors(
          isDarkBase: false,
          background: Color(0xFFF8FAFC),
          surface: Color(0xFFFFFFFF),
          textPrimary: Color(0xFF0F172A),
          primary: Color(0xFF1D4ED8),
        ),
      );

      final reloaded = service.load();
      expect(reloaded.mode, AppThemeModeOption.custom);
      expect(reloaded.darkVariant, ThemeVariant.indigoDark);
      expect(reloaded.customColors.primary, const Color(0xFF1D4ED8));
      expect(reloaded.customColors.hasAcceptableContrast, isTrue);

      await controller.restoreCustomDefaults(darkBase: true);
      expect(controller.state.customColors.isDarkBase, isTrue);
    });
  });

  group('DesktopPlatformAdapter', () {
    test('WindowsEngineAdapter usa .exe, USERPROFILE y explorer.exe', () {
      const adapter = WindowsEngineAdapter();
      expect(adapter.osId, 'windows');
      expect(adapter.requiresExecutablePermission, isFalse);
      expect(adapter.executableFileName('yt-dlp'), 'yt-dlp.exe');

      final folders = adapter.suggestedDownloadFolders(<String, String>{
        'USERPROFILE': r'C:\Users\demo',
        'SystemDrive': 'C:',
      });
      expect(folders, contains(r'C:\Users\demo\Downloads'));
      final cmd = adapter.openFolderCommand(
        r'C:\Users\demo\Downloads\video.mp4',
        isFile: true,
      );
      expect(cmd.executable, 'explorer.exe');
      expect(cmd.arguments, <String>[
        '/select,',
        r'C:\Users\demo\Downloads\video.mp4',
      ]);
    });

    test(
      'LinuxEngineAdapter evita .exe y rutas C:\\, usa XDG/HOME y xdg-open',
      () {
        const adapter = LinuxEngineAdapter();
        expect(adapter.osId, 'linux');
        expect(adapter.requiresExecutablePermission, isTrue);
        expect(adapter.executableFileName('yt-dlp.exe'), 'yt-dlp');

        final folders = adapter.suggestedDownloadFolders(<String, String>{
          'HOME': '/home/alice',
          'XDG_DOWNLOAD_DIR': r'$HOME/Descargas',
        });
        expect(folders.first, '/home/alice/Descargas');
        expect(folders, contains('/home/alice/Downloads'));
        expect(folders.any((f) => f.contains(r'C:\')), isFalse);

        final cmd = adapter.openFolderCommand(
          '/home/alice/Downloads/video.mp4',
          isFile: true,
        );
        expect(cmd.executable, 'xdg-open');
        expect(cmd.arguments, <String>['/home/alice/Downloads']);
      },
    );
  });

  group('IntegrityVerificationService', () {
    test(
      'detecta coincidencia y discrepancia de SHA-256 contra SHA256SUMS.txt',
      () async {
        SharedPreferences.setMockInitialValues(<String, Object>{});
        final prefs = await SharedPreferences.getInstance();
        const expectedHash =
            'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';

        final matchedService = IntegrityVerificationService(
          prefs,
          manifestLoader: () async => '$expectedHash  open_mux.exe\n',
          executableProbe: () async => (
            executablePath: r'C:\app\open_mux.exe',
            sha256Hex: expectedHash,
            isDesktop: true,
          ),
        );

        final firstRun = await matchedService.verifyOnStartupIfNeeded();
        expect(firstRun, isNotNull);
        expect(firstRun!.status, IntegrityStatus.matched);
        expect(matchedService.hasCheckedOnce, isTrue);

        // En segundo arranque sin verifyOnEveryLaunch, no se ejecuta automáticamente.
        expect(await matchedService.verifyOnStartupIfNeeded(), isNull);

        final mismatchService = IntegrityVerificationService(
          prefs,
          manifestLoader: () async => '$expectedHash  open_mux.exe\n',
          executableProbe: () async => (
            executablePath: r'C:\app\open_mux.exe',
            sha256Hex:
                'bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb',
            isDesktop: true,
          ),
        );
        final bad = await mismatchService.verifyNow();
        expect(bad.status, IntegrityStatus.mismatch);
      },
    );
  });
}
