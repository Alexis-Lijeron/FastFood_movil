import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/pedido.dart';
import '../services/location_service.dart';
import '../services/directions_service.dart';
import '../services/pedido_service.dart';
import '../global/user_session.dart';
import 'detalle_pedido_screen.dart';

/// Pantalla de mapa para mostrar la trazabilidad del pedido con Google Maps
class MapaRutaScreen extends StatefulWidget {
  final Pedido pedido;
  final double? conductorLat;
  final double? conductorLng;

  const MapaRutaScreen({
    super.key,
    required this.pedido,
    this.conductorLat,
    this.conductorLng,
  });

  @override
  State<MapaRutaScreen> createState() => _MapaRutaScreenState();
}

class _MapaRutaScreenState extends State<MapaRutaScreen> {
  final Completer<GoogleMapController> _controller = Completer();
  final LocationService _locationService = LocationService();
  
  late LatLng _origenRestaurante;
  late LatLng _destino;
  LatLng? _ubicacionConductor;
  
  Timer? _ubicacionTimer;
  bool _seguirConductor = true;
  bool _viajeIniciado = false;
  bool _cargandoRuta = true;
  
  Set<Marker> _markers = {};
  Set<Polyline> _polylines = {};
  
  // Información de las rutas
  DirectionsResult? _rutaAlRestaurante;
  DirectionsResult? _rutaAlCliente;
  DirectionsResult? _rutaActual;
  
  // Paso actual de navegación
  int _pasoActual = 0;

  @override
  void initState() {
    super.initState();
    
    // Coordenadas del restaurante (origen)
    _origenRestaurante = LatLng(
      double.tryParse(widget.pedido.latitudOrigen) ?? -17.7834,
      double.tryParse(widget.pedido.longitudOrigen) ?? -63.1821,
    );
    
    // Coordenadas del destino (cliente)
    _destino = LatLng(
      double.tryParse(widget.pedido.latitudDestino) ?? -17.8047,
      double.tryParse(widget.pedido.longitudDestino) ?? -63.0904,
    );
    
    // Ubicación inicial del conductor
    if (widget.conductorLat != null && widget.conductorLng != null) {
      _ubicacionConductor = LatLng(widget.conductorLat!, widget.conductorLng!);
    }
    
    _inicializarMapa();
  }

  @override
  void dispose() {
    _ubicacionTimer?.cancel();
    super.dispose();
  }

  Future<void> _inicializarMapa() async {
    // Obtener ubicación actual si no tenemos
    if (_ubicacionConductor == null) {
      final position = await _locationService.getCurrentLocation();
      if (position != null) {
        _ubicacionConductor = LatLng(position.latitude, position.longitude);
      }
    }
    
    // Obtener rutas
    await _obtenerRutas();
    
    _actualizarMarcadores();
    _actualizarPolylines();
    _iniciarActualizacionUbicacion();
    
    setState(() {
      _cargandoRuta = false;
    });
  }

  Future<void> _obtenerRutas() async {
    if (_ubicacionConductor == null) return;
    
    final estado = widget.pedido.estado.toUpperCase();
    
    // Si está en camino al restaurante o en el restaurante, solo calcular ruta al restaurante
    if (estado == 'ACEPTADO' || estado == 'EN_RESTAURANTE') {
      _rutaAlRestaurante = await DirectionsService.getDirections(
        origin: _ubicacionConductor!,
        destination: _origenRestaurante,
      );
      _rutaActual = _rutaAlRestaurante;
      _rutaAlCliente = null; // No calcular aún la ruta al cliente
    } 
    // Si ya recogió el pedido o está en camino, calcular ruta al cliente
    else if (estado == 'RECOGIO_PEDIDO' || estado == 'EN_CAMINO') {
      _rutaAlCliente = await DirectionsService.getDirections(
        origin: _ubicacionConductor!,
        destination: _destino,
      );
      _rutaActual = _rutaAlCliente;
      _rutaAlRestaurante = null; // Ya no mostrar la ruta al restaurante
    }
    
    // Determinar ruta actual según el estado
    _actualizarRutaActual();
  }

