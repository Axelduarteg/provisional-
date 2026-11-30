import 'dart:io';
import 'package:csv/csv.dart';
import 'package:latlong2/latlong.dart';
import 'package:path/path.dart' as p;
import '../models/earthquake_event.dart';

// Input  : ninguno
// Output : EventService - Servicio encargado de leer y procesar los archivos CSV de eventos sísmicos
// Extrae metadatos generales, calcula el centroide geográfico y carga los puntos individuales de un evento
class EventService {
  // Input  : ninguno
  // Output : Future<List<EarthquakeEvent>> - Lista de eventos sísmicos válidos encontrados en disco
  // Recorre las carpetas de países y terremotos para construir los modelos con sus coordenadas promedio
  static Future<List<EarthquakeEvent>> loadEvents() async {
    final rootDir = '../';

    final eventsDir = Directory(p.join(rootDir, 'datos_extraidos'));
    if (!eventsDir.existsSync()) return [];

    final List<EarthquakeEvent> events = [];

    // Itera sobre: datos_extraidos / carpeta_pais / carpeta_terremoto
    for (final countryDir in eventsDir.listSync().whereType<Directory>()) {
      final countryName = p.basename(countryDir.path);

      for (final eqDir in countryDir.listSync().whereType<Directory>()) {
        final eqFolderName = p.basename(eqDir.path);
        final infoFile = File(p.join(eqDir.path, 'earthquake_information.csv'));
        
        if (!infoFile.existsSync()) continue;

        try {
          final infoString = await infoFile.readAsString();
          final csvData = const CsvToListConverter().convert(infoString);
          
          final Map<String, String> rawInfo = {};
          for (final row in csvData.skip(1)) {
            if (row.length >= 2) {
              rawInfo[row[0].toString().trim()] = row[1].toString().trim();
            }
          }

          final mag = double.tryParse(rawInfo['Mw'] ?? '') ?? 0.0;
          final dateStr = rawInfo['Local Date'] ?? 'Desconocida';
          
          // 1. Intenta obtener las coordenadas promedio desde el CSV consolidado
          LatLng? coords = await _getAverageCoords(eqDir.path);
          
          // 2. Usa el archivo de información como respaldo si falta el consolidado
          if (coords == null) {
            final lat = double.tryParse(rawInfo['Latitude (decimal degrees)'] ?? '');
            final lon = double.tryParse(rawInfo['Longitude (decimal degrees)'] ?? '');
            // Asegura que los valores sean números válidos y finitos
            if (lat != null && lon != null && lat.isFinite && lon.isFinite) {
              coords = LatLng(lat, lon);
            }
          }

          if (coords != null) {
            events.add(EarthquakeEvent(
              country: countryName,
              folderName: eqFolderName,
              folderPath: eqDir.path,
              eventName: rawInfo['Event Name'] ?? eqFolderName,
              magnitude: mag,
              date: dateStr,
              coordinates: coords,
              rawInfo: rawInfo,
            ));
          }
        } catch (e) {
          print('Error al procesar el evento $eqFolderName: $e');
        }
      }
    }

    return events;
  }

  // Input  : eqPath (String) - Ruta de la carpeta del terremoto seleccionado
  // Output : Future<List<LatLng>> - Lista de todas las coordenadas individuales del archivo CSV
  // Extrae las últimas dos columnas (latitud y longitud) de cada fila del archivo impacto_consolidado
  static Future<List<LatLng>> getEventImpactPoints(String eqPath) async {
    final dir = Directory(eqPath);
    if (!dir.existsSync()) return [];

    final files = dir
        .listSync()
        .whereType<File>()
        .where((f) => p.basename(f.path).startsWith('impacto_consolidado'));
    if (files.isEmpty) return [];

    final List<LatLng> points = [];

    try {
      final csvString = await files.first.readAsString();
      final csvData = const CsvToListConverter().convert(csvString);
      if (csvData.isEmpty) return [];

      // Omite la cabecera (índice 0) y toma siempre las últimas dos columnas de cada fila
      for (int i = 1; i < csvData.length; i++) {
        final row = csvData[i];
        if (row.length < 2) continue;

        final lat = double.tryParse(row[row.length - 2].toString().trim());
        final lon = double.tryParse(row[row.length - 1].toString().trim());

        // Validación estricta: ignora NaN, Infinity y coordenadas fuera de rango
        if (lat != null && lon != null && lat.isFinite && lon.isFinite) {
          if (lat >= -90 && lat <= 90 && lon >= -180 && lon <= 180) {
            points.add(LatLng(lat, lon));
          }
        }
      }
    } catch (e) {
      print('Error al leer las coordenadas individuales del CSV: $e');
    }

    return points;
  }

  // Input  : eqPath (String) - Ruta de la carpeta del terremoto
  // Output : Future<LatLng?> - Coordenada promedio (centroide) o null si no hay puntos
  // Suma y promedia todas las latitudes y longitudes válidas obtenidas del archivo consolidado
  static Future<LatLng?> _getAverageCoords(String eqPath) async {
    final points = await getEventImpactPoints(eqPath);
    if (points.isEmpty) return null;

    double latSum = 0;
    double lonSum = 0;

    for (final pt in points) {
      latSum += pt.latitude;
      lonSum += pt.longitude;
    }

    return LatLng(latSum / points.length, lonSum / points.length);
  }
}