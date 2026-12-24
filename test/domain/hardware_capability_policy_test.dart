import 'package:flutter_test/flutter_test.dart';
import 'package:open_mux/features/hardware/domain/entities/hardware_profile.dart';
import 'package:open_mux/features/hardware/domain/services/hardware_capability_policy.dart';

void main() {
  group('HardwareCapabilityPolicy.classifyIo', () {
    test('clasifica según los umbrales de CPU y RAM', () {
      expect(
        HardwareCapabilityPolicy.classifyIo(
          cpuCores: 16,
          totalMemoryMb: 32768,
          availableMemoryMb: 20000,
        ),
        HardwareCapabilityLevel.extreme,
      );
      expect(
        HardwareCapabilityPolicy.classifyIo(
          cpuCores: 8,
          totalMemoryMb: 16384,
          availableMemoryMb: 10000,
        ),
        HardwareCapabilityLevel.high,
      );
      expect(
        HardwareCapabilityPolicy.classifyIo(
          cpuCores: 4,
          totalMemoryMb: 8192,
          availableMemoryMb: 4000,
        ),
        HardwareCapabilityLevel.medium,
      );
      expect(
        HardwareCapabilityPolicy.classifyIo(
          cpuCores: 2,
          totalMemoryMb: 4096,
          availableMemoryMb: 2000,
        ),
        HardwareCapabilityLevel.low,
      );
    });

    test('respeta los límites exactos de cada nivel', () {
      expect(
        HardwareCapabilityPolicy.classifyIo(
          cpuCores: 8,
          totalMemoryMb: 16383,
          availableMemoryMb: 8000,
        ),
        HardwareCapabilityLevel.medium,
      );
      expect(
        HardwareCapabilityPolicy.classifyIo(
          cpuCores: 4,
          totalMemoryMb: 8192,
          availableMemoryMb: 5000,
        ),
        HardwareCapabilityLevel.medium,
      );
      expect(
        HardwareCapabilityPolicy.classifyIo(
          cpuCores: 3,
          totalMemoryMb: 32768,
          availableMemoryMb: 20000,
        ),
        HardwareCapabilityLevel.low,
      );
    });

    test('degrada un nivel si la RAM disponible es menor que 1 GB', () {
      expect(
        HardwareCapabilityPolicy.classifyIo(
          cpuCores: 16,
          totalMemoryMb: 32768,
          availableMemoryMb: 512,
        ),
        HardwareCapabilityLevel.high,
      );
      expect(
        HardwareCapabilityPolicy.classifyIo(
          cpuCores: 8,
          totalMemoryMb: 16384,
          availableMemoryMb: 1023,
        ),
        HardwareCapabilityLevel.medium,
      );
      expect(
        HardwareCapabilityPolicy.classifyIo(
          cpuCores: 1,
          totalMemoryMb: 2048,
          availableMemoryMb: 200,
        ),
        HardwareCapabilityLevel.low,
      );
    });

    test('sin memoria accesible nunca concede nivel extremo', () {
      expect(
        HardwareCapabilityPolicy.classifyIo(cpuCores: 32),
        HardwareCapabilityLevel.high,
      );
      expect(
        HardwareCapabilityPolicy.classifyIo(cpuCores: 8),
        HardwareCapabilityLevel.medium,
      );
      expect(
        HardwareCapabilityPolicy.classifyIo(cpuCores: 4),
        HardwareCapabilityLevel.low,
      );
    });
  });

  group('HardwareCapabilityPolicy.classifyWeb', () {
    test('perfil alto solo con señales suficientes y nunca extremo', () {
      final level = HardwareCapabilityPolicy.classifyWeb(
        hardwareConcurrency: 16,
        deviceMemoryGb: 8,
        viewportWidth: 1920,
        viewportHeight: 1080,
        hasMediaRecording: true,
        hasMediaSource: true,
      );
      expect(level, HardwareCapabilityLevel.high);
      expect(level, isNot(HardwareCapabilityLevel.extreme));
    });

    test('deviceMemory ausente se asume como 4 GB (conservador)', () {
      expect(
        HardwareCapabilityPolicy.classifyWeb(
          hardwareConcurrency: 8,
          deviceMemoryGb: null,
          viewportWidth: 1920,
          viewportHeight: 1080,
          hasMediaRecording: true,
          hasMediaSource: true,
        ),
        HardwareCapabilityLevel.medium,
      );
      expect(
        HardwareCapabilityPolicy.classifyWeb(
          hardwareConcurrency: 16,
          deviceMemoryGb: null,
          viewportWidth: 1920,
          viewportHeight: 1080,
          hasMediaRecording: true,
          hasMediaSource: true,
        ),
        HardwareCapabilityLevel.medium,
      );
    });

    test('sin capacidades de medios o con ventana pequeña baja el nivel', () {
      expect(
        HardwareCapabilityPolicy.classifyWeb(
          hardwareConcurrency: 8,
          deviceMemoryGb: 8,
          viewportWidth: 1440,
          viewportHeight: 900,
          hasMediaRecording: false,
          hasMediaSource: true,
        ),
        HardwareCapabilityLevel.low,
      );
      expect(
        HardwareCapabilityPolicy.classifyWeb(
          hardwareConcurrency: 8,
          deviceMemoryGb: 8,
          viewportWidth: 800,
          viewportHeight: 600,
          hasMediaRecording: true,
          hasMediaSource: true,
        ),
        HardwareCapabilityLevel.medium,
      );
      expect(
        HardwareCapabilityPolicy.classifyWeb(
          hardwareConcurrency: 2,
          deviceMemoryGb: 2,
          viewportWidth: 1920,
          viewportHeight: 1080,
          hasMediaRecording: true,
          hasMediaSource: true,
        ),
        HardwareCapabilityLevel.low,
      );
    });
  });
}