  void _actualizarRutaActual() {
    final estado = widget.pedido.estado.toUpperCase();
    if (estado == 'ACEPTADO' || estado == 'EN_RESTAURANTE') {
      _rutaActual = _rutaAlRestaurante;
    } else {
      _rutaActual = _rutaAlCliente;
    }
  }

  void _actualizarMarcadores() {
    _markers = {
      // Marcador del restaurante
      Marker(
        markerId: const MarkerId('restaurante'),
        position: _origenRestaurante,
        icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueGreen),
        infoWindow: const InfoWindow(
          title: 'Restaurante',
          snippet: 'Punto de recogida',
        ),
      ),
      
      // Marcador del destino
      Marker(
        markerId: const MarkerId('destino'),
        position: _destino,
        icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueRed),
        infoWindow: InfoWindow(
          title: 'Cliente',
          snippet: widget.pedido.clienteTelefono,
        ),
      ),
      
      // Marcador del conductor
      if (_ubicacionConductor != null)
        Marker(
          markerId: const MarkerId('conductor'),
          position: _ubicacionConductor!,
          icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueOrange),
          infoWindow: const InfoWindow(
            title: 'Tu ubicación',
            snippet: 'Conductor',
          ),
          anchor: const Offset(0.5, 0.5),
        ),
    };
  }

  void _actualizarPolylines() {
    _polylines = {};
    
    // Mostrar solo la ruta correspondiente al estado actual
    
    // Si está yendo al restaurante, mostrar solo ruta verde (Conductor → Restaurante)
    if (_rutaAlRestaurante != null) {
      _polylines.add(
        Polyline(
          polylineId: const PolylineId('ruta_conductor_restaurante'),
          points: _rutaAlRestaurante!.polylinePoints,
          color: Colors.green,
          width: 7,
        ),
      );
    }
    
    // Si ya recogió el pedido, mostrar solo ruta azul (Conductor → Cliente)
    if (_rutaAlCliente != null) {
      _polylines.add(
        Polyline(
          polylineId: const PolylineId('ruta_conductor_cliente'),
          points: _rutaAlCliente!.polylinePoints,
          color: Colors.blue,
          width: 7,
        ),
      );
    }
  }

  bool _esEnRutaAlRestaurante() {
    final estado = widget.pedido.estado.toUpperCase();
    return estado == 'ACEPTADO' || estado == 'EN_RESTAURANTE';
  }

  void _iniciarActualizacionUbicacion() {
    _ubicacionTimer = Timer.periodic(const Duration(seconds: 3), (_) async {
      final position = await _locationService.getCurrentLocation();
      if (position != null && mounted) {
        final nuevaUbicacion = LatLng(position.latitude, position.longitude);
        
        setState(() {
          _ubicacionConductor = nuevaUbicacion;
          _actualizarMarcadores();
          
          // Actualizar paso actual si el viaje está iniciado
          if (_viajeIniciado && _rutaActual != null) {
            _verificarProximoPaso();
          }
        });
        
        if (_seguirConductor && _viajeIniciado) {
          _moverCamaraAConductor();
        }
      }
    });
  }

  void _verificarProximoPaso() {
    if (_rutaActual == null || _ubicacionConductor == null) return;
    if (_pasoActual >= _rutaActual!.steps.length) return;
    
    final pasoActual = _rutaActual!.steps[_pasoActual];
    final distancia = _calcularDistancia(
      _ubicacionConductor!,
      pasoActual.endLocation,
    );
    
    // Si estamos a menos de 30 metros del final del paso, avanzar
    if (distancia < 30) {
      setState(() {
        _pasoActual++;
      });
    }
  }

  double _calcularDistancia(LatLng p1, LatLng p2) {
    const double earthRadius = 6371000; // metros
    final double dLat = _toRadians(p2.latitude - p1.latitude);
    final double dLng = _toRadians(p2.longitude - p1.longitude);
    
    final double a = 
      (dLat / 2).abs() * (dLat / 2).abs() +
      _toRadians(p1.latitude).abs() * _toRadians(p2.latitude).abs() *
      (dLng / 2).abs() * (dLng / 2).abs();
    
    final double c = 2 * (a.abs() < 1 ? a.abs() : 1);
    return earthRadius * c;
  }

  double _toRadians(double degrees) {
    return degrees * 3.14159265359 / 180;
  }

  Future<void> _moverCamaraAConductor() async {
    if (_ubicacionConductor == null || !mounted) return;
    final controller = await _controller.future;
    if (!mounted) return;
    controller.animateCamera(
      CameraUpdate.newCameraPosition(
        CameraPosition(
          target: _ubicacionConductor!,
          zoom: 17,
          tilt: _viajeIniciado ? 45 : 0,
        ),
      ),
    );
  }

  Future<void> _ajustarCamaraATodosLosPuntos() async {
    if (!mounted) return;
    final controller = await _controller.future;
    if (!mounted) return;
    
    final puntos = [_origenRestaurante, _destino];
    if (_ubicacionConductor != null) {
      puntos.add(_ubicacionConductor!);
    }
    
    double minLat = puntos.first.latitude;
    double maxLat = puntos.first.latitude;
    double minLng = puntos.first.longitude;
    double maxLng = puntos.first.longitude;
    
    for (final punto in puntos) {
      if (punto.latitude < minLat) minLat = punto.latitude;
      if (punto.latitude > maxLat) maxLat = punto.latitude;
      if (punto.longitude < minLng) minLng = punto.longitude;
      if (punto.longitude > maxLng) maxLng = punto.longitude;
    }
    
    final bounds = LatLngBounds(
      southwest: LatLng(minLat, minLng),
      northeast: LatLng(maxLat, maxLng),
    );
    
    controller.animateCamera(
      CameraUpdate.newLatLngBounds(bounds, 80),
    );
  }

  Future<void> _iniciarViaje() async {
    final estadoActual = widget.pedido.estado.toUpperCase();
    String? nuevoEstado;
    
    // Determinar el nuevo estado según el estado actual
    if (estadoActual == 'ACEPTADO') {
      // Iniciando viaje al restaurante
      nuevoEstado = null; // No cambia estado, solo navega
    } else if (estadoActual == 'RECOGIO_PEDIDO') {
      // Iniciando viaje al cliente
      nuevoEstado = 'EN_CAMINO';
    }
    
    // Cambiar estado si es necesario
    if (nuevoEstado != null) {
      await _cambiarEstadoPedido(nuevoEstado);
    }
    
    setState(() {
      _viajeIniciado = true;
      _pasoActual = 0;
      _seguirConductor = true;
    });
    _moverCamaraAConductor();
    
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          estadoActual == 'ACEPTADO' 
              ? '¡Viaje iniciado al restaurante!' 
              : '¡En camino al cliente!',
        ),
        backgroundColor: Colors.green,
      ),
    );
  }

  Future<void> _detenerViaje() async {
    final estadoActual = widget.pedido.estado.toUpperCase();
    
    // Si llegó al restaurante durante el viaje, cambiar estado
    if (estadoActual == 'ACEPTADO' && _viajeIniciado) {
      final confirmar = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('¿Llegaste al restaurante?'),
          content: const Text('¿Confirmas que ya llegaste al restaurante?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('No'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.of(context).pop(true),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.green,
                foregroundColor: Colors.white,
              ),
              child: const Text('Sí, llegué'),
            ),
          ],
        ),
      );
      
      if (confirmar == true) {
        await _cambiarEstadoPedido('EN_RESTAURANTE');
      }
    }
    
    setState(() {
      _viajeIniciado = false;
    });
    _ajustarCamaraATodosLosPuntos();
  }

  Future<void> _abrirNavegacionExterna() async {
    final destino = _esEnRutaAlRestaurante() ? _origenRestaurante : _destino;
    final url = Uri.parse(
      'https://www.google.com/maps/dir/?api=1'
      '&destination=${destino.latitude},${destino.longitude}'
      '&travelmode=driving'
    );
    
    if (await canLaunchUrl(url)) {
      await launchUrl(url, mode: LaunchMode.externalApplication);
    }
  }

  Future<void> _llamarCliente() async {
    final url = Uri.parse('tel:${widget.pedido.clienteTelefono}');
    if (await canLaunchUrl(url)) {
      await launchUrl(url);
    }
  }

  Color _getColorEstado(String estado) {
    switch (estado.toUpperCase()) {
      case 'ASIGNADO':
        return Colors.blue;
      case 'ACEPTADO':
        return Colors.teal;
      case 'EN_RESTAURANTE':
        return Colors.purple;
      case 'RECOGIO_PEDIDO':
        return Colors.indigo;
      case 'EN_CAMINO':
        return Colors.orange;
      case 'ENTREGADO':
        return Colors.green;
      default:
        return Colors.grey;
    }
  }

  IconData _getIconoManiobra(String maneuver) {
    switch (maneuver) {
      case 'turn-left':
        return Icons.turn_left;
      case 'turn-right':
        return Icons.turn_right;
      case 'turn-slight-left':
        return Icons.turn_slight_left;
      case 'turn-slight-right':
        return Icons.turn_slight_right;
      case 'turn-sharp-left':
        return Icons.turn_sharp_left;
      case 'turn-sharp-right':
        return Icons.turn_sharp_right;
      case 'uturn-left':
      case 'uturn-right':
        return Icons.u_turn_left;
      case 'straight':
        return Icons.straight;
      case 'roundabout-left':
      case 'roundabout-right':
        return Icons.roundabout_left;
      case 'merge':
        return Icons.merge;
      case 'fork-left':
        return Icons.fork_left;
      case 'fork-right':
        return Icons.fork_right;
      default:
        return Icons.arrow_upward;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Pedido ${widget.pedido.codigoPedido}'),
        backgroundColor: Colors.deepOrange,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.receipt_long),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => DetallePedidoScreen(
                    codigoPedido: widget.pedido.codigoPedido,
                  ),
                ),
              );
            },
            tooltip: 'Ver detalle del pedido',
          ),
          if (!_viajeIniciado)
            IconButton(
              icon: const Icon(Icons.center_focus_strong),
              onPressed: _ajustarCamaraATodosLosPuntos,
              tooltip: 'Ver todo',
            ),
          IconButton(
            icon: const Icon(Icons.open_in_new),
            onPressed: _abrirNavegacionExterna,
            tooltip: 'Abrir en Google Maps',
          ),
        ],
      ),
      body: _cargandoRuta
          ? const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  CircularProgressIndicator(color: Colors.deepOrange),
                  SizedBox(height: 16),
                  Text('Calculando ruta...'),
                ],
              ),
            )
          : Stack(
              children: [
                // Google Map
                GoogleMap(
                  initialCameraPosition: CameraPosition(
                    target: _ubicacionConductor ?? _origenRestaurante,
                    zoom: 14,
                  ),
                  onMapCreated: (GoogleMapController controller) {
                    if (!_controller.isCompleted) {
                      _controller.complete(controller);
                    }
                    Future.delayed(const Duration(milliseconds: 500), () {
                      if (mounted) {
                        _ajustarCamaraATodosLosPuntos();
                      }
                    });
                  },
                  markers: _markers,
                  polylines: _polylines,
                  myLocationEnabled: false,
                  myLocationButtonEnabled: false,
                  zoomControlsEnabled: false,
                  mapToolbarEnabled: false,
                  compassEnabled: true,
                  trafficEnabled: true,
                ),
                
                // Panel de navegación (cuando el viaje está iniciado)
                if (_viajeIniciado && _rutaActual != null)
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    child: _buildPanelNavegacion(),
                  ),
                
                // Panel de información inferior
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: _viajeIniciado 
                      ? _buildPanelViajeIniciado()
                      : _buildPanelInformacion(),
                ),
                
                // Botones flotantes
                if (!_viajeIniciado)
                  Positioned(
                    right: 16,
                    bottom: 240,
                    child: Column(
                      children: [
                        FloatingActionButton.small(
                          heroTag: 'centerBtn',
                          onPressed: _moverCamaraAConductor,
                          backgroundColor: Colors.white,
                          child: const Icon(Icons.my_location, color: Colors.deepOrange),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
    );
  }

  Widget _buildPanelNavegacion() {
    if (_rutaActual == null || _pasoActual >= _rutaActual!.steps.length) {
      return Container(
        padding: const EdgeInsets.all(16),
        margin: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.green,
          borderRadius: BorderRadius.circular(12),
        ),
        child: const Row(
          children: [
            Icon(Icons.check_circle, color: Colors.white, size: 40),
            SizedBox(width: 12),
            Expanded(
              child: Text(
                '¡Has llegado a tu destino!',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
      );
    }
    
    final paso = _rutaActual!.steps[_pasoActual];
    
    return Container(
      margin: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.deepOrange,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(50),
            blurRadius: 10,
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Instrucción principal
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.white.withAlpha(50),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    _getIconoManiobra(paso.maneuver),
                    color: Colors.white,
                    size: 36,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        paso.instruction,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${paso.distance} • ${paso.duration}',
                        style: TextStyle(
                          color: Colors.white.withAlpha(200),
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          // Barra de progreso
          Container(
            height: 4,
            decoration: BoxDecoration(
              color: Colors.white.withAlpha(50),
              borderRadius: const BorderRadius.vertical(bottom: Radius.circular(12)),
            ),
            child: FractionallySizedBox(
              alignment: Alignment.centerLeft,
              widthFactor: (_pasoActual + 1) / _rutaActual!.steps.length,
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPanelViajeIniciado() {
    final destino = _esEnRutaAlRestaurante() ? 'Restaurante' : 'Cliente';
    
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(25),
            blurRadius: 10,
            offset: const Offset(0, -5),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Info de tiempo y distancia
            if (_rutaActual != null)
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _buildInfoChip(Icons.timer, _rutaActual!.duration),
                  _buildInfoChip(Icons.straighten, _rutaActual!.distance),
                  _buildInfoChip(
                    _esEnRutaAlRestaurante() ? Icons.restaurant : Icons.flag,
                    destino,
                  ),
                ],
              ),
            const SizedBox(height: 16),
            // Botones de acción según estado
            _buildBotonesViajeIniciado(),
          ],
        ),
      ),
    );
  }

  Widget _buildBotonesViajeIniciado() {
    final estadoActual = widget.pedido.estado.toUpperCase();
    
    if (estadoActual == 'ACEPTADO') {
      // En viaje al restaurante - mostrar botón para confirmar llegada
      return Column(
        children: [
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: () => _cambiarEstadoPedido('EN_RESTAURANTE'),
              icon: const Icon(Icons.place, size: 24),
              label: const Text(
                'LLEGUÉ AL RESTAURANTE',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.purple,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 16),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _detenerViaje,
                  icon: const Icon(Icons.close, size: 18),
                  label: const Text('Detener'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.grey,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: _llamarCliente,
                  icon: const Icon(Icons.phone, size: 18),
                  label: const Text('Llamar'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.green,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                ),
              ),
            ],
          ),
        ],
      );
    } else if (estadoActual == 'EN_CAMINO') {
      // En viaje al cliente - mostrar botón para confirmar entrega
      return Column(
        children: [
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: () => _cambiarEstadoPedido('ENTREGADO'),
              icon: const Icon(Icons.check_circle, size: 24),
              label: const Text(
                'ENTREGUÉ EL PEDIDO',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.orange,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 16),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _detenerViaje,
                  icon: const Icon(Icons.close, size: 18),
                  label: const Text('Detener'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.grey,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: _llamarCliente,
                  icon: const Icon(Icons.phone, size: 18),
                  label: const Text('Llamar'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.green,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                ),
              ),
            ],
          ),
        ],
      );
    } else {
      // Estados EN_RESTAURANTE, RECOGIO_PEDIDO - solo botones de control
      return Row(
        children: [
          Expanded(
            child: ElevatedButton.icon(
              onPressed: _detenerViaje,
              icon: const Icon(Icons.close),
              label: const Text('Detener'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.grey,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 12),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: ElevatedButton.icon(
              onPressed: _llamarCliente,
              icon: const Icon(Icons.phone),
              label: const Text('Llamar'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.green,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 12),
              ),
            ),
          ),
        ],
      );
    }
  }

  Widget _buildInfoChip(IconData icon, String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.grey.shade100,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 18, color: Colors.deepOrange),
          const SizedBox(width: 6),
          Text(
            text,
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
        ],
      ),
    );
  }

  Widget _buildPanelInformacion() {
    final estado = widget.pedido.estado.toUpperCase();
    
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(25),
            blurRadius: 10,
            offset: const Offset(0, -5),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Estado y destino
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: _getColorEstado(widget.pedido.estado).withAlpha(25),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    widget.pedido.estado,
                    style: TextStyle(
                      color: _getColorEstado(widget.pedido.estado),
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                if (_rutaActual != null)
                  Text(
                    '${_rutaActual!.duration} • ${_rutaActual!.distance}',
                    style: TextStyle(
                      color: Colors.grey.shade600,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            
            // Info del pedido
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _buildInfoItem(
                  Icons.phone,
                  'Cliente',
                  widget.pedido.clienteTelefono,
                  onTap: _llamarCliente,
                ),
                _buildInfoItem(
                  Icons.attach_money,
                  'Total',
                  'Bs. ${widget.pedido.total}',
                ),
              ],
            ),
            const SizedBox(height: 16),
            
            // Botones según el estado del pedido
            _buildBotonesSegunEstado(estado),
          ],
        ),
      ),
    );
  }

  Widget _buildBotonesSegunEstado(String estado) {
    switch (estado) {
      case 'ACEPTADO':
        // Mostrar botón para viajar al restaurante
        return SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(
            onPressed: _iniciarViaje,
            icon: const Icon(Icons.navigation, size: 24),
            label: const Text(
              'VIAJAR AL RESTAURANTE',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.green,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 16),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
        );
        
      case 'EN_RESTAURANTE':
        // Mostrar botón para confirmar que recogió el pedido
        return SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(
            onPressed: () => _cambiarEstadoPedido('RECOGIO_PEDIDO'),
            icon: const Icon(Icons.shopping_bag, size: 24),
            label: const Text(
              'RECOGÍ EL PEDIDO',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.purple,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 16),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
        );
        
      case 'RECOGIO_PEDIDO':
        // Mostrar botón para viajar al cliente
        return SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(
            onPressed: _iniciarViaje,
            icon: const Icon(Icons.navigation, size: 24),
            label: const Text(
              'VIAJAR AL CLIENTE',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.blue,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 16),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
        );
        
      case 'EN_CAMINO':
        // Mostrar botón para confirmar entrega
        return SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(
            onPressed: () => _cambiarEstadoPedido('ENTREGADO'),
            icon: const Icon(Icons.check_circle, size: 24),
            label: const Text(
              'ENTREGUÉ EL PEDIDO',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.orange,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 16),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
        );
        
      case 'ENTREGADO':
        // Pedido completado
        return Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.green.withAlpha(25),
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.check_circle, color: Colors.green, size: 32),
              SizedBox(width: 12),
              Text(
                '¡Pedido Entregado!',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Colors.green,
                ),
              ),
            ],
          ),
        );
        
      default:
        return const SizedBox.shrink();
    }
  }

  Future<void> _cambiarEstadoPedido(String nuevoEstado) async {
    try {
      // Mostrar loading
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => const Center(
          child: CircularProgressIndicator(color: Colors.deepOrange),
        ),
      );
      
      final conductor = UserSession().conductorActual;
      if (conductor == null) {
        throw Exception('No hay conductor en sesión');
      }
      
      await PedidoService.actualizarEstadoPedido(
        codigoConductor: conductor.codigoConductor,
        codigoPedido: widget.pedido.codigoPedido,
        nuevoEstado: _stringToEstadoPedido(nuevoEstado),
      );
      
      // Cerrar loading
      if (mounted) Navigator.of(context).pop();
      
      // Actualizar el estado del pedido
      widget.pedido.estado = nuevoEstado;
      
      // Actualizar la ruta actual según el nuevo estado
      _actualizarRutaActual();
      
      // Si acabó de recoger el pedido, recalcular ruta desde ubicación actual al cliente
      if (nuevoEstado == 'RECOGIO_PEDIDO' && _ubicacionConductor != null) {
        setState(() {
          _cargandoRuta = true;
        });
        
        // Eliminar la ruta al restaurante
        _rutaAlRestaurante = null;
        
        // Calcular nueva ruta al cliente desde la ubicación actual
        _rutaAlCliente = await DirectionsService.getDirections(
          origin: _ubicacionConductor!,
          destination: _destino,
        );
        _rutaActual = _rutaAlCliente;
        
        setState(() {
          _cargandoRuta = false;
          _actualizarPolylines();
        });
      } else {
        setState(() {
          _actualizarPolylines();
        });
      }
      
      // Mostrar mensaje de éxito
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(_getMensajeEstado(nuevoEstado)),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      // Cerrar loading si está abierto
      if (mounted) Navigator.of(context).pop();
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  String _getMensajeEstado(String estado) {
    switch (estado) {
      case 'EN_RESTAURANTE':
        return '¡Llegaste al restaurante!';
      case 'RECOGIO_PEDIDO':
        return '¡Pedido recogido! Ahora ve al cliente';
      case 'EN_CAMINO':
        return '¡En camino al cliente!';
      case 'ENTREGADO':
        return '¡Pedido entregado exitosamente!';
      default:
        return 'Estado actualizado';
    }
  }

  EstadoPedido _stringToEstadoPedido(String estado) {
    switch (estado.toUpperCase()) {
      case 'SOLICITADO':
        return EstadoPedido.SOLICITADO;
      case 'ASIGNADO':
        return EstadoPedido.ASIGNADO;
      case 'ACEPTADO':
        return EstadoPedido.ACEPTADO;
      case 'EN_RESTAURANTE':
        return EstadoPedido.EN_RESTAURANTE;
      case 'RECOGIO_PEDIDO':
        return EstadoPedido.RECOGIO_PEDIDO;
      case 'EN_CAMINO':
        return EstadoPedido.EN_CAMINO;
      case 'ENTREGADO':
        return EstadoPedido.ENTREGADO;
      case 'CANCELADO':
        return EstadoPedido.CANCELADO;
      default:
        return EstadoPedido.ASIGNADO;
    }
  }

  Widget _buildInfoItem(IconData icon, String label, String value, {VoidCallback? onTap}) {
    return InkWell(
      onTap: onTap,
      child: Column(
        children: [
          Icon(icon, color: Colors.deepOrange),
          const SizedBox(height: 4),
          Text(
            label,
            style: const TextStyle(fontSize: 12, color: Colors.grey),
          ),
          Text(
            value,
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
        ],
      ),
    );
  }
}
