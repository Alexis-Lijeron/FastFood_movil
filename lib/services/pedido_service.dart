import 'dart:convert';
import 'package:http/http.dart' as http;
import '../config/api_config.dart';
import '../models/pedido.dart';
import '../models/historial_pedidos.dart';
import '../models/detalle_pedido.dart';

/// Estados válidos de un pedido
enum EstadoPedido {
  SOLICITADO,
  ASIGNADO,
  ACEPTADO,
  EN_RESTAURANTE,
  RECOGIO_PEDIDO,
  EN_CAMINO,
  ENTREGADO,
  CANCELADO,
}

/// Respuesta al aceptar un pedido
class AceptarPedidoResponse {
  final String mensaje;
  final String codigoPedido;
  final String estado;
  final double total;
  final double latitudDestino;
  final double longitudDestino;

  AceptarPedidoResponse({
    required this.mensaje,
    required this.codigoPedido,
    required this.estado,
    required this.total,
    required this.latitudDestino,
    required this.longitudDestino,
  });

  factory AceptarPedidoResponse.fromJson(Map<String, dynamic> json) {
    final pedido = json['pedido'] ?? {};
    final destino = pedido['destino'] ?? {};
    return AceptarPedidoResponse(
      mensaje: json['mensaje'] ?? '',
      codigoPedido: pedido['codigo_pedido'] ?? '',
      estado: pedido['estado'] ?? '',
      total: (pedido['total'] is int)
          ? (pedido['total'] as int).toDouble()
          : (pedido['total'] as double?) ?? 0.0,
      latitudDestino: (destino['latitud'] as num?)?.toDouble() ?? 0.0,
      longitudDestino: (destino['longitud'] as num?)?.toDouble() ?? 0.0,
    );
  }
}

/// Respuesta al rechazar un pedido
class RechazarPedidoResponse {
  final String mensaje;
  final String detalle;
  final bool conductorLiberado;

  RechazarPedidoResponse({
    required this.mensaje,
    required this.detalle,
    required this.conductorLiberado,
  });

  factory RechazarPedidoResponse.fromJson(Map<String, dynamic> json) {
    return RechazarPedidoResponse(
      mensaje: json['mensaje'] ?? '',
      detalle: json['detalle'] ?? '',
      conductorLiberado: json['conductor_liberado'] ?? false,
    );
  }
}

/// Servicio para manejar las operaciones de pedidos
class PedidoService {
  /// Obtener los pedidos activos de un conductor
  static Future<List<Pedido>> getPedidosConductor(String codigoConductor) async {
    try {
      final uri = Uri.parse(
          '${ApiConfig.baseUrl}${ApiConfig.conductoresEndpoint}$codigoConductor/pedidos');

      final response = await http.get(
        uri,
        headers: ApiConfig.defaultHeaders,
      ).timeout(
        Duration(seconds: ApiConfig.connectionTimeout),
      );

      if (response.statusCode == 200) {
        final List<dynamic> jsonList = json.decode(response.body);
        return jsonList.map((json) => Pedido.fromJson(json)).toList();
      } else {
        throw Exception('Error al obtener pedidos: ${response.statusCode}');
      }
    } catch (e) {
      throw Exception('Error de conexión: $e');
    }
  }

  /// Obtener el historial de pedidos de un conductor
  static Future<HistorialPedidos> getHistorialConductor(String codigoConductor) async {
    try {
      final uri = Uri.parse(
          '${ApiConfig.baseUrl}${ApiConfig.conductoresEndpoint}$codigoConductor/historial');

      final response = await http.get(
        uri,
        headers: ApiConfig.defaultHeaders,
      ).timeout(
        Duration(seconds: ApiConfig.connectionTimeout),
      );

      if (response.statusCode == 200) {
        final Map<String, dynamic> jsonData = json.decode(response.body);
        return HistorialPedidos.fromJson(jsonData);
      } else {
        throw Exception('Error al obtener historial: ${response.statusCode}');
      }
    } catch (e) {
      throw Exception('Error de conexión: $e');
    }
  }

