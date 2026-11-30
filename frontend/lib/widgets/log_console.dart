import 'package:flutter/material.dart';

// Input  : lines (List<String>) - Lista de líneas de texto emitidas por la consola
// Output : Widget - Consola visual de registros con desplazamiento automático y resaltado por tipo de mensaje
// Renderiza un contenedor oscuro estilo terminal que colorea errores, advertencias e información del sistema
class LogConsole extends StatefulWidget {
  final List<String> lines;
  const LogConsole({super.key, required this.lines});

  @override
  State<LogConsole> createState() => _LogConsoleState();
}

class _LogConsoleState extends State<LogConsole> {
  final _scrollCtrl = ScrollController();

  // Input  : old (LogConsole) - Instancia anterior del widget antes de actualizarse
  // Output : void
  // Desplaza automáticamente la vista hacia el final cuando llegan nuevas líneas si el usuario ya está cerca del borde inferior
  @override
  void didUpdateWidget(covariant LogConsole old) {
    super.didUpdateWidget(old);
    // Desplazamiento automático hacia abajo al llegar nuevas líneas (si el usuario ya está cerca del final)
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollCtrl.hasClients) return;
      final pos = _scrollCtrl.position;
      if (pos.pixels >= pos.maxScrollExtent - 80) {
        _scrollCtrl.jumpTo(pos.maxScrollExtent);
      }
    });
  }

  // Input  : ninguno
  // Output : void
  // Libera los recursos del controlador de desplazamiento al destruir el widget
  @override
  void dispose() {
    _scrollCtrl.dispose();
    super.dispose();
  }

  // Input  : line (String) - Línea individual de texto del registro
  // Output : Color - Color de texto correspondiente al nivel o prefijo del mensaje
  // Asigna rojo para errores ([stderr]), amarillo para advertencias ([Warning]), azul para comandos (>>>) y gris claro por defecto
  Color _colorFor(String line) {
    if (line.startsWith('[stderr]')) return const Color(0xFFF48771);
    if (line.startsWith('[Warning]')) return const Color(0xFFDCDCAA);
    if (line.startsWith('>>>')) return const Color(0xFF569CD6);
    return const Color(0xFFD4D4D4);
  }

  // Input  : context (BuildContext)
  // Output : Widget - Contenedor estilizado con barra de desplazamiento y lista dinámica de registros
  // Construye la interfaz de la terminal utilizando una fuente monoespaciada para facilitar la lectura de logs
  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF1E1E1E),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFF333333)),
      ),
      child: Scrollbar(
        controller: _scrollCtrl,
        thumbVisibility: true,
        child: ListView.builder(
          controller: _scrollCtrl,
          padding: const EdgeInsets.all(12),
          itemCount: widget.lines.length,
          itemBuilder: (_, i) => Text(
            widget.lines[i],
            style: TextStyle(
              fontFamily: 'Consolas',
              fontSize: 12.5,
              height: 1.45,
              color: _colorFor(widget.lines[i]),
            ),
          ),
        ),
      ),
    );
  }
}