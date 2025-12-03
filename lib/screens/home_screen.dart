import 'package:flutter/material.dart';
import '../global/user_session.dart';
import '../models/pedido.dart';
import '../models/historial_pedidos.dart';
import '../services/pedido_service.dart';
import '../services/location_service.dart';
import '../services/conductor_service.dart';
import 'user_selection_screen.dart';
import 'mapa_ruta_screen.dart';
import 'detalle_pedido_screen.dart';

/// Pantalla principal después de seleccionar un conductor
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  List<Pedido> _pedidosActivos = [];
  HistorialPedidos? _historial;
  bool _isLoadingPedidos = true;
  bool _isLoadingHistorial = true;
  String? _errorPedidos;
  String? _errorHistorial;
  
  // Variables para el tracking de ubicación
  final LocationService _locationService = LocationService();
  bool _isTrackingLocation = false;
  String _lastLocationUpdate = '';
  double? _currentLat;
  double? _currentLng;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _cargarDatos();
    _iniciarTrackingUbicacion();
  }

  @override
  void dispose() {
    _tabController.dispose();
    _locationService.stopTracking();
    super.dispose();
  }

  /// Iniciar el tracking de ubicación
  Future<void> _iniciarTrackingUbicacion() async {
    final result = await _locationService.startTracking(
      intervalSeconds: 5,
      onLocationUpdate: (lat, lng) async {
        if (mounted) {
          setState(() {
            _currentLat = lat;
            _currentLng = lng;
            _isTrackingLocation = true;
          });
        }

        // Enviar ubicación al backend
        try {
          final codigoConductor = UserSession().codigoConductor;
          final response = await ConductorService.actualizarUbicacion(
            codigoConductor: codigoConductor,
            latitud: lat,
            longitud: lng,
          );
          
          if (mounted) {
            setState(() {
              _lastLocationUpdate = _formatearHora(response.ultimaActualizacion);
            });
          }
        } catch (e) {
          debugPrint('Error actualizando ubicación: $e');
        }
      },
      onError: (error) {
        debugPrint('Error de ubicación: $error');
        if (mounted) {
          setState(() {
            _isTrackingLocation = false;
          });
        }
      },
    );

    // Manejar resultado según el tipo de error
    if (mounted && result != PermissionResult.granted) {
      _mostrarDialogoPermisos(result);
    }
  }

  String _formatearHora(String fecha) {
    try {
      final dateTime = DateTime.parse(fecha);
      return '${dateTime.hour}:${dateTime.minute.toString().padLeft(2, '0')}:${dateTime.second.toString().padLeft(2, '0')}';
    } catch (e) {
      return fecha;
    }
  }

  void _mostrarDialogoPermisos(PermissionResult result) {
    String titulo;
    String mensaje;
    String botonAccion;
    VoidCallback accion;

    switch (result) {
      case PermissionResult.serviceDisabled:
        titulo = 'GPS Desactivado';
        mensaje = 'El servicio de ubicación está desactivado en tu dispositivo.\n\n'
            'Por favor, activa el GPS para continuar.';
        botonAccion = 'Abrir Configuración';
        accion = () async {
          Navigator.pop(context);
          await _locationService.openLocationSettings();
        };
        break;
      case PermissionResult.denied:
        titulo = 'Permiso Denegado';
        mensaje = 'Necesitamos acceso a tu ubicación para enviar tu posición en tiempo real.\n\n'
            '¿Deseas intentar nuevamente?';
        botonAccion = 'Permitir';
        accion = () {
          Navigator.pop(context);
          _iniciarTrackingUbicacion();
        };
        break;
      case PermissionResult.deniedForever:
        titulo = 'Permiso Bloqueado';
        mensaje = 'El permiso de ubicación está bloqueado permanentemente.\n\n'
            'Debes habilitarlo manualmente desde la configuración de la aplicación.';
        botonAccion = 'Abrir Configuración';
        accion = () async {
          Navigator.pop(context);
          await _locationService.openAppSettingsPage();
        };
        break;
      default:
        return;
    }

    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (context) => AlertDialog(
        title: Row(
          children: [
            Icon(
              result == PermissionResult.serviceDisabled 
                  ? Icons.gps_off 
                  : Icons.location_off,
              color: Colors.orange,
            ),
            const SizedBox(width: 8),
            Expanded(child: Text(titulo)),
          ],
        ),
        content: Text(mensaje),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            onPressed: accion,
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.deepOrange,
              foregroundColor: Colors.white,
            ),
            child: Text(botonAccion),
          ),
        ],
      ),
    );
  }

  Future<void> _cargarDatos() async {
    await Future.wait([
      _cargarPedidos(),
      _cargarHistorial(),
    ]);
  }

  Future<void> _cargarPedidos() async {
    setState(() {
      _isLoadingPedidos = true;
      _errorPedidos = null;
    });

    try {
      final codigoConductor = UserSession().codigoConductor;
      final pedidos = await PedidoService.getPedidosConductor(codigoConductor);
      setState(() {
        _pedidosActivos = pedidos;
        _isLoadingPedidos = false;
      });
    } catch (e) {
      setState(() {
        _errorPedidos = e.toString();
        _isLoadingPedidos = false;
      });
    }
  }

  Future<void> _cargarHistorial() async {
    setState(() {
      _isLoadingHistorial = true;
      _errorHistorial = null;
    });

    try {
      final codigoConductor = UserSession().codigoConductor;
      final historial = await PedidoService.getHistorialConductor(codigoConductor);
      setState(() {
        _historial = historial;
        _isLoadingHistorial = false;
      });
    } catch (e) {
      setState(() {
        _errorHistorial = e.toString();
        _isLoadingHistorial = false;
      });
    }
  }

  void _cerrarSesion(BuildContext context) {
    UserSession().logout();
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (context) => const UserSelectionScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final session = UserSession();
    final conductor = session.conductorActual;

    return Scaffold(
      appBar: AppBar(
        title: const Text('FastFood Delivery'),
        backgroundColor: Colors.deepOrange,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _cargarDatos,
            tooltip: 'Actualizar',
          ),
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: () => _cerrarSesion(context),
            tooltip: 'Cerrar sesión',
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: Colors.white,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white70,
          tabs: [
            Tab(
              icon: const Icon(Icons.person),
              text: 'Perfil',
            ),
            Tab(
              icon: Badge(
                label: Text('${_pedidosActivos.length}'),
                isLabelVisible: _pedidosActivos.isNotEmpty,
                child: const Icon(Icons.delivery_dining),
              ),
              text: 'Pedidos',
            ),
            Tab(
              icon: const Icon(Icons.history),
              text: 'Historial',
            ),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildPerfilTab(session, conductor),
          _buildPedidosTab(),
          _buildHistorialTab(),
        ],
      ),
    );
  }

  Widget _buildPerfilTab(UserSession session, conductor) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Tarjeta de bienvenida
          Card(
            elevation: 4,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                gradient: LinearGradient(
                  colors: [
                    Colors.orange.shade400,
                    Colors.deepOrange.shade600,
                  ],
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 60,
                        height: 60,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(30),
                        ),
                        child: Center(
                          child: Text(
                            conductor?.vehiculoIcono ?? '🚗',
                            style: const TextStyle(fontSize: 28),
                          ),
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              '¡Hola!',
                              style: TextStyle(
                                fontSize: 14,
                                color: Colors.white70,
                              ),
                            ),
                            Text(
                              session.nombreConductor,
                              style: const TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),
          // Información del conductor
          const Text(
            'Tu información',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 12),
          _buildInfoCard(
            icon: Icons.badge,
            label: 'Código',
            value: session.codigoConductor,
          ),
          _buildInfoCard(
            icon: Icons.directions_car,
            label: 'Vehículo',
            value: session.vehiculoConductor,
          ),
          _buildInfoCard(
            icon: Icons.confirmation_number,
            label: 'Placa',
            value: session.placaConductor,
          ),
          _buildInfoCard(
            icon: Icons.category,
            label: 'Tipo',
            value: session.tipoVehiculoConductor,
          ),
          _buildInfoCard(
            icon: Icons.phone,
            label: 'Teléfono',
            value: session.telefonoConductor,
          ),
          const SizedBox(height: 24),
          // Estado
          Center(
            child: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 24,
                vertical: 12,
              ),
              decoration: BoxDecoration(
                color: conductor?.isDisponible == true
                    ? Colors.green.shade100
                    : Colors.red.shade100,
                borderRadius: BorderRadius.circular(24),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    conductor?.isDisponible == true
                        ? Icons.check_circle
                        : Icons.cancel,
                    color: conductor?.isDisponible == true
                        ? Colors.green
                        : Colors.red,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    conductor?.isDisponible == true
                        ? 'Disponible'
                        : 'No disponible',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: conductor?.isDisponible == true
                          ? Colors.green.shade700
                          : Colors.red.shade700,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),
          // Estado del GPS
          _buildGpsStatusCard(),
        ],
      ),
    );
  }

  Widget _buildGpsStatusCard() {
    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  _isTrackingLocation ? Icons.gps_fixed : Icons.gps_off,
                  color: _isTrackingLocation ? Colors.green : Colors.red,
                ),
                const SizedBox(width: 8),
                Text(
                  'GPS ${_isTrackingLocation ? 'Activo' : 'Inactivo'}',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: _isTrackingLocation ? Colors.green : Colors.red,
                  ),
                ),
                const Spacer(),
                if (!_isTrackingLocation)
                  TextButton.icon(
                    onPressed: _iniciarTrackingUbicacion,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Activar'),
                  ),
              ],
            ),
            if (_isTrackingLocation) ...[
              const Divider(),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Última actualización',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey,
                          ),
                        ),
                        Text(
                          _lastLocationUpdate.isNotEmpty 
                              ? _lastLocationUpdate 
                              : 'Actualizando...',
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.blue.shade50,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.timer,
                          size: 16,
                          color: Colors.blue.shade700,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          'Cada 5s',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.blue.shade700,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (_currentLat != null && _currentLng != null)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade100,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.location_on, color: Colors.deepOrange),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Lat: ${_currentLat!.toStringAsFixed(6)}\nLng: ${_currentLng!.toStringAsFixed(6)}',
                          style: const TextStyle(
                            fontSize: 12,
                            fontFamily: 'monospace',
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildPedidosTab() {
    if (_isLoadingPedidos) {
      return const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircularProgressIndicator(color: Colors.deepOrange),
            SizedBox(height: 16),
            Text('Cargando pedidos...'),
          ],
        ),
      );
    }

    if (_errorPedidos != null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.error_outline, size: 64, color: Colors.red),
            const SizedBox(height: 16),
            Text(_errorPedidos!, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: _cargarPedidos,
              icon: const Icon(Icons.refresh),
              label: const Text('Reintentar'),
            ),
          ],
        ),
      );
    }

    if (_pedidosActivos.isEmpty) {
      return const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.inbox, size: 64, color: Colors.grey),
            SizedBox(height: 16),
            Text(
              'No tienes pedidos activos',
              style: TextStyle(fontSize: 18, color: Colors.grey),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _cargarPedidos,
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: _pedidosActivos.length,
        itemBuilder: (context, index) {
          final pedido = _pedidosActivos[index];
          return _buildPedidoCard(pedido);
        },
      ),
    );
  }

  Widget _buildPedidoCard(Pedido pedido) {
    Color estadoColor;
    IconData estadoIcon;

    switch (pedido.estado.toUpperCase()) {
      case 'ASIGNADO':
        estadoColor = Colors.blue;
        estadoIcon = Icons.assignment;
        break;
      case 'ACEPTADO':
        estadoColor = Colors.teal;
        estadoIcon = Icons.thumb_up;
        break;
      case 'EN_RESTAURANTE':
        estadoColor = Colors.purple;
        estadoIcon = Icons.restaurant;
        break;
      case 'RECOGIO_PEDIDO':
        estadoColor = Colors.indigo;
        estadoIcon = Icons.takeout_dining;
        break;
      case 'EN_CAMINO':
        estadoColor = Colors.orange;
        estadoIcon = Icons.directions_bike;
        break;
      case 'ENTREGADO':
        estadoColor = Colors.green;
        estadoIcon = Icons.check_circle;
        break;
      case 'CANCELADO':
        estadoColor = Colors.red;
        estadoIcon = Icons.cancel;
        break;
      default:
        estadoColor = Colors.grey;
        estadoIcon = Icons.help;
    }

    final puedeAceptar = PedidoService.puedeAceptar(pedido.estado);
    final puedeRechazar = PedidoService.puedeRechazar(pedido.estado);
    final siguienteEstado = PedidoService.getSiguienteEstado(pedido.estado);

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  pedido.codigoPedido,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: estadoColor.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: estadoColor),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(estadoIcon, size: 16, color: estadoColor),
                      const SizedBox(width: 4),
                      Text(
                        pedido.estado,
                        style: TextStyle(
                          color: estadoColor,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const Divider(height: 24),
            _buildPedidoInfoRow(Icons.calendar_today, 'Fecha', pedido.fechaFormateada),
            _buildPedidoInfoRow(Icons.phone, 'Cliente', pedido.clienteTelefono),
            _buildPedidoInfoRow(Icons.attach_money, 'Total', 'Bs. ${pedido.total}'),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.green.shade50,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Column(
                      children: [
                        Icon(Icons.location_on, color: Colors.green.shade700),
                        const SizedBox(height: 4),
                        Text(
                          'Origen',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.green.shade700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Icon(Icons.arrow_forward, color: Colors.grey.shade400),
                ),
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.red.shade50,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Column(
                      children: [
                        Icon(Icons.flag, color: Colors.red.shade700),
                        const SizedBox(height: 4),
                        Text(
                          'Destino',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.red.shade700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            // Botones de acción rápida
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _verDetallePedido(pedido.codigoPedido),
                    icon: const Icon(Icons.receipt_long),
                    label: const Text('Ver detalle'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.blue,
                      side: const BorderSide(color: Colors.blue),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _verMapaPedido(pedido),
                    icon: const Icon(Icons.map),
                    label: const Text('Ver mapa'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.deepOrange,
                      side: const BorderSide(color: Colors.deepOrange),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                  ),
                ),
              ],
            ),
            // Botones de acción
            if (puedeAceptar || puedeRechazar || siguienteEstado != null) ...[
              const SizedBox(height: 12),
              const Divider(),
              const SizedBox(height: 8),
              _buildAccionesPedido(pedido, puedeAceptar, puedeRechazar, siguienteEstado),
            ],
          ],
        ),
      ),
    );
  }

  void _verMapaPedido(Pedido pedido) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => MapaRutaScreen(
          pedido: pedido,
          conductorLat: _currentLat,
          conductorLng: _currentLng,
        ),
      ),
    );
  }

  void _verDetallePedido(String codigoPedido) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => DetallePedidoScreen(
          codigoPedido: codigoPedido,
        ),
      ),
    );
  }

  Widget _buildAccionesPedido(
    Pedido pedido,
    bool puedeAceptar,
    bool puedeRechazar,
    EstadoPedido? siguienteEstado,
  ) {
    // Si el pedido está ASIGNADO, mostrar botones Aceptar/Rechazar
    if (puedeAceptar && puedeRechazar) {
      return Row(
        children: [
          Expanded(
            child: OutlinedButton.icon(
              onPressed: () => _rechazarPedido(pedido),
              icon: const Icon(Icons.close, color: Colors.red),
              label: const Text('Rechazar'),
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.red,
                side: const BorderSide(color: Colors.red),
                padding: const EdgeInsets.symmetric(vertical: 12),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: ElevatedButton.icon(
              onPressed: () => _aceptarPedido(pedido),
              icon: const Icon(Icons.check),
              label: const Text('Aceptar'),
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

    // Si hay un siguiente estado disponible
    if (siguienteEstado != null) {
      return SizedBox(
        width: double.infinity,
        child: ElevatedButton.icon(
          onPressed: () => _avanzarEstado(pedido, siguienteEstado),
          icon: Icon(_getIconoEstado(siguienteEstado)),
          label: Text(_getTextoBotonEstado(siguienteEstado)),
          style: ElevatedButton.styleFrom(
            backgroundColor: _getColorEstado(siguienteEstado),
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 14),
          ),
        ),
      );
    }

    return const SizedBox.shrink();
  }

  IconData _getIconoEstado(EstadoPedido estado) {
    switch (estado) {
      case EstadoPedido.EN_RESTAURANTE:
        return Icons.restaurant;
      case EstadoPedido.RECOGIO_PEDIDO:
        return Icons.takeout_dining;
      case EstadoPedido.EN_CAMINO:
        return Icons.directions_bike;
      case EstadoPedido.ENTREGADO:
        return Icons.check_circle;
      default:
        return Icons.arrow_forward;
    }
  }

  String _getTextoBotonEstado(EstadoPedido estado) {
    switch (estado) {
      case EstadoPedido.EN_RESTAURANTE:
        return 'Llegué al restaurante';
      case EstadoPedido.RECOGIO_PEDIDO:
        return 'Recogí el pedido';
      case EstadoPedido.EN_CAMINO:
        return 'En camino al cliente';
      case EstadoPedido.ENTREGADO:
        return 'Marcar como entregado';
      default:
        return 'Siguiente';
    }
  }

  Color _getColorEstado(EstadoPedido estado) {
    switch (estado) {
      case EstadoPedido.EN_RESTAURANTE:
        return Colors.purple;
      case EstadoPedido.RECOGIO_PEDIDO:
        return Colors.indigo;
      case EstadoPedido.EN_CAMINO:
        return Colors.orange;
      case EstadoPedido.ENTREGADO:
        return Colors.green;
      default:
        return Colors.deepOrange;
    }
  }

  Future<void> _aceptarPedido(Pedido pedido) async {
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Aceptar pedido'),
        content: Text('¿Deseas aceptar el pedido ${pedido.codigoPedido}?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.green,
              foregroundColor: Colors.white,
            ),
            child: const Text('Aceptar'),
          ),
        ],
      ),
    );

    if (confirmar != true) return;

    try {
      final codigoConductor = UserSession().codigoConductor;
      final response = await PedidoService.aceptarPedido(
        codigoConductor: codigoConductor,
        codigoPedido: pedido.codigoPedido,
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(response.mensaje),
            backgroundColor: Colors.green,
          ),
        );
        _cargarPedidos();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _rechazarPedido(Pedido pedido) async {
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Rechazar pedido'),
        content: Text(
          '¿Estás seguro de rechazar el pedido ${pedido.codigoPedido}?\n\n'
          'El pedido volverá a la cola de pedidos disponibles.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            child: const Text('Rechazar'),
          ),
        ],
      ),
    );

    if (confirmar != true) return;

    try {
      final codigoConductor = UserSession().codigoConductor;
      final response = await PedidoService.rechazarPedido(
        codigoConductor: codigoConductor,
        codigoPedido: pedido.codigoPedido,
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(response.mensaje),
            backgroundColor: Colors.orange,
          ),
        );
        _cargarPedidos();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _avanzarEstado(Pedido pedido, EstadoPedido nuevoEstado) async {
    final textoAccion = _getTextoBotonEstado(nuevoEstado);
    
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Actualizar estado'),
        content: Text('¿Confirmas: "$textoAccion"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: _getColorEstado(nuevoEstado),
              foregroundColor: Colors.white,
            ),
            child: const Text('Confirmar'),
          ),
        ],
      ),
    );

    if (confirmar != true) return;

    try {
      final codigoConductor = UserSession().codigoConductor;
      await PedidoService.actualizarEstadoPedido(
        codigoConductor: codigoConductor,
        codigoPedido: pedido.codigoPedido,
        nuevoEstado: nuevoEstado,
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Estado actualizado a ${nuevoEstado.name}'),
            backgroundColor: Colors.green,
          ),
        );
        _cargarPedidos();
        // Si el pedido fue entregado, actualizar el historial también
        if (nuevoEstado == EstadoPedido.ENTREGADO) {
          _cargarHistorial();
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Widget _buildPedidoInfoRow(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Icon(icon, size: 18, color: Colors.grey),
          const SizedBox(width: 8),
          Text(
            '$label: ',
            style: const TextStyle(color: Colors.grey),
          ),
          Text(
            value,
            style: const TextStyle(fontWeight: FontWeight.w500),
          ),
        ],
      ),
    );
  }

  Widget _buildHistorialTab() {
    if (_isLoadingHistorial) {
      return const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircularProgressIndicator(color: Colors.deepOrange),
            SizedBox(height: 16),
            Text('Cargando historial...'),
          ],
        ),
      );
    }

    if (_errorHistorial != null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.error_outline, size: 64, color: Colors.red),
            const SizedBox(height: 16),
            Text(_errorHistorial!, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: _cargarHistorial,
              icon: const Icon(Icons.refresh),
              label: const Text('Reintentar'),
            ),
          ],
        ),
      );
    }

    if (_historial == null || _historial!.pedidos.isEmpty) {
      return const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.history, size: 64, color: Colors.grey),
            SizedBox(height: 16),
            Text(
              'No hay historial de pedidos',
              style: TextStyle(fontSize: 18, color: Colors.grey),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _cargarHistorial,
      child: Column(
        children: [
          // Resumen
          Container(
            width: double.infinity,
            margin: const EdgeInsets.all(16),
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [Colors.deepOrange.shade400, Colors.deepOrange.shade700],
              ),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              children: [
                const Icon(Icons.analytics, size: 40, color: Colors.white),
                const SizedBox(height: 8),
                Text(
                  '${_historial!.totalPedidos}',
                  style: const TextStyle(
                    fontSize: 36,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                const Text(
                  'Pedidos totales',
                  style: TextStyle(
                    fontSize: 16,
                    color: Colors.white70,
                  ),
                ),
              ],
            ),
          ),
          // Lista de pedidos
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: _historial!.pedidos.length,
              itemBuilder: (context, index) {
                final pedido = _historial!.pedidos[index];
                return _buildHistorialItem(pedido);
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHistorialItem(PedidoResumen pedido) {
    Color estadoColor;
    switch (pedido.estado.toUpperCase()) {
      case 'ASIGNADO':
        estadoColor = Colors.blue;
        break;
      case 'EN_CAMINO':
        estadoColor = Colors.orange;
        break;
      case 'ENTREGADO':
        estadoColor = Colors.green;
        break;
      case 'CANCELADO':
        estadoColor = Colors.red;
        break;
      default:
        estadoColor = Colors.grey;
    }

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        onTap: () => _verDetallePedido(pedido.codigoPedido),
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              CircleAvatar(
                backgroundColor: estadoColor.withOpacity(0.1),
                child: Icon(Icons.receipt, color: estadoColor),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      pedido.codigoPedido,
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      pedido.fechaFormateada,
                      style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                    ),
                  ],
                ),
              ),
              Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    'Bs. ${pedido.total.toStringAsFixed(2)}',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: estadoColor.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      pedido.estado,
                      style: TextStyle(
                        fontSize: 12,
                        color: estadoColor,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 8),
              Icon(Icons.chevron_right, color: Colors.grey[400]),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildInfoCard({
    required IconData icon,
    required String label,
    required String value,
  }) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: Icon(icon, color: Colors.deepOrange),
        title: Text(
          label,
          style: const TextStyle(
            fontSize: 12,
            color: Colors.grey,
          ),
        ),
        subtitle: Text(
          value,
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w500,
            color: Colors.black87,
          ),
        ),
      ),
    );
  }
}
