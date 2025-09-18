import 'package:flutter/material.dart';
// Se importa el paquete 'path' con el prefijo 'p' para evitar conflictos.
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:intl/intl.dart';

// ====================================================================
// CAPA DE DATOS (DATA LAYER)
// Responsable de la comunicación directa con las bases de datos.
// ====================================================================

// --- Modelo de Datos (POO) ---
// Representa una sola entrada de estado de ánimo.
class Mood {
  final int? id;
  final String mood;
  final String emoji;
  final DateTime timestamp;

  Mood({this.id, required this.mood, required this.emoji, required this.timestamp});

  // Convierte un objeto Mood a un Map para la base de datos.
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'mood': mood,
      'emoji': emoji,
      // CORRECCIÓN: El método correcto es toIso8601String()
      'timestamp': timestamp.toIso8601String(),
    };
  }

  // Convierte un Map de la base de datos a un objeto Mood.
  factory Mood.fromMap(Map<String, dynamic> map) {
    return Mood(
      id: map['id'],
      mood: map['mood'],
      emoji: map['emoji'],
      timestamp: DateTime.parse(map['timestamp']),
    );
  }
}

// --- Servicio para SQLite (Patrón Singleton) ---
// Gestiona la base de datos relacional (nuestra fuente principal de verdad).
class SqliteService {
  // Asegura que solo haya una instancia de la base de datos.
  static final SqliteService _instance = SqliteService._internal();
  factory SqliteService() => _instance;
  SqliteService._internal();

  static Database? _database;

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDatabase();
    return _database!;
  }

  Future<Database> _initDatabase() async {
    final dbPath = await getDatabasesPath();
    // Se usa el prefijo 'p' para llamar a la función 'join'.
    final path = p.join(dbPath, 'moods.db');
    return await openDatabase(
      path,
      version: 1,
      onCreate: (db, version) {
        return db.execute(
          '''
          CREATE TABLE moods(
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            mood TEXT,
            emoji TEXT,
            timestamp TEXT
          )
          ''',
        );
      },
    );
  }

  // Inserta un nuevo estado de ánimo.
  Future<void> saveMood(Mood mood) async {
    final db = await database;
    await db.insert(
      'moods',
      mood.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  // Obtiene todos los estados de ánimo, ordenados por fecha.
  Future<List<Mood>> getMoods() async {
    final db = await database;
    final List<Map<String, dynamic>> maps = await db.query(
      'moods',
      orderBy: 'timestamp DESC',
    );
    return List.generate(maps.length, (i) => Mood.fromMap(maps[i]));
  }
}

// --- Servicio para Hive (Base de Datos NoSQL) ---
// La usaremos para guardar un registro rápido o "log" de actividad.
class HiveService {
  static final HiveService _instance = HiveService._internal();
  factory HiveService() => _instance;
  HiveService._internal();

  // Guarda un log simple cada vez que se registra un ánimo.
  Future<void> addMoodLog(String mood) async {
    final box = await Hive.openBox('activity_log');
    final logEntry = "Se registró el ánimo '$mood' a las ${DateFormat('HH:mm:ss').format(DateTime.now())}";
    // Usamos la fecha y hora como clave para asegurar unicidad.
    await box.put(DateTime.now().toIso8601String(), logEntry);
  }
}


// ====================================================================
// CAPA DE SERVICIO / LÓGICA DE NEGOCIO (SERVICE LAYER)
// Actúa como intermediario (Patrón Facade) entre la UI y la capa de datos.
// ====================================================================
class MoodService {
  final SqliteService _sqliteService = SqliteService();
  final HiveService _hiveService = HiveService();

  // Orquesta el guardado en ambas bases de datos.
  Future<void> recordMood(String mood, String emoji) async {
    final newMood = Mood(mood: mood, emoji: emoji, timestamp: DateTime.now());
    await _sqliteService.saveMood(newMood);
    await _hiveService.addMoodLog(mood);
  }

  // Provee el historial de ánimos a la UI.
  Future<List<Mood>> getMoodHistory() {
    return _sqliteService.getMoods();
  }
}

// ====================================================================
// PUNTO DE ENTRADA DE LA APLICACIÓN
// ====================================================================

Future<void> main() async {
  // Asegura que los bindings de Flutter estén inicializados.
  WidgetsFlutterBinding.ensureInitialized();
  // Inicializa Hive para Flutter.
  await Hive.initFlutter();
  runApp(const MoodTrackerApp());
}

class MoodTrackerApp extends StatelessWidget {
  const MoodTrackerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Registro de Ánimo',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        primarySwatch: Colors.deepPurple,
        visualDensity: VisualDensity.adaptivePlatformDensity,
        scaffoldBackgroundColor: Colors.grey[50],
        appBarTheme: const AppBarTheme(
          backgroundColor: Colors.white,
          elevation: 1,
          iconTheme: IconThemeData(color: Colors.black87),
          titleTextStyle: TextStyle(
            color: Colors.black87,
            fontSize: 20,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      home: const HomePage(),
    );
  }
}

// ====================================================================
// CAPA DE PRESENTACIÓN / UI (PRESENTATION LAYER)
// ====================================================================
class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final MoodService _moodService = MoodService();
  late Future<List<Mood>> _moodsFuture;

  @override
  void initState() {
    super.initState();
    _loadMoods();
  }

  void _loadMoods() {
    setState(() {
      _moodsFuture = _moodService.getMoodHistory();
    });
  }

  Future<void> _addMood(String mood, String emoji) async {
    await _moodService.recordMood(mood, emoji);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('¡Ánimo "$mood" guardado!'),
        backgroundColor: Colors.green,
        duration: const Duration(seconds: 2),
      ),
    );
    _loadMoods();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Registro de Ánimo'),
        centerTitle: true,
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildMoodSelector(),
            const SizedBox(height: 24),
            Text(
              'Historial Reciente',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const Divider(height: 24),
            _buildMoodHistory(),
          ],
        ),
      ),
    );
  }

  Widget _buildMoodSelector() {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            Text(
              '¿Cómo te sientes hoy?',
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _moodButton('Feliz', '😄'),
                _moodButton('Neutral', '😐'),
                _moodButton('Triste', '😞'),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _moodButton(String mood, String emoji) {
    return Column(
      children: [
        IconButton(
          icon: Text(emoji, style: const TextStyle(fontSize: 40)),
          onPressed: () => _addMood(mood, emoji),
          iconSize: 50,
        ),
        Text(mood),
      ],
    );
  }

  Widget _buildMoodHistory() {
    return Expanded(
      child: FutureBuilder<List<Mood>>(
        future: _moodsFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          } else if (snapshot.hasError) {
            return Center(child: Text('Error: ${snapshot.error}'));
          } else if (!snapshot.hasData || snapshot.data!.isEmpty) {
            return const Center(
              child: Text(
                'Aún no has registrado ningún estado de ánimo.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 16, color: Colors.grey),
              ),
            );
          }

          final moods = snapshot.data!;
          return ListView.builder(
            itemCount: moods.length,
            itemBuilder: (context, index) {
              final mood = moods[index];
              return Card(
                elevation: 1,
                margin: const EdgeInsets.symmetric(vertical: 6),
                child: ListTile(
                  leading: Text(mood.emoji, style: const TextStyle(fontSize: 28)),
                  title: Text(mood.mood, style: const TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: Text(
                    DateFormat('d \'de\' MMMM, yyyy \'a las\' HH:mm').format(mood.timestamp),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

