import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '../models/earthquake_event.dart';
import '../services/event_service.dart';

// Input  : events (List<EarthquakeEvent>), selectedEvent (EarthquakeEvent?), mapController (MapController), showAllPins (bool), onPinTapped (Function)
// Output : Widget - Pantalla de mapa interactivo con polígono ajustado de impacto, puntos individuales y marcadores
// Calcula la envolvente convexa de las coordenadas afectadas en el CSV para delimitar con precisión el área de daño
class MapScreen extends StatefulWidget {
  final List<EarthquakeEvent> events;
  final EarthquakeEvent? selectedEvent;
  final MapController mapController;
  final bool showAllPins;
  final Function(EarthquakeEvent) onPinTapped;

  const MapScreen({
    super.key,
    required this.events,
    required this.selectedEvent,
    required this.mapController,
    required this.showAllPins,
    required this.onPinTapped,
  });

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  List<LatLng> _selectedImpactPoints = [];
  List<LatLng> _impactPolygonVertices = [];

  // Input  : ninguno
  // Output : void
  // Inicializa el estado, encuadra los marcadores y carga los datos de impacto si hay un evento seleccionado
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _fitMapToMarkers());
    if (widget.selectedEvent != null) {
      _loadSelectedImpactData(widget.selectedEvent!);
    }
  }

  // Input  : oldWidget (MapScreen)
  // Output : void
  // Detecta cambios en la lista de eventos o en el terremoto seleccionado para recalcular su polígono de impacto
  @override
  void didUpdateWidget(covariant MapScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.events.isEmpty && widget.events.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _fitMapToMarkers());
    }

    if (oldWidget.selectedEvent?.folderName != widget.selectedEvent?.folderName) {
      if (widget.selectedEvent != null) {
        _loadSelectedImpactData(widget.selectedEvent!);
      } else {
        setState(() {
          _selectedImpactPoints = [];
          _impactPolygonVertices = [];
        });
      }
    }
  }

  // Input  : event (EarthquakeEvent)
  // Output : Future<void>
  // Lee todas las coordenadas del CSV del terremoto activo y construye los vértices del polígono envolvente
  Future<void> _loadSelectedImpactData(EarthquakeEvent event) async {
    final points = await EventService.getEventImpactPoints(event.folderPath);
    if (!mounted || widget.selectedEvent?.folderName != event.folderName) return;

    final polygon = _computeConvexHull(points);

    setState(() {
      _selectedImpactPoints = points;
      _impactPolygonVertices = polygon;
    });
  }

  // Input  : points (List<LatLng>) - Coordenadas individuales afectadas
  // Output : List<LatLng> - Lista ordenada de vértices que forman el polígono convexo cerrado
  // Aplica el algoritmo Monotone Chain O(n log n) para envolver exactamente los puntos extremos del terremoto
  List<LatLng> _computeConvexHull(List<LatLng> points) {
    if (points.isEmpty) return [];

    // Elimina coordenadas duplicadas para evitar vértices redundantes
    final Map<String, LatLng> uniqueMap = {};
    for (final pt in points) {
      final key = '${pt.latitude.toStringAsFixed(6)},${pt.longitude.toStringAsFixed(6)}';
      uniqueMap[key] = pt;
    }
    final unique = uniqueMap.values.toList();

    // Si solo existe 1 punto único, genera un pequeño octágono de respaldo (~1.2 km)
    if (unique.length == 1) {
      return _createBufferedPointPolygon(unique.first, 0.011);
    }

    // Ordena los puntos por longitud (X) y luego por latitud (Y)
    unique.sort((a, b) {
      final cmpLon = a.longitude.compareTo(b.longitude);
      return cmpLon != 0 ? cmpLon : a.latitude.compareTo(b.latitude);
    });

    // Producto vectorial 2D para determinar el giro entre tres coordenadas
    double cross(LatLng o, LatLng a, LatLng b) {
      return (a.longitude - o.longitude) * (b.latitude - o.latitude) -
          (a.latitude - o.latitude) * (b.longitude - o.longitude);
    }

    // Construye la mitad inferior de la envolvente
    final List<LatLng> lower = [];
    for (final p in unique) {
      while (lower.length >= 2 && cross(lower[lower.length - 2], lower.last, p) <= 0) {
        lower.removeLast();
      }
      lower.add(p);
    }

    // Construye la mitad superior de la envolvente
    final List<LatLng> upper = [];
    for (int i = unique.length - 1; i >= 0; i--) {
      final p = unique[i];
      while (upper.length >= 2 && cross(upper[upper.length - 2], upper.last, p) <= 0) {
        upper.removeLast();
      }
      upper.add(p);
    }

    // Elimina el último vértice de cada mitad porque se repite en el inicio de la otra
    lower.removeLast();
    upper.removeLast();
    final hull = [...lower, ...upper];

    // Si todos los puntos son colineales (menos de 3 vértices), genera un rectángulo estrecho alrededor del segmento
    if (hull.length < 3) {
      return _createBufferedSegmentPolygon(unique.first, unique.last, 0.008);
    }

    return hull;
  }

  // Input  : center (LatLng), radiusDeg (double)
  // Output : List<LatLng> - Vértices de un octágono alrededor de un punto único
  // Genera un área poligonal visible cuando el CSV contiene una sola coordenada
  List<LatLng> _createBufferedPointPolygon(LatLng center, double radiusDeg) {
    const int sides = 8;
    return List.generate(sides, (i) {
      final angle = (2 * math.pi * i) / sides;
      return LatLng(
        center.latitude + radiusDeg * math.sin(angle),
        center.longitude + radiusDeg * math.cos(angle),
      );
    });
  }

  // Input  : a (LatLng), b (LatLng), halfWidthDeg (double)
  // Output : List<LatLng> - Vértices de un rectángulo envolvente alrededor de dos puntos colineales
  // Evita polígonos degenerados cuando los registros están alineados en una sola recta
  List<LatLng> _createBufferedSegmentPolygon(LatLng a, LatLng b, double halfWidthDeg) {
    final dx = b.longitude - a.longitude;
    final dy = b.latitude - a.latitude;
    final len = math.sqrt(dx * dx + dy * dy);
    if (len == 0) return _createBufferedPointPolygon(a, halfWidthDeg);

    final nx = -dy / len * halfWidthDeg;
    final ny = dx / len * halfWidthDeg;

    return [
      LatLng(a.latitude + ny, a.longitude + nx),
      LatLng(b.latitude + ny, b.longitude + nx),
      LatLng(b.latitude - ny, b.longitude - nx),
      LatLng(a.latitude - ny, a.longitude - nx),
    ];
  }

  // Input  : ninguno
  // Output : void
  // Calcula los límites geográficos de todos los eventos y encuadra la cámara del mapa
  void _fitMapToMarkers() {
    if (widget.events.isEmpty) return;

    final points = widget.events.map((e) => e.coordinates).toList();
    
    // Si solo hay 1 evento, centra la cámara en él con zoom 8
    if (points.length == 1) {
      widget.mapController.move(points.first, 8.0);
      return;
    }

    // De lo contrario, ajusta la cámara para mostrar todos los puntos con margen interior
    widget.mapController.fitCamera(
      CameraFit.bounds(
        bounds: LatLngBounds.fromPoints(points),
        padding: const EdgeInsets.all(100),
      ),
    );
  }

  // Input  : context (BuildContext)
  // Output : Widget - Mapa interactivo con teselas, polígono ajustado de impacto, puntos individuales y pines principales
  // Superpone las capas en orden ascendente para que los marcadores y puntos siempre sean visibles sobre el polígono
  @override
  Widget build(BuildContext context) {
    final List<Marker> markers = [];

    if (widget.showAllPins) {
      for (final event in widget.events) {
        final isSelected = widget.selectedEvent?.folderName == event.folderName;
        markers.add(
          Marker(
            point: event.coordinates,
            width: 40,
            height: 40,
            child: GestureDetector(
              onTap: () => widget.onPinTapped(event),
              child: _MapPin(
                color: isSelected ? const Color(0xFFE53E3E) : const Color(0xFF4299E1),
                icon: isSelected ? Icons.warning : Icons.location_on,
                isSelected: isSelected,
              ),
            ),
          ),
        );
      }
    } else if (widget.selectedEvent != null) {
      markers.add(
        Marker(
          point: widget.selectedEvent!.coordinates,
          width: 40,
          height: 40,
          child: const _MapPin(
            color: Color(0xFFE53E3E),
            icon: Icons.warning,
            isSelected: true,
          ),
        ),
      );
    }

    return FlutterMap(
      mapController: widget.mapController,
      options: const MapOptions(
        initialCenter: LatLng(20.0, 0.0), 
        initialZoom: 2.0,
        interactionOptions: InteractionOptions(
          flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
        ),
      ),
      children: [
        ColorFiltered(
          colorFilter: const ColorFilter.matrix(<double>[
            0.9, 0.0, 0.0, 0.0, 20,
            0.0, 0.9, 0.0, 0.0, 20,
            0.0, 0.0, 0.9, 0.0, 20,
            0.0, 0.0, 0.0, 1.0, 0,
          ]),
          child: TileLayer(
            urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
            userAgentPackageName: 'com.grupo7.earthquake_app',
          ),
        ),
        // Capa del polígono ajustado que delimita el área real de afectación
        if (widget.selectedEvent != null && _impactPolygonVertices.length >= 3)
          PolygonLayer(
            polygons: [
              Polygon(
                points: _impactPolygonVertices,
                color: const Color(0xFFE53E3E).withOpacity(0.16),
                borderColor: const Color(0xFFE53E3E).withOpacity(0.85),
                borderStrokeWidth: 2.5,
              ),
            ],
          ),
        // Capa reactiva que dibuja todos los puntos individuales del terremoto seleccionado al acercar la vista
        if (widget.selectedEvent != null && _selectedImpactPoints.isNotEmpty)
          _ImpactPointsLayer(points: _selectedImpactPoints),
        // Capa superior con los pines principales de los terremotos
        MarkerLayer(markers: markers),
      ],
    );
  }
}

