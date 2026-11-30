import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import '../models/earthquake_event.dart';
import '../services/event_service.dart';
import 'map_screen.dart';
import 'simulator_screen.dart';
import 'events_screen.dart';
import '../widgets/event_info_modal.dart';

// Input  : ninguno
// Output : Widget - Pantalla principal (Dashboard) que gestiona la navegación entre vistas
// Controla el estado global de los eventos sísmicos, la selección activa y los controles flotantes sobre el mapa
class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  int _selectedIndex = 0;
  final MapController _mapController = MapController();
  
  List<EarthquakeEvent> _events = [];
  EarthquakeEvent? _selectedEvent;
  bool _showAllPins = true;
  bool _isLoading = true;

  // Input  : ninguno
  // Output : void
  // Inicializa el estado del widget y dispara la carga asíncrona de eventos sísmicos
  @override
  void initState() {
    super.initState();
    _loadEvents();
  }

  // Input  : ninguno
  // Output : Future<void> - Actualiza la lista interna de eventos y el indicador de carga
  // Consulta el servicio de eventos y actualiza la interfaz si el widget sigue montado
  Future<void> _loadEvents() async {
    setState(() => _isLoading = true);
    final events = await EventService.loadEvents();
    if (mounted) {
      setState(() {
        _events = events;
        _isLoading = false;
      });
    }
  }

  // Input  : event (EarthquakeEvent), navigateToMap (bool)
  // Output : void
  // Establece el evento seleccionado y, si corresponde, cambia a la pestaña del mapa centrando la cámara en sus coordenadas
  void _selectEvent(EarthquakeEvent event, {bool navigateToMap = true}) {
    setState(() {
      _selectedEvent = event;
      if (navigateToMap) _selectedIndex = 0;
    });

    if (navigateToMap) {
      // Desplaza la cámara del mapa hacia las coordenadas del evento seleccionado
      _mapController.move(event.coordinates, 9.0);
    }
  }

  // Input  : context (BuildContext)
  // Output : Widget - Estructura visual apilada (Stack) del panel principal
  // Renderiza la pantalla activa de fondo y superpone la barra de navegación, el modal de información y el botón de pines
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          // Vista principal según el índice de navegación seleccionado (Mapa, Simulador o Lista de Eventos)
          Positioned.fill(
            child: _selectedIndex == 0
                ? MapScreen(
                    events: _events,
                    selectedEvent: _selectedEvent,
                    mapController: _mapController,
                    showAllPins: _showAllPins,
                    onPinTapped: (event) => _selectEvent(event, navigateToMap: false),
                  )
                : _selectedIndex == 1
                    ? const SimulatorScreen()
                    : EventsScreen(
                        events: _events,
                        isLoading: _isLoading,
                        onEventSelected: _selectEvent,
                        onRefresh: _loadEvents,
                      ),
          ),
          
          // Barra de navegación lateral flotante
          Positioned(
            top: 24,
            left: 24,
            child: _buildFloatingNavRail(),
          ),

          // Modal flotante con información detallada (visible solo en el mapa cuando hay un evento seleccionado)
          if (_selectedIndex == 0 && _selectedEvent != null)
            Positioned(
              bottom: 24,
              right: 24,
              child: EventInfoModal(event: _selectedEvent!),
            ),

          // Botón flotante para alternar la visibilidad de todos los pines (visible solo en el mapa)
          if (_selectedIndex == 0)
            Positioned(
              bottom: 24,
              left: 24,
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: const [
                    BoxShadow(color: Color(0x0A000000), blurRadius: 20, offset: Offset(0, 5)),
                  ],
                ),
                child: IconButton(
                  tooltip: _showAllPins ? 'Ocultar pines' : 'Mostrar pines',
                  icon: Icon(
                    _showAllPins ? Icons.location_on : Icons.location_off,
                    color: const Color(0xFF4299E1),
                  ),
                  onPressed: () => setState(() => _showAllPins = !_showAllPins),
                ),
              ),
            ),
        ],
      ),
    );
  }

  // Input  : ninguno
  // Output : Widget - Contenedor vertical con los iconos de navegación
  // Agrupa las opciones para alternar entre Mapa, Simulador y Eventos
  Widget _buildFloatingNavRail() {
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: const [
          BoxShadow(color: Color(0x0A000000), blurRadius: 30, offset: Offset(0, 10)),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _navIcon(0, Icons.map_outlined, Icons.map, 'MAPA'),
          const SizedBox(height: 8),
          _navIcon(1, Icons.terminal_outlined, Icons.terminal, 'SIMULADOR'),
          const SizedBox(height: 8),
          _navIcon(2, Icons.list_alt_outlined, Icons.list_alt, 'EVENTOS'),
        ],
      ),
    );
  }

  // Input  : index (int), icon (IconData), activeIcon (IconData), tooltip (String)
  // Output : Widget - Botón de navegación individual animado
  // Cambia su estilo visual e icono dependiendo de si corresponde a la pestaña activa
  Widget _navIcon(int index, IconData icon, IconData activeIcon, String tooltip) {
    final isSelected = _selectedIndex == index;
    return Tooltip(
      message: tooltip,
      preferBelow: false,
      child: GestureDetector(
        onTap: () => setState(() => _selectedIndex = index),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: isSelected ? const Color(0xFFEBF8FF) : Colors.transparent,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Icon(
            isSelected ? activeIcon : icon,
            color: isSelected ? const Color(0xFF4299E1) : const Color(0xFFA0AEC0),
            size: 26,
          ),
        ),
      ),
    );
  }
}