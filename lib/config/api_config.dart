/// Configuración global de la API
class ApiConfig {
  // URL base del backend
  //static const String baseUrl = 'http://10.0.2.2:8000';
  static const String baseUrl='http://192.168.0.6:8000';
  // Endpoints
  static const String conductoresEndpoint = '/conductores/';
  
  // Timeout para las peticiones (en segundos)
  static const int connectionTimeout = 30;
  
  // Headers por defecto
  static Map<String, String> get defaultHeaders => {
    'accept': 'application/json',
    'Content-Type': 'application/json',
  };
}