// Input  : points (List<LatLng>)
// Output : Widget - Capa reactiva al zoom que dibuja los puntos individuales dentro del polígono
// Utiliza MapCamera.of(context) para mostrar las coordenadas del CSV desde zoom 8.5 sin bloquear el mapa
class _ImpactPointsLayer extends StatelessWidget {
  final List<LatLng> points;

  // Umbral ajustado a 8.5 para que los puntos aparezcan automáticamente al seleccionar un evento (zoom 9.0)
  static const double _minZoomToShow = 8.5;

  const _ImpactPointsLayer({required this.points});

  @override
  Widget build(BuildContext context) {
    final camera = MapCamera.of(context);

    if (camera.zoom < _minZoomToShow) {
      return const SizedBox.shrink();
    }

    final bounds = camera.visibleBounds;
    final List<CircleMarker> circles = [];

    for (final pt in points) {
      if (bounds.contains(pt)) {
        circles.add(
          CircleMarker(
            point: pt,
            radius: 4.0,
            color: const Color(0xFFE53E3E).withOpacity(0.7),
            borderColor: const Color(0xFF9B2C2C),
            borderStrokeWidth: 1,
          ),
        );
      }
    }

    if (circles.isEmpty) return const SizedBox.shrink();

    return CircleLayer(circles: circles);
  }
}

// Input  : color (Color), icon (IconData), isSelected (bool)
// Output : Widget - Marcador circular animado para representar el centroide del evento en el mapa
// Cambia su tamaño, grosor de borde y sombra cuando el pin está seleccionado
class _MapPin extends StatelessWidget {
  final Color color;
  final IconData icon;
  final bool isSelected;

  const _MapPin({required this.color, required this.icon, this.isSelected = false});

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      decoration: BoxDecoration(
        color: Colors.white,
        shape: BoxShape.circle,
        border: Border.all(color: color, width: isSelected ? 3 : 1),
        boxShadow: [
          BoxShadow(
            color: color.withOpacity(isSelected ? 0.6 : 0.3),
            blurRadius: isSelected ? 15 : 8,
            spreadRadius: isSelected ? 3 : 1,
          ),
        ],
      ),
      child: Icon(icon, color: color, size: isSelected ? 22 : 18),
    );
  }
}