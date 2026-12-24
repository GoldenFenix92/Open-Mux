import 'dart:ffi' show Abi;
import 'dart:io';
import 'dart:isolate';

import 'package:system_info2/system_info2.dart';

import '../../../../platform/process/process_runner.dart';
import '../domain/entities/hardware_profile.dart';
import '../domain/services/hardware_capability_policy.dart';
import '../domain/services/hardware_capability_service.dart';

/// Adaptador de escritorio y móvil de [HardwareCapabilityService].
///
/// Usa `dart:io` para CPU/plataforma y `system_info2` para memoria física.
/// Las sondas de memoria se ejecutan en un isolate para no bloquear la UI y
/// cada lectura está protegida: si el sistema no expone un dato, se devuelve
/// `null` y la clasificación sigue siendo conservadora.
///
/// Si se inyecta un [ProcessRunner], también consulta `ffmpeg -encoders` para
/// conocer los códecs que realmente puede producir el motor local.
class IoHardwareCapabilityService implements HardwareCapabilityService {
  const IoHardwareCapabilityService({this.processRunner});

  final ProcessRunner? processRunner;

  @override
  Future<HardwareProfile> analyze() async {
    final os = Platform.operatingSystem;
    final isMobile = Platform.isAndroid || Platform.isIOS;
    final platformKind = isMobile
        ? HardwarePlatformKind.mobile
        : HardwarePlatformKind.desktop;

    final reportedCores = Platform.numberOfProcessors;
    final cores = reportedCores < 1 ? 1 : reportedCores;

    (int? totalMb, int? availableMb) memory;
    try {
      memory = await Isolate.run(_probeMemory);
    } catch (_) {
      memory = (null, null);
    }

    var totalMemoryMb = memory.$1;
    var availableMemoryMb = memory.$2;
    if (totalMemoryMb != null && totalMemoryMb <= 0) totalMemoryMb = null;
    if (availableMemoryMb != null && availableMemoryMb < 0) {
      availableMemoryMb = null;
    }
    if (totalMemoryMb != null &&
        availableMemoryMb != null &&
        availableMemoryMb > totalMemoryMb) {
      availableMemoryMb = totalMemoryMb;
    }

    final level = HardwareCapabilityPolicy.classifyIo(
      cpuCores: cores,
      totalMemoryMb: totalMemoryMb,
      availableMemoryMb: availableMemoryMb,
    );

    final architecture = Abi.current().toString().replaceFirst('Abi.', '');

    final codecProbe = await _probeFfmpegCodecs();

    final notes = <String>[
      if (totalMemoryMb == null)
        'No se pudo leer la memoria física total en este sistema; la clasificación se basa solo en núcleos de CPU y es conservadora.'
      else if (availableMemoryMb == null)
        'La memoria disponible no está expuesta por el sistema; se usó la memoria total para clasificar.'
      else if (availableMemoryMb <
          HardwareCapabilityPolicy.lowAvailableMemoryMb)
        'La memoria disponible es inferior a 1 GB; se degradó un nivel de capacidad por seguridad.',
      if (isMobile)
        'En dispositivos móviles el rendimiento sostenido también depende de la batería y la temperatura.',
      'Los datos de memoria pueden variar mientras se ejecutan otras aplicaciones.',
      if (codecProbe != null) codecProbe.note,
    ];

    return HardwareProfile(
      platformKind: platformKind,
      level: level,
      cpuCores: cores,
      totalMemoryMb: totalMemoryMb,
      availableMemoryMb: availableMemoryMb,
      operatingSystem: os,
      architecture: architecture,
      supportedVideoCodecs: List.unmodifiable(
        codecProbe?.videoCodecs ?? const <String>[],
      ),
      supportedAudioCodecs: List.unmodifiable(
        codecProbe?.audioCodecs ?? const <String>[],
      ),
      codecsProbed: codecProbe != null,
      notes: List.unmodifiable(notes),
    );
  }

  Future<_FfmpegCodecProbe?> _probeFfmpegCodecs() async {
    final runner = processRunner;
    if (runner == null || !runner.supportsProcesses) return null;
    try {
      final result = await runner.run('ffmpeg', const <String>[
        '-hide_banner',
        '-encoders',
      ], timeout: const Duration(seconds: 12));
      if (!result.isSuccess) {
        return const _FfmpegCodecProbe(
          videoCodecs: <String>[],
          audioCodecs: <String>[],
          note:
              'No se pudo consultar FFmpeg para detectar códecs locales; se aplican las reglas generales del perfil.',
        );
      }
      final tokens = '${result.stdout}\n${result.stderr}'
          .toLowerCase()
          .split(RegExp(r'\s+'))
          .toSet();

      bool hasAny(List<String> encoders) =>
          encoders.any((encoder) => tokens.contains(encoder));

      final video = <String>[
        if (hasAny(const <String>[
          'libx264',
          'h264_nvenc',
          'h264_qsv',
          'h264_amf',
          'h264_videotoolbox',
        ]))
          'h264',
        if (hasAny(const <String>['libvpx-vp9', 'vp9_vaapi', 'vp9_qsv'])) 'vp9',
        if (hasAny(const <String>[
          'libsvtav1',
          'libaom-av1',
          'librav1e',
          'av1_nvenc',
          'av1_qsv',
        ]))
          'av1',
      ];
      final audio = <String>[
        if (hasAny(const <String>['libmp3lame'])) 'mp3',
        if (hasAny(const <String>['aac'])) 'aac',
        if (hasAny(const <String>['libopus', 'opus'])) 'opus',
      ];

      final note =
          'FFmpeg detectado: códecs de video [${video.isEmpty ? 'ninguno' : video.join(', ')}]; '
          'códecs de audio [${audio.isEmpty ? 'ninguno' : audio.join(', ')}].';
      return _FfmpegCodecProbe(
        videoCodecs: video,
        audioCodecs: audio,
        note: note,
      );
    } catch (_) {
      return null;
    }
  }
}

class _FfmpegCodecProbe {
  const _FfmpegCodecProbe({
    required this.videoCodecs,
    required this.audioCodecs,
    required this.note,
  });

  final List<String> videoCodecs;
  final List<String> audioCodecs;
  final String note;
}

/// Sonda ejecutada en un isolate: devuelve (RAM total MiB, RAM disponible MiB).
(int?, int?) _probeMemory() {
  int? totalMb;
  int? availableMb;

  try {
    totalMb = (SysInfo.getTotalPhysicalMemory() / (1024 * 1024)).round();
  } catch (_) {
    totalMb = null;
  }

  try {
    availableMb = (SysInfo.getAvailablePhysicalMemory() / (1024 * 1024))
        .round();
  } catch (_) {
    availableMb = null;
  }

  return (totalMb, availableMb);
}
