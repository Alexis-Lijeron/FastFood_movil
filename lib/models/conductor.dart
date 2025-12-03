/// Modelo de Conductor
class Conductor {
  final String nombre;
  final String placa;
  final String tipoVehiculo;
  final String vehiculo;
  final String telefono;
  final String latitud;
  final String longitud;
  final bool isDisponible;
  final String codigoConductor;
  final String ultimaActualizacion;

  Conductor({
    required this.nombre,
    required this.placa,
    required this.tipoVehiculo,
    required this.vehiculo,
    required this.telefono,
    required this.latitud,
    required this.longitud,
    required this.isDisponible,
    required this.codigoConductor,
    required this.ultimaActualizacion,
  });

  /// Crear un Conductor desde JSON
  factory Conductor.fromJson(Map<String, dynamic> json) {
    return Conductor(
      nombre: json['nombre'] ?? '',
      placa: json['placa'] ?? '',
      tipoVehiculo: json['tipo_vehiculo'] ?? '',
      vehiculo: json['vehiculo'] ?? '',
      telefono: json['telefono'] ?? '',
      latitud: json['latitud'] ?? '0',
      longitud: json['longitud'] ?? '0',
      isDisponible: json['is_disponible'] ?? false,
      codigoConductor: json['codigo_conductor'] ?? '',
      ultimaActualizacion: json['ultima_actualizacion'] ?? '',
    );
  }

  /// Convertir a JSON
  Map<String, dynamic> toJson() {
    return {
      'nombre': nombre,
      'placa': placa,
      'tipo_vehiculo': tipoVehiculo,
      'vehiculo': vehiculo,
      'telefono': telefono,
      'latitud': latitud,
      'longitud': longitud,
      'is_disponible': isDisponible,
      'codigo_conductor': codigoConductor,
      'ultima_actualizacion': ultimaActualizacion,
    };
  }

  /// Obtener el ícono según el tipo de vehículo
  String get vehiculoIcono {
    switch (tipoVehiculo.toUpperCase()) {
      case 'MOTO':
        return '🏍️';
      case 'AUTO':
        return '🚗';
      default:
        return '🚙';
    }
  }

  @override
  String toString() {
    return 'Conductor(nombre: $nombre, placa: $placa, vehiculo: $vehiculo)';
  }
}
