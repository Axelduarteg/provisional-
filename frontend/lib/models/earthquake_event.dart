import 'package:latlong2/latlong.dart';

// Input  : propiedades del evento sísmico
// Output : EarthquakeEvent - Modelo de datos que representa un terremoto y su ubicación
// Almacena los metadatos principales, las coordenadas centrales y la ruta de su carpeta en disco
class EarthquakeEvent {
  final String country;
  final String folderName;
  final String folderPath;
  final String eventName;
  final double magnitude;
  final String date;
  final LatLng coordinates;
  final Map<String, String> rawInfo;

  EarthquakeEvent({
    required this.country,
    required this.folderName,
    required this.folderPath,
    required this.eventName,
    required this.magnitude,
    required this.date,
    required this.coordinates,
    required this.rawInfo,
  });
}