import 'dart:ui';

import 'package:flutter/material.dart';
import '../models/earthquake_event.dart';

// Input  : events (List<EarthquakeEvent>), isLoading (bool), onEventSelected (Function), onRefresh (VoidCallback)
// Output : Widget - Pantalla de exploración y listado de eventos sísmicos
// Permite buscar terremotos por nombre, filtrar por país y seleccionar un evento para visualizarlo en el mapa
class EventsScreen extends StatefulWidget {
  final List<EarthquakeEvent> events;
  final bool isLoading;
  final Function(EarthquakeEvent) onEventSelected;
  final VoidCallback onRefresh;

  const EventsScreen({
    super.key,
    required this.events,
    required this.isLoading,
    required this.onEventSelected,
    required this.onRefresh,
  });

  @override
  State<EventsScreen> createState() => _EventsScreenState();
}

class _EventsScreenState extends State<EventsScreen> {
  String _searchQuery = '';
  String? _selectedCountry;

  // Input  : context (BuildContext)
  // Output : Widget - Estructura visual principal con barra de búsqueda, filtros y lista de resultados
  // Extrae los países únicos, aplica los criterios de filtrado y renderiza las tarjetas de eventos
  @override
  Widget build(BuildContext context) {
    // Obtiene la lista ordenada de países únicos para los chips de filtro
    final countries = widget.events.map((e) => e.country).toSet().toList()..sort();

    // Filtra los eventos según el texto de búsqueda y el país seleccionado
    final filteredEvents = widget.events.where((event) {
      final matchesSearch = event.eventName.toLowerCase().contains(_searchQuery.toLowerCase());
      final matchesCountry = _selectedCountry == null || event.country == _selectedCountry;
      return matchesSearch && matchesCountry;
    }).toList();

    return Container(
      color: const Color(0xFFF7F9FC),
      padding: const EdgeInsets.fromLTRB(120, 32, 32, 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Cabecera con título, contador de resultados y botón de recarga
          Row(
            children: [
              const Text(
                'EVENTOS',
                style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Color(0xFF2D3748)),
              ),
              const SizedBox(width: 16),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFF4299E1).withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '${filteredEvents.length} encontrados',
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF4299E1)),
                ),
              ),
              const Spacer(),
              IconButton(
                onPressed: widget.onRefresh,
                icon: const Icon(Icons.refresh, color: Color(0xFF4299E1)),
                tooltip: 'Actualizar eventos',
              ),
            ],
          ),
          const SizedBox(height: 24),

          // Barra de búsqueda y filtros por país
          Row(
            children: [
              // Campo de entrada para búsqueda por nombre
              Expanded(
                flex: 2,
                child: Container(
                  height: 50,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: Colors.grey.shade300),
                    boxShadow: const [
                      BoxShadow(color: Color(0x05000000), blurRadius: 10, offset: Offset(0, 4)),
                    ],
                  ),
                  child: TextField(
                    onChanged: (val) => setState(() => _searchQuery = val),
                    decoration: const InputDecoration(
                      hintText: 'Buscar por nombre del terremoto...',
                      hintStyle: TextStyle(color: Color(0xFFA0AEC0), fontSize: 14),
                      prefixIcon: Icon(Icons.search, color: Color(0xFFA0AEC0)),
                      border: InputBorder.none,
                      contentPadding: EdgeInsets.symmetric(vertical: 15),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 16),
              
              // Lista desplazable horizontal de chips de filtro por país
              Expanded(
                flex: 3,
                child: SizedBox(
                  height: 50,
                  child: ScrollConfiguration(
                    // Habilita el arrastre horizontal con el ratón en entornos de escritorio
                    behavior: ScrollConfiguration.of(context).copyWith(
                      dragDevices: {
                        PointerDeviceKind.touch,
                        PointerDeviceKind.mouse,
                      },
                    ),
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          _buildFilterChip('Todos los países', null),
                          // Itera sobre cada país único para generar su chip de selección
                          ...countries.map((c) => _buildFilterChip(c, c)),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),

          // Contenedor principal de la lista de eventos o estados vacíos/carga
          Expanded(
            child: widget.isLoading
                ? const Center(child: CircularProgressIndicator())
                : filteredEvents.isEmpty
                    ? const Center(
                        child: Text(
                          'Ningún evento coincide con los filtros.',
                          style: TextStyle(color: Color(0xFFA0AEC0)),
                        ),
                      )
                    : ListView.separated(
                        itemCount: filteredEvents.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 16),
                        itemBuilder: (context, index) {
                          final event = filteredEvents[index];
                          return _EventCard(
                            event: event,
                            onTap: () => widget.onEventSelected(event),
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }

  // Input  : label (String), countryValue (String?)
  // Output : Widget - Chip seleccionable para filtrar por país
  // Actualiza el país seleccionado en el estado al hacer clic y cambia su apariencia visual si está activo
  Widget _buildFilterChip(String label, String? countryValue) {
    final isSelected = _selectedCountry == countryValue;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: FilterChip(
        label: Text(label),
        selected: isSelected,
        onSelected: (bool selected) {
          setState(() {
            _selectedCountry = selected ? countryValue : null;
          });
        },
        backgroundColor: Colors.white,
        selectedColor: const Color(0xFF4299E1).withOpacity(0.15),
        labelStyle: TextStyle(
          color: isSelected ? const Color(0xFF4299E1) : const Color(0xFF718096),
          fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(
            color: isSelected ? const Color(0xFF4299E1) : Colors.grey.shade300,
          ),
        ),
        checkmarkColor: const Color(0xFF4299E1),
        showCheckmark: false,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      ),
    );
  }
}

// Input  : event (EarthquakeEvent), onTap (VoidCallback)
// Output : Widget - Tarjeta individual de resumen para un evento sísmico
// Muestra la insignia de magnitud con color según severidad, fecha, país y botón de acción hacia el mapa
class _EventCard extends StatelessWidget {
  final EarthquakeEvent event;
  final VoidCallback onTap;

  const _EventCard({required this.event, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Colors.grey.shade200),
          boxShadow: const [
            BoxShadow(color: Color(0x05000000), blurRadius: 10, offset: Offset(0, 4)),
          ],
        ),
        child: Row(
          children: [
            // Insignia de magnitud (rojo si es >= 6.0, naranja en caso contrario)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: event.magnitude >= 6.0 
                    ? const Color(0xFFE53E3E).withOpacity(0.1) 
                    : const Color(0xFFED8936).withOpacity(0.1),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Text(
                'M${event.magnitude.toStringAsFixed(1)}',
                style: TextStyle(
                  fontSize: 18, 
                  fontWeight: FontWeight.bold, 
                  color: event.magnitude >= 6.0 ? const Color(0xFFE53E3E) : const Color(0xFFED8936)
                ),
              ),
            ),
            const SizedBox(width: 20),
            
            // Detalles principales del evento (nombre, fecha y país)
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    event.eventName,
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF2D3748)),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      const Icon(Icons.calendar_today, size: 12, color: Color(0xFFA0AEC0)),
                      const SizedBox(width: 4),
                      Text(event.date, style: const TextStyle(fontSize: 13, color: Color(0xFF718096))),
                      const SizedBox(width: 16),
                      const Icon(Icons.public, size: 12, color: Color(0xFFA0AEC0)),
                      const SizedBox(width: 4),
                      Text(event.country, style: const TextStyle(fontSize: 13, color: Color(0xFF718096))),
                    ],
                  ),
                ],
              ),
            ),
            
            // Botón de acción para centrar el evento en el mapa
            FilledButton.icon(
              onPressed: onTap,
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF4299E1),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              ),
              icon: const Icon(Icons.map, size: 18),
              label: const Text('Ver en el mapa'),
            ),
          ],
        ),
      ),
    );
  }
}