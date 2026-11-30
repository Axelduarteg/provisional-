import 'dart:async';
import 'dart:convert';
import 'dart:io';

// Estados posibles del ciclo de vida del proceso backend en Python
enum BackendStatus { idle, checking, ready, running, done, error, cancelled }

// Input  : status (BackendStatus), message (String?), itemName (String?), exitCode (int?)
// Output : BackendEvent - Objeto de evento que notifica cambios de estado y progreso del backend
// Encapsula la información de estado emitida hacia la interfaz durante la ejecución de Python
class BackendEvent {
  final BackendStatus status;
  final String? message;
  final String? itemName;
  final int? exitCode;

  const BackendEvent({required this.status, this.message, this.itemName, this.exitCode});
}

// Input  : ninguno
// Output : PythonService - Servicio encargado de gestionar el entorno y la ejecución del backend en Python
// Verifica el intérprete, instala dependencias, ejecuta main.py y transmite registros y eventos en tiempo real
class PythonService {
  Process? _process;

  final _logCtrl = StreamController<String>.broadcast();
  final _eventCtrl = StreamController<BackendEvent>.broadcast();

  Stream<String> get logs => _logCtrl.stream;
  Stream<BackendEvent> get events => _eventCtrl.stream;
  bool get isRunning => _process != null;

  // Input  : ninguno
  // Output : Future<String?> - Nombre o ruta del ejecutable de Python disponible, o null si no se encuentra
  // Prueba los comandos habituales del sistema ('python', 'python3', 'py') para detectar una instalación válida
  Future<String?> findPython() async {
    for (final candidate in ['python', 'python3', 'py']) {
      try {
        final result = await Process.run(candidate, ['--version']);
        if (result.exitCode == 0) return candidate;
      } catch (_) {}
    }
    return null;
  }

  // Input  : pythonExe (String) - Ejecutable de Python a utilizar
  // Output : Future<bool> - true si las librerías requeridas están instaladas, false en caso contrario
  // Ejecuta una importación de prueba de pandas, numpy y geopy para validar el entorno
  Future<bool> checkDependencies(String pythonExe) async {
    try {
      final result = await Process.run(
        pythonExe,
        ['-c', 'import pandas, numpy, geopy; print("__OK__")'],
      );
      return result.exitCode == 0 && result.stdout.toString().contains('__OK__');
    } catch (_) {
      return false;
    }
  }

  // Input  : pythonExe (String), rootDir (String)
  // Output : Future<bool> - true si la instalación finalizó sin errores (código 0)
  // Instala los paquetes listados en requirements.txt mediante pip y redirige la salida al flujo de logs
  Future<bool> installRequirements(String pythonExe, String rootDir) async {
    final req = File('$rootDir${Platform.pathSeparator}requirements.txt');
    if (!await req.exists()) return true;

    _emit(const BackendEvent(status: BackendStatus.checking, message: 'Instalando dependencias…'));

    final proc = await Process.start(
      pythonExe,
      ['-m', 'pip', 'install', '-r', 'requirements.txt'],
      workingDirectory: rootDir,
    );
    
    const safeDecoder = Utf8Decoder(allowMalformed: true);
    proc.stdout.transform(safeDecoder).listen(_log);
    proc.stderr.transform(safeDecoder).listen(_log);

    final code = await proc.exitCode;
    return code == 0;
  }

