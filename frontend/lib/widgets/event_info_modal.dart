import 'package:flutter/material.dart';
import '../models/earthquake_event.dart';

// Input  : event (EarthquakeEvent)
// Output : Widget - Modal interactivo que muestra el resumen de impacto y detalles de un evento sísmico
// Renderiza una tarjeta expandible con cabecera fija y cuerpo desplazable
// Organiza dinámicamente las estadísticas de impacto con iconos personalizados y filtra los detalles generales
class EventInfoModal extends StatefulWidget {
  final EarthquakeEvent event;
  const EventInfoModal({super.key, required this.event});

  @override
  State<EventInfoModal> createState() => _EventInfoModalState();
}

class _EventInfoModalState extends State<EventInfoModal> {
  bool _isExpanded = true;
  final ScrollController _scrollController = ScrollController();

  // Claves a excluir de la lista "Detalles del evento" porque ya se muestran en la cabecera
  final List<String> _excludedKeys = [
    'Event Name', 'Mw', 'Local Date', 'Country', 'Region'
  ];

  // Input  : ninguno
  // Output : void
  // Libera los recursos del controlador de desplazamiento al destruir el widget
  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  // Input  : context (BuildContext)
  // Output : Widget - Estructura visual principal del modal
  // Construye el contenedor animado con detección de toques para expandir o contraer
  // Agrupa la cabecera y el contenido desplazable dentro de bordes redondeados
  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => setState(() => _isExpanded = !_isExpanded),
      child: AnimatedSize(
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeInOutCubic,
        alignment: Alignment.bottomCenter,
        child: Container(
          width: 400,
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.75,
          ),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(24),
            boxShadow: const [
              BoxShadow(color: Color(0x0A000000), blurRadius: 30, offset: Offset(0, 10)),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _buildHeader(),
                if (_isExpanded)
                  Flexible(
                    child: Scrollbar(
                      // Vincula el controlador a la barra de desplazamiento
                      controller: _scrollController,
                      thumbVisibility: true,
                      child: SingleChildScrollView(
                        // Vincula el controlador a la vista desplazable
                        controller: _scrollController,
                        padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
                        child: _buildBody(),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // Input  : ninguno
  // Output : Widget - Cabecera del modal
  // Muestra el icono de alerta, el nombre del evento, su magnitud, la fecha y el indicador de despliegue
  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      color: Colors.white,
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: const Color(0xFFE53E3E).withOpacity(0.1),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.warning_amber_rounded, color: Color(0xFFE53E3E)),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.event.eventName,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF2D3748),
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 4),
                Text(
                  'M${widget.event.magnitude} · ${widget.event.date}',
                  style: const TextStyle(fontSize: 13, color: Color(0xFF718096)),
                ),
              ],
            ),
          ),
          Icon(_isExpanded ? Icons.expand_more : Icons.expand_less, color: const Color(0xFF718096)),
        ],
      ),
    );
  }

  // Input  : ninguno
  // Output : Widget - Cuerpo con las secciones de impacto y detalles
  // Clasifica las claves de información cruda en métricas de impacto y datos generales
  // Renderiza ambas listas separadas por un divisor horizontal
  Widget _buildBody() {
    final info = widget.event.rawInfo;
    
    // Obtiene todas las claves que corresponden a estadísticas de impacto
    final impactKeys = info.keys.where((k) =>
        k == 'Fatalities' ||
        k == 'Injured' ||
        k == 'Displaced population' ||
        k == 'Economic losses' ||
        k == 'Collapsed units' ||
        k.contains('population') ||
        k.contains('units') ||
        k.contains('losses') ||
        k.contains('Losses')).toList();

    // Filtra las claves excluidas, las de impacto y las que tienen valores vacíos
    final detailKeys = info.keys.where((k) => 
        !_excludedKeys.contains(k) && 
        !impactKeys.contains(k) && 
        info[k]!.isNotEmpty).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 16),
        
        // Sección de resumen de impacto (ubicada en la parte superior)
        const _SectionTitle(title: 'RESUMEN DE IMPACTO'),
        const SizedBox(height: 12),
        
        // Itera sobre las claves de impacto para construir cada fila estilizada
        ...impactKeys.map((key) => _buildStyledImpactRow(key, info[key]!)),

        const Divider(height: 32),

        // Sección de detalles del evento (ubicada en la parte inferior)
        const _SectionTitle(title: 'DETALLES DEL EVENTO'),
        const SizedBox(height: 12),
        
        // Itera sobre las claves restantes para mostrar los pares etiqueta-valor
        ...detailKeys.map((key) => _infoRow(key, info[key]!)),
      ],
    );
  }

  // Input  : key (String), value (String)
  // Output : Widget - Fila estilizada para una métrica de impacto
  // Asigna un icono, color y etiqueta limpia en español según el tipo de métrica recibida
  Widget _buildStyledImpactRow(String key, String value) {
    IconData icon;
    Color color;
    String displayLabel;

    // Asocia las claves conocidas con sus iconos, colores y traducciones correspondientes
    switch (key) {
      case 'Fatalities':
        icon = Icons.warning;
        color = const Color(0xFFE53E3E); // Rojo
        displayLabel = 'Fallecidos';
        break;
      case 'Injured':
        icon = Icons.healing;
        color = const Color(0xFFED8936); // Naranja
        displayLabel = 'Heridos';
        break;
      case 'Displaced population':
        icon = Icons.directions_run;
        color = const Color(0xFF9F7AEA); // Morado
        displayLabel = 'Desplazados';
        break;
      case 'Economic losses':
        icon = Icons.monetization_on;
        color = const Color(0xFF38A169); // Verde
        displayLabel = 'Pérdidas económicas';
        break;
      case 'Insured losses':
        icon = Icons.monetization_on;
        color = const Color(0xFF38A169); // Verde
        displayLabel = 'Pérdidas aseguradas';
        break;
      case 'Collapsed units':
        icon = Icons.home;
        color = const Color(0xFF4299E1); // Azul
        displayLabel = 'Unidades colapsadas';
        break;
      case 'Damaged units':
        icon = Icons.home_repair_service;
        color = const Color(0xFF4299E1); // Azul
        displayLabel = 'Unidades dañadas';
        break;
      case 'Affected population':
        icon = Icons.people;
        color = const Color(0xFF718096); // Gris
        displayLabel = 'Población afectada';
        break;
      case 'Affected units':
        icon = Icons.apartment;
        color = const Color(0xFF718096); // Gris
        displayLabel = 'Unidades afectadas';
        break;
      default:
        icon = Icons.analytics;
        color = const Color(0xFF718096); // Gris
        // Limpia la etiqueta genérica eliminando sufijos redundantes
        displayLabel = key.replaceAll(' population', '').replaceAll(' units', '');
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(color: color.withOpacity(0.1), shape: BoxShape.circle),
            child: Icon(icon, color: color, size: 18),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              displayLabel, 
              style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 14, color: Color(0xFF2D3748))
            ),
          ),
          Text(
            value, 
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Color(0xFF2D3748))
          ),
        ],
      ),
    );
  }

  // Input  : label (String), value (String)
  // Output : Widget - Fila simple de dos columnas
  // Muestra el nombre del campo a la izquierda y su valor correspondiente a la derecha
  Widget _infoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 2,
            child: Text(
              label, 
              style: const TextStyle(color: Color(0xFF718096), fontSize: 13, height: 1.4),
            ),
          ),
          Expanded(
            flex: 3,
            child: Text(
              value, 
              style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 13, color: Color(0xFF2D3748), height: 1.4),
            ),
          ),
        ],
      ),
    );
  }
}

// Input  : title (String)
// Output : Widget - Encabezado de sección reutilizable
// Renderiza el título en mayúsculas con espaciado entre letras y estilo discreto
class _SectionTitle extends StatelessWidget {
  final String title;
  const _SectionTitle({required this.title});

  @override
  Widget build(BuildContext context) {
    return Text(
      title,
      style: const TextStyle(
        fontSize: 11, 
        fontWeight: FontWeight.bold, 
        color: Color(0xFFA0AEC0), 
        letterSpacing: 1.2,
      ),
    );
  }
}