import 'dart:convert';
import 'package:http/http.dart' as http;
import '../config/api_config.dart';
import '../models/conductor.dart';

/// Respuesta de actualización de ubicación
class UbicacionResponse {
  final String codigoConductor;
  final String nombre;
  final String latitud;
  final String longitud;
  final bool isDisponible;
  final String ultimaActualizacion;

  UbicacionResponse({
    required this.codigoConductor,
    required this.nombre,
    required this.latitud,
    required this.longitud,
    required this.isDisponible,
    required this.ultimaActualizacion,
  });

  factory UbicacionResponse.fromJson(Map<String, dynamic> json) {
    return UbicacionResponse(
      codigoConductor: json['codigo_conductor'] ?? '',
      nombre: json['nombre'] ?? '',
      latitud: json['latitud'] ?? '0',
      longitud: json['longitud'] ?? '0',
      isDisponible: json['is_disponible'] ?? false,
      ultimaActualizacion: json['ultima_actualizacion'] ?? '',
    );
  }
}

/// Servicio para manejar las operaciones de conductores
class ConductorService {
  /// Obtener todos los conductores desde el backend
  static Future<List<Conductor>> getConductores() async {
    try {
      final uri = Uri.parse('${ApiConfig.baseUrl}${ApiConfig.conductoresEndpoint}');
      
      final response = await http.get(
        uri,
        headers: ApiConfig.defaultHeaders,
      ).timeout(
        Duration(seconds: ApiConfig.connectionTimeout),
      );

      if (response.statusCode == 200) {
        final List<dynamic> jsonList = json.decode(response.body);
        return jsonList.map((json) => Conductor.fromJson(json)).toList();
      } else {
        throw Exception('Error al obtener conductores: ${response.statusCode}');
      }
    } catch (e) {
      throw Exception('Error de conexión: $e');
    }
  }

  /// Actualizar la ubicación del conductor
  static Future<UbicacionResponse> actualizarUbicacion({
    required String codigoConductor,
    required double latitud,
    required double longitud,
  }) async {
    try {
      final uri = Uri.parse(
          '${ApiConfig.baseUrl}${ApiConfig.conductoresEndpoint}$codigoConductor/ubicacion');

      final response = await http.put(
        uri,
        headers: ApiConfig.defaultHeaders,
        body: json.encode({
          'latitud': latitud,
          'longitud': longitud,
        }),
      ).timeout(
        Duration(seconds: ApiConfig.connectionTimeout),
      );

      if (response.statusCode == 200) {
        final Map<String, dynamic> jsonData = json.decode(response.body);
        return UbicacionResponse.fromJson(jsonData);
      } else {
        throw Exception('Error al actualizar ubicación: ${response.statusCode}');
      }
    } catch (e) {
      throw Exception('Error de conexión: $e');
    }
  }
}
