import 'dart:async';
import 'package:geolocator/geolocator.dart';
import 'package:permission_handler/permission_handler.dart';

/// Resultado de la solicitud de permisos
enum PermissionResult {
  granted,
  serviceDisabled,
  denied,
  deniedForever,
}

/// Servicio para manejar la ubicación GPS
class LocationService {
  static final LocationService _instance = LocationService._internal();
  factory LocationService() => _instance;
  LocationService._internal();

  Timer? _locationTimer;
  bool _isTracking = false;
  Function(double lat, double lng)? _onLocationUpdate;
  Function(String error)? _onError;

  /// Verificar si el tracking está activo
  bool get isTracking => _isTracking;

  /// Solicitar permisos de ubicación con resultado detallado
  Future<PermissionResult> requestPermissionsWithResult() async {
    // Verificar si el servicio de ubicación está habilitado
    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      return PermissionResult.serviceDisabled;
    }

    // Verificar el estado del permiso
    LocationPermission permission = await Geolocator.checkPermission();
    
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        return PermissionResult.denied;
      }
    }

    if (permission == LocationPermission.deniedForever) {
      return PermissionResult.deniedForever;
    }

    return PermissionResult.granted;
  }

  /// Solicitar permisos de ubicación (retorna bool para compatibilidad)
  Future<bool> requestPermissions() async {
    final result = await requestPermissionsWithResult();
    return result == PermissionResult.granted;
  }

  /// Obtener la ubicación actual
  Future<Position?> getCurrentLocation() async {
    try {
      final hasPermission = await requestPermissions();
      if (!hasPermission) {
        return null;
      }

      return await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          distanceFilter: 10, // metros
        ),
      );
    } catch (e) {
      _onError?.call('Error al obtener ubicación: $e');
      return null;
    }
  }

  /// Iniciar el tracking de ubicación cada N segundos
  Future<PermissionResult> startTracking({
    required Function(double lat, double lng) onLocationUpdate,
    Function(String error)? onError,
    int intervalSeconds = 5,
  }) async {
    // Primero verificar permisos
    final permissionResult = await requestPermissionsWithResult();
    if (permissionResult != PermissionResult.granted) {
      return permissionResult;
    }

    if (_isTracking) {
      stopTracking();
    }

    _onLocationUpdate = onLocationUpdate;
    _onError = onError;
    _isTracking = true;

    // Obtener ubicación inmediatamente
    _updateLocation();

    // Configurar el timer para actualizar cada N segundos
    _locationTimer = Timer.periodic(
      Duration(seconds: intervalSeconds),
      (_) => _updateLocation(),
    );

    return PermissionResult.granted;
  }

  /// Actualizar la ubicación
  Future<void> _updateLocation() async {
    try {
      // No volver a pedir permisos aquí, ya los tenemos
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          distanceFilter: 10,
        ),
      );
      _onLocationUpdate?.call(position.latitude, position.longitude);
    } catch (e) {
      _onError?.call('Error actualizando ubicación: $e');
    }
  }

  /// Detener el tracking
  void stopTracking() {
    _locationTimer?.cancel();
    _locationTimer = null;
    _isTracking = false;
    _onLocationUpdate = null;
    _onError = null;
  }

  /// Verificar el estado de los permisos
  Future<PermissionStatus> checkPermissionStatus() async {
    return await Permission.location.status;
  }

  /// Abrir la configuración de ubicación del dispositivo
  Future<void> openLocationSettings() async {
    await Geolocator.openLocationSettings();
  }

  /// Abrir la configuración de la app
  Future<void> openAppSettingsPage() async {
    await openAppSettings();
  }
}
