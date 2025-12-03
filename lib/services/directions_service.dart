import 'dart:convert';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:http/http.dart' as http;

/// Servicio para obtener rutas usando Google Directions API
class DirectionsService {
  // Tu API Key de Google Maps
  static const String _apiKey = 'AIzaSyBFluRgKllclTkpp1Ri6DdEw03XgjgDFJ0';
  
  /// Obtiene la ruta entre dos puntos
  /// Retorna una lista de puntos para dibujar la polyline y la info de la ruta
  static Future<DirectionsResult?> getDirections({
    required LatLng origin,
    required LatLng destination,
  }) async {
    final url = Uri.parse(
      'https://maps.googleapis.com/maps/api/directions/json?'
      'origin=${origin.latitude},${origin.longitude}'
      '&destination=${destination.latitude},${destination.longitude}'
      '&mode=driving'
      '&language=es'
      '&key=$_apiKey'
    );
    
    try {
      final response = await http.get(url);
      
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        
        if (data['status'] == 'OK' && data['routes'].isNotEmpty) {
          final route = data['routes'][0];
          final leg = route['legs'][0];
          
          // Decodificar la polyline
          final polylinePoints = _decodePolyline(
            route['overview_polyline']['points'],
          );
          
          return DirectionsResult(
            polylinePoints: polylinePoints,
            distance: leg['distance']['text'],
            duration: leg['duration']['text'],
            distanceValue: leg['distance']['value'],
            durationValue: leg['duration']['value'],
            startAddress: leg['start_address'],
            endAddress: leg['end_address'],
            steps: _parseSteps(leg['steps']),
          );
        }
      }
      
      return null;
    } catch (e) {
      print('Error obteniendo direcciones: $e');
      return null;
    }
  }
  
  /// Decodifica una polyline codificada de Google
  static List<LatLng> _decodePolyline(String encoded) {
    List<LatLng> points = [];
    int index = 0;
    int lat = 0;
    int lng = 0;
    
    while (index < encoded.length) {
      int shift = 0;
      int result = 0;
      int byte;
      
      do {
        byte = encoded.codeUnitAt(index++) - 63;
        result |= (byte & 0x1f) << shift;
        shift += 5;
      } while (byte >= 0x20);
      
      int dlat = (result & 1) != 0 ? ~(result >> 1) : (result >> 1);
      lat += dlat;
      
      shift = 0;
      result = 0;
      
      do {
        byte = encoded.codeUnitAt(index++) - 63;
        result |= (byte & 0x1f) << shift;
        shift += 5;
      } while (byte >= 0x20);
      
      int dlng = (result & 1) != 0 ? ~(result >> 1) : (result >> 1);
      lng += dlng;
      
      points.add(LatLng(lat / 1e5, lng / 1e5));
    }
    
    return points;
  }
  
  /// Parsea los pasos de la ruta
  static List<RouteStep> _parseSteps(List<dynamic> stepsData) {
    return stepsData.map((step) {
      return RouteStep(
        instruction: _removeHtmlTags(step['html_instructions'] ?? ''),
        distance: step['distance']['text'],
        duration: step['duration']['text'],
        maneuver: step['maneuver'] ?? '',
        startLocation: LatLng(
          step['start_location']['lat'],
          step['start_location']['lng'],
        ),
        endLocation: LatLng(
          step['end_location']['lat'],
          step['end_location']['lng'],
        ),
      );
    }).toList();
  }
  
  /// Elimina tags HTML de las instrucciones
  static String _removeHtmlTags(String htmlString) {
    final RegExp exp = RegExp(r'<[^>]*>', multiLine: true, caseSensitive: true);
    return htmlString.replaceAll(exp, '');
  }
}

/// Resultado de las direcciones
class DirectionsResult {
  final List<LatLng> polylinePoints;
  final String distance;
  final String duration;
  final int distanceValue; // en metros
  final int durationValue; // en segundos
  final String startAddress;
  final String endAddress;
  final List<RouteStep> steps;
  
  DirectionsResult({
    required this.polylinePoints,
    required this.distance,
    required this.duration,
    required this.distanceValue,
    required this.durationValue,
    required this.startAddress,
    required this.endAddress,
    required this.steps,
  });
}

/// Un paso de la ruta
class RouteStep {
  final String instruction;
  final String distance;
  final String duration;
  final String maneuver;
  final LatLng startLocation;
  final LatLng endLocation;
  
  RouteStep({
    required this.instruction,
    required this.distance,
    required this.duration,
    required this.maneuver,
    required this.startLocation,
    required this.endLocation,
  });
  
  /// Obtiene el ícono según la maniobra
  String get maneuverIcon {
    switch (maneuver) {
      case 'turn-left':
        return '↰';
      case 'turn-right':
        return '↱';
      case 'turn-slight-left':
        return '↖';
      case 'turn-slight-right':
        return '↗';
      case 'turn-sharp-left':
        return '⮢';
      case 'turn-sharp-right':
        return '⮣';
      case 'uturn-left':
      case 'uturn-right':
        return '↩';
      case 'straight':
        return '↑';
      case 'roundabout-left':
      case 'roundabout-right':
        return '⟳';
      case 'merge':
        return '⤨';
      case 'fork-left':
        return '⤙';
      case 'fork-right':
        return '⤚';
      case 'ramp-left':
        return '⤹';
      case 'ramp-right':
        return '⤸';
      default:
        return '•';
    }
  }
}
