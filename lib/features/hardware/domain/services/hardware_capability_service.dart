import '../entities/hardware_profile.dart';

/// Contrato común para analizar el hardware disponible en cada entorno.
///
/// Las implementaciones concretas se seleccionan por importación condicional
/// (Web frente a IO/escritorio y móvil), de modo que el dominio no conoce
/// `dart:io` ni APIs del navegador.
abstract interface class HardwareCapabilityService {
  Future<HardwareProfile> analyze();
}