  // Input  : rootDir (String), pythonExe (String?), autoInstall (bool)
  // Output : Future<void> - Ejecuta de forma asíncrona el flujo completo de análisis en Python
  // Valida el entorno, instala dependencias si es necesario, lanza main.py y supervisa su salida estándar y de error
  Future<void> run({required String rootDir, String? pythonExe, bool autoInstall = true}) async {
    if (_process != null) throw StateError('El backend ya está en ejecución.');

    _emit(const BackendEvent(status: BackendStatus.checking, message: 'Verificando entorno…'));

    final exe = pythonExe ?? await findPython();
    if (exe == null) {
      _emit(const BackendEvent(status: BackendStatus.error, message: 'Python no encontrado.'));
      return;
    }

    _log('>>> Intérprete Python: $exe');
    _log('>>> Directorio raíz: $rootDir');

    // Verifica si las dependencias necesarias están instaladas antes de iniciar
    if (!await checkDependencies(exe)) {
      _log('>>> Faltan dependencias. Buscando requirements.txt...');
      if (autoInstall) {
        final ok = await installRequirements(exe, rootDir);
        if (!ok) {
          _emit(const BackendEvent(status: BackendStatus.error, message: 'No se pudieron instalar las dependencias.'));
          return;
        }
      } else {
        _emit(const BackendEvent(status: BackendStatus.error, message: 'Instala pandas, numpy y geopy.'));
        return;
      }
    }

    _emit(const BackendEvent(status: BackendStatus.ready, message: 'Iniciando análisis…'));

    // Aquí establecemos el directorio de trabajo en la raíz.
    // Esto permite que main.py encuentre `datos/` de forma natural y guarde los resultados en `datos_extraidos/`
    _process = await Process.start(
      exe,
      ['-u', 'main.py'],
      workingDirectory: rootDir,
      environment: {
        ...Platform.environment,
        'PYTHONUNBUFFERED': '1',
        'PYTHONIOENCODING': 'utf-8',
        'PYTHONUTF8': '1',
      },
    );

    _emit(const BackendEvent(status: BackendStatus.running));

    const safeDecoder = Utf8Decoder(allowMalformed: true);

    // Escucha la salida estándar línea por línea
    _process!.stdout
        .transform(safeDecoder)
        .transform(const LineSplitter())
        .listen((line) => _handleLine(line, isError: false));

    // Escucha la salida de errores línea por línea
    _process!.stderr
        .transform(safeDecoder)
        .transform(const LineSplitter())
        .listen((line) => _handleLine(line, isError: true));

    final exitCode = await _process!.exitCode;
    _process = null;

    if (exitCode == 0) {
      _emit(const BackendEvent(status: BackendStatus.done, message: 'Análisis finalizado correctamente.'));
    } else {
      _emit(BackendEvent(status: BackendStatus.error, message: 'Python terminó con código $exitCode.', exitCode: exitCode));
    }
  }

  // Input  : ninguno
  // Output : Future<void>
  // Detiene de inmediato el proceso activo de Python si se encuentra en ejecución
  Future<void> cancel() async {
    if (_process == null) return;
    _log('>>> Enviando señal de cancelación…');
    _process!.kill();
    _process = null;
  }

  // Input  : line (String), isError (bool)
  // Output : void
  // Registra cada línea recibida del proceso y detecta mensajes de finalización de elementos individuales
  void _handleLine(String line, {required bool isError}) {
    _log(isError ? '[stderr] $line' : line);
    final finished = RegExp(r'^(.+?)\s+finished$').firstMatch(line);
    if (finished != null) {
      _emit(BackendEvent(status: BackendStatus.running, itemName: finished.group(1)));
    }
  }

  // Input  : line (String)
  // Output : void
  // Envía una línea de texto al stream de registros si el controlador sigue abierto
  void _log(String line) {
    if (!_logCtrl.isClosed) _logCtrl.add(line);
  }

  // Input  : event (BackendEvent)
  // Output : void
  // Emite un evento de estado al stream correspondiente si el controlador sigue abierto
  void _emit(BackendEvent event) {
    if (!_eventCtrl.isClosed) _eventCtrl.add(event);
  }

  // Input  : ninguno
  // Output : void
  // Finaliza cualquier proceso residual y cierra los controladores de streams para liberar recursos
  void dispose() {
    _process?.kill();
    _logCtrl.close();
    _eventCtrl.close();
  }
}