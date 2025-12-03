/// Modelo de Pedido
class Pedido {
  final String clienteTelefono;
  final String latitudDestino;
  final String longitudDestino;
  final String codigoPedido;
  final String fecha;
  String estado; // No final para poder actualizar el estado
  final String total;
  final String conductorCodigo;
  final String latitudOrigen;
  final String longitudOrigen;

  Pedido({
    required this.clienteTelefono,
    required this.latitudDestino,
    required this.longitudDestino,
    required this.codigoPedido,
    required this.fecha,
    required this.estado,
    required this.total,
    required this.conductorCodigo,
    required this.latitudOrigen,
    required this.longitudOrigen,
  });

  /// Crear un Pedido desde JSON
  factory Pedido.fromJson(Map<String, dynamic> json) {
    return Pedido(
      clienteTelefono: json['cliente_telefono'] ?? '',
      latitudDestino: json['latitud_destino'] ?? '0',
      longitudDestino: json['longitud_destino'] ?? '0',
      codigoPedido: json['codigo_pedido'] ?? '',
      fecha: json['fecha'] ?? '',
      estado: json['estado'] ?? '',
      total: json['total']?.toString() ?? '0',
      conductorCodigo: json['conductor_codigo'] ?? '',
      latitudOrigen: json['latitud_origen'] ?? '0',
      longitudOrigen: json['longitud_origen'] ?? '0',
    );
  }

  /// Convertir a JSON
  Map<String, dynamic> toJson() {
    return {
      'cliente_telefono': clienteTelefono,
      'latitud_destino': latitudDestino,
      'longitud_destino': longitudDestino,
      'codigo_pedido': codigoPedido,
      'fecha': fecha,
      'estado': estado,
      'total': total,
      'conductor_codigo': conductorCodigo,
      'latitud_origen': latitudOrigen,
      'longitud_origen': longitudOrigen,
    };
  }

  /// Obtener el color según el estado
  String get estadoColor {
    switch (estado.toUpperCase()) {
      case 'ASIGNADO':
        return 'blue';
      case 'EN_CAMINO':
        return 'orange';
      case 'ENTREGADO':
        return 'green';
      case 'CANCELADO':
        return 'red';
      default:
        return 'grey';
    }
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

  @override
  String toString() {
    return 'Pedido(codigo: $codigoPedido, estado: $estado, total: $total)';
  }
}
