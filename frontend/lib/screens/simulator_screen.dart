import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;

import '../services/python_service.dart';
import '../widgets/log_console.dart';

// Input  : ninguno
// Output : Widget - Pantalla de control y ejecución del simulador backend en Python
// Gestiona el ciclo de vida del análisis de datos, muestra el estado en tiempo real y despliega la consola de registros
class SimulatorScreen extends StatefulWidget {
  const SimulatorScreen({super.key});

  @override
  State<SimulatorScreen> createState() => _SimulatorScreenState();
}

class _SimulatorScreenState extends State<SimulatorScreen> {
  final _service = PythonService();
  final _logs = <String>[];
  final _subs = <StreamSubscription>[];

  String? _rootDir;
  BackendStatus _status = BackendStatus.idle;
  String _statusText = 'Buscando entorno…';
  int _finishedItems = 0;

  // Input  : ninguno
  // Output : void
  // Configura el directorio raíz del proyecto y suscribe la interfaz a los flujos de logs y eventos del servicio Python
  @override
  void initState() {
    super.initState();
    _rootDir = '../';
    if (_rootDir != null && _rootDir!.endsWith('main.py')) {
      _rootDir = File(_rootDir!).parent.path;
    }

    if (_rootDir == null) {
      _status = BackendStatus.error;
      _statusText = 'Error: No se encontró main.py';
    } else {
      _status = BackendStatus.ready;
      _statusText = 'Listo para ejecutar';
    }

    // Suscripción a las líneas de salida de la consola
    _subs.add(_service.logs.listen((line) {
      if (!mounted) return;
      setState(() => _logs.add(line));
    }));
    
    // Suscripción a los cambios de estado y conteo de elementos procesados
    _subs.add(_service.events.listen((event) {
      if (!mounted) return;
      setState(() {
        _status = event.status;
        if (event.itemName != null) _finishedItems++;
        if (event.message != null) _statusText = event.message!;
      });
    }));
  }

  // Input  : ninguno
  // Output : void
  // Cancela todas las suscripciones activas y libera los recursos del servicio Python al cerrar la pantalla
  @override
  void dispose() {
    for (final s in _subs) { s.cancel(); }
    _service.dispose();
    super.dispose();
  }

  // Input  : ninguno
  // Output : Future<void>
  // Limpia la consola y el contador previo para iniciar la ejecución del script principal en Python
  Future<void> _start() async {
    if (_rootDir == null) return;
    String safeRootDir = _rootDir!;
    if (safeRootDir.endsWith('main.py')) {
      safeRootDir = File(safeRootDir).parent.path;
    }

    setState(() {
      _logs.clear();
      _finishedItems = 0;
      _statusText = 'Iniciando…';
    });

    await _service.run(rootDir: safeRootDir);
  }

  // Input  : ninguno
  // Output : Future<void>
  // Solicita la cancelación inmediata del proceso de análisis en ejecución
  Future<void> _cancel() => _service.cancel();

  // Input  : ninguno
  // Output : void
  // Abre la carpeta de salida 'datos_extraidos' en el explorador de archivos del sistema si existe
  void _openOutputFolder() {
    if (_rootDir == null) return;
    final outputDir = p.join(_rootDir!, 'datos_extraidos');
    if (Directory(outputDir).existsSync()) {
      Process.run('explorer', [outputDir]);
    }
  }

  // Input  : ninguno
  // Output : Color - Color asociado al estado actual del backend
  // Determina el tono visual de la insignia de estado (ejecutando, finalizado, error, cancelado o listo)
  Color _pillColor() {
    switch (_status) {
      case BackendStatus.running: return Colors.blue;
      case BackendStatus.done: return Colors.green;
      case BackendStatus.error: return Colors.red;
      case BackendStatus.cancelled: return Colors.orange;
      case BackendStatus.ready: return Colors.teal;
      default: return Colors.grey;
    }
  }

  // Input  : context (BuildContext)
  // Output : Widget - Interfaz completa del simulador con indicador de estado, controles de ejecución y consola
  // Organiza los botones de acción, la información del entorno detectado y el visor de registros en tiempo real
  @override
  Widget build(BuildContext context) {
    final running = _status == BackendStatus.running || _status == BackendStatus.checking;

    // El margen interior asegura que el contenido quede despejado respecto a los elementos flotantes de la interfaz
    return Padding(
      padding: const EdgeInsets.fromLTRB(120, 24, 24, 24), // Espacio izquierdo reservado para la barra de navegación lateral
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Text('SIMULADOR', style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Colors.grey)),
              const SizedBox(width: 24),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: _pillColor().withOpacity(.15),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: _pillColor()),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(width: 8, height: 8, decoration: BoxDecoration(color: _pillColor(), shape: BoxShape.circle)),
                    const SizedBox(width: 8),
                    Text(_statusText, style: TextStyle(fontSize: 12, color: _pillColor())),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.grey.shade100,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.grey.shade300),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Entorno detectado:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                const SizedBox(height: 4),
                Text('Proyecto: ${_rootDir ?? "NO ENCONTRADO"}', style: const TextStyle(fontFamily: 'Consolas', fontSize: 12)),
              ],
            ),
          ),
          const SizedBox(height: 16),
          
          Row(
            children: [
              FilledButton.icon(
                onPressed: (running || _rootDir == null) ? null : _start,
                icon: const Icon(Icons.play_arrow),
                label: const Text('Ejecutar análisis'),
              ),
              const SizedBox(width: 12),
              OutlinedButton.icon(
                onPressed: running ? _cancel : null,
                icon: const Icon(Icons.stop),
                label: const Text('Cancelar'),
              ),
              const SizedBox(width: 12),
              OutlinedButton.icon(
                onPressed: _openOutputFolder,
                icon: const Icon(Icons.folder_open),
                label: const Text('Abrir datos'),
              ),
              const Spacer(),
              Text('Procesados: $_finishedItems', style: const TextStyle(fontWeight: FontWeight.w600)),
            ],
          ),
          const SizedBox(height: 16),
          Expanded(child: LogConsole(lines: _logs)),
        ],
      ),
    );
  }
}