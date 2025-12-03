import '../models/conductor.dart';

/// Clase singleton para manejar la sesión del usuario actual
class UserSession {
  static final UserSession _instance = UserSession._internal();
  
  factory UserSession() {
    return _instance;
  }
  
  UserSession._internal();

  // Conductor actualmente seleccionado
  Conductor? _conductorActual;

  /// Obtener el conductor actual
  Conductor? get conductorActual => _conductorActual;

  /// Verificar si hay un conductor logueado
  bool get isLoggedIn => _conductorActual != null;

  /// Establecer el conductor actual (login)
  void setConductor(Conductor conductor) {
    _conductorActual = conductor;
  }

  /// Cerrar sesión
  void logout() {
    _conductorActual = null;
  }

  /// Obtener el nombre del conductor actual
  String get nombreConductor => _conductorActual?.nombre ?? 'Sin usuario';

  /// Obtener el código del conductor actual
  String get codigoConductor => _conductorActual?.codigoConductor ?? '';

  /// Obtener el teléfono del conductor actual
  String get telefonoConductor => _conductorActual?.telefono ?? '';

  /// Obtener el vehículo del conductor actual
  String get vehiculoConductor => _conductorActual?.vehiculo ?? '';

  /// Obtener la placa del conductor actual
  String get placaConductor => _conductorActual?.placa ?? '';

  /// Obtener el tipo de vehículo del conductor actual
  String get tipoVehiculoConductor => _conductorActual?.tipoVehiculo ?? '';
}