  /// Obtener el detalle completo de un pedido
  static Future<DetallePedido> getDetallePedido({
    required String codigoConductor,
    required String codigoPedido,
  }) async {
    try {
      final uri = Uri.parse(
          '${ApiConfig.baseUrl}${ApiConfig.conductoresEndpoint}$codigoConductor/pedidos/$codigoPedido');

      final response = await http.get(
        uri,
        headers: ApiConfig.defaultHeaders,
      ).timeout(
        Duration(seconds: ApiConfig.connectionTimeout),
      );

      if (response.statusCode == 200) {
        final Map<String, dynamic> jsonData = json.decode(response.body);
        return DetallePedido.fromJson(jsonData);
      } else {
        throw Exception('Error al obtener detalle del pedido: ${response.statusCode}');
      }
    } catch (e) {
      throw Exception('Error de conexión: $e');
    }
  }

  /// Aceptar un pedido
  static Future<AceptarPedidoResponse> aceptarPedido({
    required String codigoConductor,
    required String codigoPedido,
  }) async {
    try {
      final uri = Uri.parse(
          '${ApiConfig.baseUrl}${ApiConfig.conductoresEndpoint}$codigoConductor/pedidos/$codigoPedido/aceptar');

      final response = await http.put(
        uri,
        headers: ApiConfig.defaultHeaders,
      ).timeout(
        Duration(seconds: ApiConfig.connectionTimeout),
      );

      if (response.statusCode == 200) {
        final Map<String, dynamic> jsonData = json.decode(response.body);
        return AceptarPedidoResponse.fromJson(jsonData);
      } else {
        final error = json.decode(response.body);
        throw Exception(error['detail'] ?? 'Error al aceptar pedido: ${response.statusCode}');
      }
    } catch (e) {
      throw Exception('Error: $e');
    }
  }

  /// Rechazar un pedido
  static Future<RechazarPedidoResponse> rechazarPedido({
    required String codigoConductor,
    required String codigoPedido,
  }) async {
    try {
      final uri = Uri.parse(
          '${ApiConfig.baseUrl}${ApiConfig.conductoresEndpoint}$codigoConductor/pedidos/$codigoPedido/rechazar');

      final response = await http.put(
        uri,
        headers: ApiConfig.defaultHeaders,
      ).timeout(
        Duration(seconds: ApiConfig.connectionTimeout),
      );

      if (response.statusCode == 200) {
        final Map<String, dynamic> jsonData = json.decode(response.body);
        return RechazarPedidoResponse.fromJson(jsonData);
      } else {
        final error = json.decode(response.body);
        throw Exception(error['detail'] ?? 'Error al rechazar pedido: ${response.statusCode}');
      }
    } catch (e) {
      throw Exception('Error: $e');
    }
  }

  /// Actualizar el estado de un pedido
  static Future<Map<String, dynamic>> actualizarEstadoPedido({
    required String codigoConductor,
    required String codigoPedido,
    required EstadoPedido nuevoEstado,
  }) async {
    try {
      final uri = Uri.parse(
          '${ApiConfig.baseUrl}${ApiConfig.conductoresEndpoint}$codigoConductor/pedidos/$codigoPedido/estado?nuevo_estado=${nuevoEstado.name}');

      final response = await http.put(
        uri,
        headers: ApiConfig.defaultHeaders,
      ).timeout(
        Duration(seconds: ApiConfig.connectionTimeout),
      );

      if (response.statusCode == 200) {
        return json.decode(response.body);
      } else {
        final error = json.decode(response.body);
        throw Exception(error['detail'] ?? 'Error al actualizar estado: ${response.statusCode}');
      }
    } catch (e) {
      throw Exception('Error: $e');
    }
  }

  /// Obtener el siguiente estado válido para un pedido
  static EstadoPedido? getSiguienteEstado(String estadoActual) {
    final flujo = [
      EstadoPedido.SOLICITADO,
      EstadoPedido.ASIGNADO,
      EstadoPedido.ACEPTADO,
      EstadoPedido.EN_RESTAURANTE,
      EstadoPedido.RECOGIO_PEDIDO,
      EstadoPedido.EN_CAMINO,
      EstadoPedido.ENTREGADO,
    ];

    final estadoEnum = EstadoPedido.values.firstWhere(
      (e) => e.name == estadoActual.toUpperCase(),
      orElse: () => EstadoPedido.SOLICITADO,
    );

    final index = flujo.indexOf(estadoEnum);
    if (index >= 0 && index < flujo.length - 1) {
      return flujo[index + 1];
    }
    return null;
  }

  /// Verificar si un pedido puede ser rechazado
  static bool puedeRechazar(String estado) {
    return estado.toUpperCase() == 'ASIGNADO';
  }

  /// Verificar si un pedido puede ser aceptado
  static bool puedeAceptar(String estado) {
    return estado.toUpperCase() == 'ASIGNADO';
  }
}

