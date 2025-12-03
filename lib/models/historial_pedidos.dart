import 'pedido.dart';

/// Modelo para el historial de pedidos del conductor
class HistorialPedidos {
  final String conductor;
  final String codigoConductor;
  final int totalPedidos;
  final List<PedidoResumen> pedidos;

  HistorialPedidos({
    required this.conductor,
    required this.codigoConductor,
    required this.totalPedidos,
    required this.pedidos,
  });

  /// Crear desde JSON
  factory HistorialPedidos.fromJson(Map<String, dynamic> json) {
    return HistorialPedidos(
      conductor: json['conductor'] ?? '',
      codigoConductor: json['codigo_conductor'] ?? '',
      totalPedidos: json['total_pedidos'] ?? 0,
      pedidos: (json['pedidos'] as List<dynamic>?)
              ?.map((p) => PedidoResumen.fromJson(p))
              .toList() ??
          [],
    );
  }
}

/// Modelo resumido de pedido (para historial)
class PedidoResumen {
  final String codigoPedido;
  final String fecha;
  final double total;
  final String estado;

  PedidoResumen({
    required this.codigoPedido,
    required this.fecha,
    required this.total,
    required this.estado,
  });

  /// Crear desde JSON
  factory PedidoResumen.fromJson(Map<String, dynamic> json) {
    return PedidoResumen(
      codigoPedido: json['codigo_pedido'] ?? '',
      fecha: json['fecha'] ?? '',
      total: (json['total'] is int)
          ? (json['total'] as int).toDouble()
          : (json['total'] as double?) ?? 0.0,
      estado: json['estado'] ?? '',
    );
  }

  /// Formatear la fecha
  String get fechaFormateada {
    try {
      final dateTime = DateTime.parse(fecha);
      return '${dateTime.day}/${dateTime.month}/${dateTime.year} ${dateTime.hour}:${dateTime.minute.toString().padLeft(2, '0')}';
    } catch (e) {
      return fecha;
    }
  }
}
