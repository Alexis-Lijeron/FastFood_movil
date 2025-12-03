/// Modelo de Detalle del Pedido
class DetallePedido {
  final PedidoInfo pedido;
  final ClienteInfo cliente;
  final UbicacionInfo ubicacionOrigen;
  final UbicacionInfo ubicacionDestino;
  final List<ItemPedido> items;
  final int totalItems;

  DetallePedido({
    required this.pedido,
    required this.cliente,
    required this.ubicacionOrigen,
    required this.ubicacionDestino,
    required this.items,
    required this.totalItems,
  });

  factory DetallePedido.fromJson(Map<String, dynamic> json) {
    return DetallePedido(
      pedido: PedidoInfo.fromJson(json['pedido'] ?? {}),
      cliente: ClienteInfo.fromJson(json['cliente'] ?? {}),
      ubicacionOrigen: UbicacionInfo.fromJson(json['ubicacion_origen'] ?? {}),
      ubicacionDestino: UbicacionInfo.fromJson(json['ubicacion_destino'] ?? {}),
      items: (json['items'] as List<dynamic>?)
              ?.map((item) => ItemPedido.fromJson(item))
              .toList() ??
          [],
      totalItems: json['total_items'] ?? 0,
    );
  }
}

class PedidoInfo {
  final String codigoPedido;
  final String fecha;
  final String estado;
  final double total;
  final String? observaciones;

  PedidoInfo({
    required this.codigoPedido,
    required this.fecha,
    required this.estado,
    required this.total,
    this.observaciones,
  });

  factory PedidoInfo.fromJson(Map<String, dynamic> json) {
    return PedidoInfo(
      codigoPedido: json['codigo_pedido'] ?? '',
      fecha: json['fecha'] ?? '',
      estado: json['estado'] ?? '',
      total: (json['total'] is int)
          ? (json['total'] as int).toDouble()
          : (json['total'] as double?) ?? 0.0,
      observaciones: json['observaciones'],
    );
  }
}

class ClienteInfo {
  final String telefono;
  final String nombre;

  ClienteInfo({
    required this.telefono,
    required this.nombre,
  });

  factory ClienteInfo.fromJson(Map<String, dynamic> json) {
    return ClienteInfo(
      telefono: json['telefono'] ?? '',
      nombre: json['nombre'] ?? '',
    );
  }
}

class UbicacionInfo {
  final double latitud;
  final double longitud;
  final String descripcion;

  UbicacionInfo({
    required this.latitud,
    required this.longitud,
    required this.descripcion,
  });

  factory UbicacionInfo.fromJson(Map<String, dynamic> json) {
    return UbicacionInfo(
      latitud: (json['latitud'] is int)
          ? (json['latitud'] as int).toDouble()
          : (json['latitud'] as double?) ?? 0.0,
      longitud: (json['longitud'] is int)
          ? (json['longitud'] as int).toDouble()
          : (json['longitud'] as double?) ?? 0.0,
      descripcion: json['descripcion'] ?? '',
    );
  }
}

class ItemPedido {
  final String producto;
  final int cantidad;
  final double precioUnitario;
  final double subtotal;

  ItemPedido({
    required this.producto,
    required this.cantidad,
    required this.precioUnitario,
    required this.subtotal,
  });

  factory ItemPedido.fromJson(Map<String, dynamic> json) {
    return ItemPedido(
      producto: json['producto'] ?? '',
      cantidad: json['cantidad'] ?? 0,
      precioUnitario: (json['precio_unitario'] is int)
          ? (json['precio_unitario'] as int).toDouble()
          : (json['precio_unitario'] as double?) ?? 0.0,
      subtotal: (json['subtotal'] is int)
          ? (json['subtotal'] as int).toDouble()
          : (json['subtotal'] as double?) ?? 0.0,
    );
  }
}
