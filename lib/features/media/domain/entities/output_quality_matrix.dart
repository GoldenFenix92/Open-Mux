import '../../../hardware/domain/entities/hardware_profile.dart';
import './quality_option.dart';

/// Matriz de calidades de salida ya evaluada para un [HardwareProfile].
class OutputQualityMatrix {
  OutputQualityMatrix({
    required this.profile,
    required List<EvaluatedQualityOption> videoContainers,
    required List<EvaluatedQualityOption> videoCodecs,
    required List<EvaluatedQualityOption> resolutions,
    required List<EvaluatedQualityOption> frameRates,
    required List<EvaluatedQualityOption> audioFormats,
    required List<EvaluatedQualityOption> audioBitrates,
  }) : videoContainers = List.unmodifiable(videoContainers),
       videoCodecs = List.unmodifiable(videoCodecs),
       resolutions = List.unmodifiable(resolutions),
       frameRates = List.unmodifiable(frameRates),
       audioFormats = List.unmodifiable(audioFormats),
       audioBitrates = List.unmodifiable(audioBitrates);

  final HardwareProfile profile;
  final List<EvaluatedQualityOption> videoContainers;
  final List<EvaluatedQualityOption> videoCodecs;
  final List<EvaluatedQualityOption> resolutions;
  final List<EvaluatedQualityOption> frameRates;
  final List<EvaluatedQualityOption> audioFormats;
  final List<EvaluatedQualityOption> audioBitrates;

  EvaluatedQualityOption? containerById(String id) =>
      _find(videoContainers, id);

  EvaluatedQualityOption? codecById(String id) => _find(videoCodecs, id);

  EvaluatedQualityOption? resolutionById(String id) => _find(resolutions, id);

  EvaluatedQualityOption? frameRateById(String id) => _find(frameRates, id);

  EvaluatedQualityOption? audioFormatById(String id) =>
      _find(audioFormats, id);

  EvaluatedQualityOption? audioBitrateById(String id) =>
      _find(audioBitrates, id);

  /// Alias histórico para el bitrate de audio (originalmente solo MP3).
  List<EvaluatedQualityOption> get mp3Bitrates => audioBitrates;

  EvaluatedQualityOption? mp3BitrateById(String id) =>
      audioBitrateById(id);

  /// Todas las opciones evaluadas, agrupadas por dimensión.
  List<EvaluatedQualityOption> get allOptions => <EvaluatedQualityOption>[
    ...videoContainers,
    ...videoCodecs,
    ...resolutions,
    ...frameRates,
    ...audioFormats,
    ...audioBitrates,
  ];

  static EvaluatedQualityOption? _find(
    List<EvaluatedQualityOption> options,
    String id,
  ) {
    for (final option in options) {
      if (option.option.id == id) return option;
    }
    return null;
  }
}
