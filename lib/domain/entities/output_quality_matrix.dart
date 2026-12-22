import 'hardware_profile.dart';
import 'quality_option.dart';

/// Matriz de calidades de salida ya evaluada para un [HardwareProfile].
class OutputQualityMatrix {
  OutputQualityMatrix({
    required this.profile,
    required List<EvaluatedQualityOption> videoContainers,
    required List<EvaluatedQualityOption> resolutions,
    required List<EvaluatedQualityOption> frameRates,
    required List<EvaluatedQualityOption> mp3Bitrates,
  }) : videoContainers = List.unmodifiable(videoContainers),
       resolutions = List.unmodifiable(resolutions),
       frameRates = List.unmodifiable(frameRates),
       mp3Bitrates = List.unmodifiable(mp3Bitrates);

  final HardwareProfile profile;
  final List<EvaluatedQualityOption> videoContainers;
  final List<EvaluatedQualityOption> resolutions;
  final List<EvaluatedQualityOption> frameRates;
  final List<EvaluatedQualityOption> mp3Bitrates;

  EvaluatedQualityOption? containerById(String id) =>
      _find(videoContainers, id);

  EvaluatedQualityOption? resolutionById(String id) => _find(resolutions, id);

  EvaluatedQualityOption? frameRateById(String id) => _find(frameRates, id);

  EvaluatedQualityOption? mp3BitrateById(String id) =>
      _find(mp3Bitrates, id);

  /// Todas las opciones evaluadas, agrupadas por dimensión.
  List<EvaluatedQualityOption> get allOptions => <EvaluatedQualityOption>[
    ...videoContainers,
    ...resolutions,
    ...frameRates,
    ...mp3Bitrates,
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
