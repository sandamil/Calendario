import 'package:flutter/foundation.dart' show kIsWeb, visibleForTesting;

import 'dart:async';

import 'package:path/path.dart';
import 'package:path_provider/path_provider.dart';

import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi_web/sqflite_ffi_web.dart';

import 'persistence_coordinator.dart';
import '../../modules/sync/services/sync_identity.dart';
import '../../modules/sync/services/sync_events.dart';

import '../model/task_model.dart';

class NotasDB {
  static final NotasDB instance = NotasDB._();
  factory NotasDB() => instance;
  NotasDB._() : _factoryOverride = null, _pathOverride = null;

  @visibleForTesting
  NotasDB.forTesting({required DatabaseFactory factory, required String path})
    : _factoryOverride = factory,
      _pathOverride = path;

  /// Opens an isolated database for recovery staging.
  NotasDB.forRecovery({required DatabaseFactory factory, required String path})
    : _factoryOverride = factory,
      _pathOverride = path;

  final DatabaseFactory? _factoryOverride;
  final String? _pathOverride;
  Database? _db;
  final String databaseName = 'notas_database.db';
  final String taskTable = 'Notas';
  static const int _version = 10;

  Future<Database> get db async {
    if (_db != null) {
      return _db!;
    }
    _db ??= await init();
    return _db!;
  }

  Future<String> databasePath() async {
    if (_pathOverride != null) return _pathOverride;
    if (kIsWeb) {
      return databaseName;
    }
    final documentDirectory = await getApplicationDocumentsDirectory();
    return join(documentDirectory.path, databaseName);
  }

  Future<Database> init() async {
    if (kIsWeb && _factoryOverride == null) {
      databaseFactory = databaseFactoryFfiWeb;
    }
    final path = await databasePath();
    final factory = _factoryOverride ?? databaseFactory;
    return await factory.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: _version,
        onCreate: _onCreate,
        onUpgrade: _onUpgrade,
        onOpen: _ensureColumns,
      ),
    );
  }

  // void _onCreate(Database db, int version) async {
  //   await db.execute('CREATE TABLE IF NOT EXISTS $taskTable('
  //       'id INTEGER PRIMARY KEY, '
  //       'title TEXT, site TEXT, '
  //       'notes TEXT, '
  //       'startTimeMilliseconds INTEGER, '
  //       'endTimeMilliseconds INTEGER, '
  //       'time TEXT, '
  //       'isImportant INTEGER, '
  //       'idAlarma INTEGER, '
  //       'alarmaActivadaString TEXT, '
  //       'isAlarmaCreated INTEGER, '
  //       'isAlarmaCreated INTEGER)'
  //   );
  // }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute(
      'CREATE TABLE IF NOT EXISTS $taskTable('
      'id INTEGER PRIMARY KEY, '
      'title TEXT, '
      'site TEXT, '
      'notes TEXT, '
      'startTimeMilliseconds INTEGER, '
      'endTimeMilliseconds INTEGER, '
      'time TEXT, '
      'isImportant INTEGER, '
      'idAlarma INTEGER, '
      'alarmaHora TEXT, '
      'alarmaTimestamp INTEGER, '
      'alarmaActivadaString TEXT, '
      'isAlarmaCreated INTEGER, '
      'notificationMode TEXT NOT NULL DEFAULT \'notificacion\', '
      'syncKey TEXT, '
      'syncRevision INTEGER NOT NULL DEFAULT 0, '
      'isCompleted INTEGER NOT NULL DEFAULT 0, '
      'recurrence TEXT NOT NULL DEFAULT \'\', '
      'latitude REAL, longitude REAL, '
      'categorias TEXT NOT NULL DEFAULT \'[]\', '
      'systemCalendarId INTEGER, systemCalendarEventId TEXT, '
      'systemCalendarOccurrenceStartMs INTEGER, systemCalendarTitle TEXT, '
      'systemCalendarDescription TEXT, systemCalendarLocation TEXT, '
      'systemCalendarSourceStartMs INTEGER, systemCalendarSourceEndMs INTEGER)',
    );
    await _createCategoriesTable(db);
  }

  Future<void> _createCategoriesTable(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS Categorias(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        nombre TEXT NOT NULL UNIQUE,
        color INTEGER NOT NULL
      )
    ''');
  }

  // Asegura las columnas necesarias tanto en actualizaciones como al abrir.
  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    await _ensureColumns(db);
  }

  // Añade solo columnas ausentes; nunca borra ni recrea la tabla.
  Future<void> _ensureColumns(Database db) async {
    final info = await db.rawQuery('PRAGMA table_info($taskTable)');
    final columns = info.map((column) => column['name'] as String).toSet();

    if (columns.isEmpty) {
      throw StateError(
        'No existe la tabla $taskTable; se cancela la reparación.',
      );
    }

    if (!columns.contains('alarmaHora')) {
      await db.execute('ALTER TABLE $taskTable ADD COLUMN alarmaHora TEXT');
    }

    if (!columns.contains('notificationMode')) {
      await db.execute(
        "ALTER TABLE $taskTable ADD COLUMN notificationMode TEXT NOT NULL DEFAULT 'notificacion'",
      );
    }

    if (!columns.contains('alarmaTimestamp')) {
      await db.execute(
        'ALTER TABLE $taskTable ADD COLUMN alarmaTimestamp INTEGER',
      );
    }
    if (!columns.contains('syncKey')) {
      await db.execute('ALTER TABLE $taskTable ADD COLUMN syncKey TEXT');
    }
    if (!columns.contains('syncRevision')) {
      await db.execute(
        'ALTER TABLE $taskTable ADD COLUMN syncRevision INTEGER NOT NULL DEFAULT 0',
      );
    }
    if (!columns.contains('isCompleted')) {
      await db.execute(
        'ALTER TABLE $taskTable ADD COLUMN isCompleted INTEGER NOT NULL DEFAULT 0',
      );
    }
    if (!columns.contains('recurrence')) {
      await db.execute(
        "ALTER TABLE $taskTable ADD COLUMN recurrence TEXT NOT NULL DEFAULT ''",
      );
    }
    if (!columns.contains('latitude')) {
      await db.execute('ALTER TABLE $taskTable ADD COLUMN latitude REAL');
    }
    if (!columns.contains('longitude')) {
      await db.execute('ALTER TABLE $taskTable ADD COLUMN longitude REAL');
    }
    if (!columns.contains('categorias')) {
      await db.execute(
        "ALTER TABLE $taskTable ADD COLUMN categorias TEXT NOT NULL DEFAULT '[]'",
      );
    }
    final systemColumns = <String, String>{
      'systemCalendarId': 'INTEGER',
      'systemCalendarEventId': 'TEXT',
      'systemCalendarOccurrenceStartMs': 'INTEGER',
      'systemCalendarTitle': 'TEXT',
      'systemCalendarDescription': 'TEXT',
      'systemCalendarLocation': 'TEXT',
      'systemCalendarSourceStartMs': 'INTEGER',
      'systemCalendarSourceEndMs': 'INTEGER',
    };
    for (final entry in systemColumns.entries) {
      if (!columns.contains(entry.key)) {
        await db.execute(
          'ALTER TABLE $taskTable ADD COLUMN ${entry.key} ${entry.value}',
        );
      }
    }
    await _createCategoriesTable(db);
    await _backfillMissingSyncKeys(db);
    await _ensureSyncInfrastructure(db);
  }

  Future<void> _backfillMissingSyncKeys(DatabaseExecutor db) async {
    final rows = await db.query(
      taskTable,
      where: "syncKey IS NULL OR syncKey = ''",
      orderBy: 'id ASC',
    );
    final occurrences = <String, int>{};
    for (final row in rows) {
      final values = [
        row['title'],
        row['site'],
        row['notes'],
        row['startTimeMilliseconds'],
        row['endTimeMilliseconds'],
        row['isImportant'],
        row['notificationMode'],
      ];
      final fingerprint = jsonEncode(values);
      final occurrence = occurrences.update(
        fingerprint,
        (value) => value + 1,
        ifAbsent: () => 0,
      );
      final key = legacySyncKey('note', [...values, occurrence]);
      await db.update(
        taskTable,
        {'syncKey': key},
        where: 'id = ?',
        whereArgs: [row['id']],
      );
    }
  }

  Future<void> _ensureSyncInfrastructure(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS sync_outbox (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        sync_key TEXT NOT NULL UNIQUE,
        operation TEXT NOT NULL CHECK (operation IN ('upsert', 'delete')),
        created_at INTEGER NOT NULL
      )
    ''');
    final outbox = await db.rawQuery('PRAGMA table_info(sync_outbox)');
    for (final column in [
      'base_revision INTEGER',
      'scope TEXT',
      'token TEXT',
    ]) {
      if (!outbox.any((r) => r['name'] == column.split(' ').first)) {
        await db.execute('ALTER TABLE sync_outbox ADD COLUMN $column');
      }
    }
    await db.execute('''
      CREATE TABLE IF NOT EXISTS sync_meta (
        key TEXT PRIMARY KEY,
        value TEXT NOT NULL
      )
    ''');
    await db.execute(
      'CREATE UNIQUE INDEX IF NOT EXISTS notas_sync_key_idx ON $taskTable(syncKey)',
    );
    await db.execute('DROP TRIGGER IF EXISTS notas_sync_insert');
    await db.execute('DROP TRIGGER IF EXISTS notas_sync_update');
    await db.execute('DROP TRIGGER IF EXISTS notas_sync_delete');
    await db.execute('''
      CREATE TRIGGER IF NOT EXISTS notas_sync_insert
      AFTER INSERT ON $taskTable
      WHEN COALESCE((SELECT value FROM sync_meta WHERE key = 'applying_remote'), '0') <> '1' AND NEW.syncKey IS NOT NULL
      BEGIN
        INSERT OR IGNORE INTO sync_outbox(sync_key, operation, created_at)
        VALUES (NEW.syncKey, 'upsert', CAST((julianday('now') - 2440587.5) * 86400000000 AS INTEGER));
        UPDATE sync_outbox SET operation = 'upsert', token=hex(randomblob(16)), scope=NULL, base_revision=NEW.syncRevision, created_at = CAST((julianday('now') - 2440587.5) * 86400000000 AS INTEGER) WHERE sync_key = NEW.syncKey;
      END
    ''');
    await db.execute('''
      CREATE TRIGGER IF NOT EXISTS notas_sync_update
      AFTER UPDATE ON $taskTable
      WHEN COALESCE((SELECT value FROM sync_meta WHERE key = 'applying_remote'), '0') <> '1' AND OLD.syncKey IS NOT NULL AND NEW.syncKey IS NOT NULL
      BEGIN
        INSERT OR IGNORE INTO sync_outbox(sync_key, operation, created_at)
        VALUES (OLD.syncKey, 'delete', CAST((julianday('now') - 2440587.5) * 86400000000 AS INTEGER));
        UPDATE sync_outbox SET operation = 'delete', token=hex(randomblob(16)), scope=NULL, base_revision=OLD.syncRevision, created_at = CAST((julianday('now') - 2440587.5) * 86400000000 AS INTEGER) WHERE sync_key = OLD.syncKey;
        INSERT OR IGNORE INTO sync_outbox(sync_key, operation, created_at)
        VALUES (NEW.syncKey, 'upsert', CAST((julianday('now') - 2440587.5) * 86400000000 AS INTEGER));
        UPDATE sync_outbox SET operation = 'upsert', token=hex(randomblob(16)), scope=NULL, base_revision=NEW.syncRevision, created_at = CAST((julianday('now') - 2440587.5) * 86400000000 AS INTEGER) WHERE sync_key = NEW.syncKey;
      END
    ''');
    await db.execute('''
      CREATE TRIGGER IF NOT EXISTS notas_sync_delete
      AFTER DELETE ON $taskTable
      WHEN COALESCE((SELECT value FROM sync_meta WHERE key = 'applying_remote'), '0') <> '1' AND OLD.syncKey IS NOT NULL
      BEGIN
        INSERT OR IGNORE INTO sync_outbox(sync_key, operation, created_at)
        VALUES (OLD.syncKey, 'delete', CAST((julianday('now') - 2440587.5) * 86400000000 AS INTEGER));
        UPDATE sync_outbox SET operation = 'delete', token=hex(randomblob(16)), scope=NULL, base_revision=OLD.syncRevision, created_at = CAST((julianday('now') - 2440587.5) * 86400000000 AS INTEGER) WHERE sync_key = OLD.syncKey;
      END
    ''');
  }

  // El modelo y SQLite comparten los campos persistidos.
  Map<String, Object?> _mapParaBD(Task notas) {
    return notas.toMap();
  }

  Future<int> insertNotas(Task notas) => PersistenceCoordinator.run(() async {
    notas.syncKey ??= newSyncKey();
    final dbClient = await db;
    final id = await dbClient.insert(
      taskTable,
      _mapParaBD(notas),
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
    if (id > 0) SyncEvents.instance.notifyLocalChange();
    return id;
  });

  Future<Task> select(int id) => PersistenceCoordinator.read(() async {
    var dbClient = await db;
    final List<Map<String, dynamic>> maps = await dbClient.query(
      taskTable,
      where: "id = ?",
      whereArgs: [id],
    );
    if (maps.length == 1) {
      // fromMap lee todos los campos persistidos (incluidos isCompleted
      // y recurrence, que la construcción manual anterior omitía).
      return Task.fromMap(maps[0]);
    } else {
      throw FormatException(
        'Los datos de la base de datos son anormales, hay ${maps.length}!!! ¿ ++  ?',
      );
    }
  });

  Future<List<Task>> getNotesFromDB() => PersistenceCoordinator.read(() async {
    var dbClient = await db;
    List<Task> notesList = [];
    List<Map> maps = await dbClient.query(
      taskTable,
      columns: [
        'id',
        'title',
        'site',
        'notes',
        'startTimeMilliseconds',
        'endTimeMilliseconds',
        'time',
        'isImportant',
        'idAlarma',
        'alarmaHora',
        'alarmaTimestamp',
        'alarmaActivadaString',
        'isAlarmaCreated',
        'notificationMode',
        'syncKey',
        'syncRevision',
        // OJO: esta lista debe incluir TODOS los campos de Task.fromMap.
        // Faltaban isCompleted/recurrence/latitud/longitud/categorias y
        // los listados siempre los leían como vacíos (el botón de
        // completar parecía no funcionar tras recargar).
        'isCompleted',
        'recurrence',
        'latitude',
        'longitude',
        'categorias', 'systemCalendarId', 'systemCalendarEventId',
        'systemCalendarOccurrenceStartMs', 'systemCalendarTitle',
        'systemCalendarDescription', 'systemCalendarLocation',
        'systemCalendarSourceStartMs', 'systemCalendarSourceEndMs',
      ],
    );
    if (maps.isNotEmpty) {
      for (var map in maps) {
        notesList.add(Task.fromMap(map));
      }
    }
    if (notesList.any((n) => n.recurrence.isNotEmpty) &&
        (await dbClient.rawQuery(
          "SELECT 1 FROM sqlite_master WHERE type='table' AND name='local_occurrences'",
        )).isNotEmpty) {
      final byKey = {
        for (final n in notesList)
          if (n.syncKey != null) n.syncKey: n,
      };
      for (final row in await dbClient.query('local_occurrences')) {
        final task = byKey[row['series']];
        if (task != null) {
          (task.overrides ??= {})[row['instant'] as int] = (
            title: row['title'] as String,
            body: row['body'] as String,
          );
        }
      }
    }
    return notesList;
  });

  Future<void> getNotaID(Task notas) => update(notas);

  Future<void> update(Task notas) => PersistenceCoordinator.run(() async {
    notas.syncKey ??= newSyncKey();
    final dbClient = await db;
    final updated = await dbClient.update(
      taskTable,
      _mapParaBD(notas),
      where: 'id = ?',
      whereArgs: [notas.id],
    );
    if (updated > 0) SyncEvents.instance.notifyLocalChange();
  });

  static const String categoriaImportacion = 'Importación';
  static const String _categoriasOrdenKey = 'categorias_orden_v1';

  /// Guarda el orden manual de la lista horizontal de categorías.
  Future<void> setCategoriasOrden(List<String> nombres) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_categoriasOrdenKey, nombres);
  }

  /// Categorías registradas, más las que aparezcan en notas sin registro
  /// (p. ej. tras restaurar una copia), con color por defecto.
  Future<List<CategoriaNota>> getCategorias() =>
      PersistenceCoordinator.read(() async {
        final dbClient = await db;
        final rows = await dbClient.query(
          'Categorias',
          orderBy: 'nombre COLLATE NOCASE ASC',
        );
        final resultado = [
          for (final row in rows)
            CategoriaNota(
              id: (row['id'] as num?)?.toInt(),
              nombre: row['nombre'].toString(),
              color:
                  (row['color'] as num?)?.toInt() ?? CategoriaNota.defaultColor,
            ),
        ];
        final registradas = resultado.map((c) => c.nombre).toSet();
        final notas = await dbClient.query(taskTable, columns: ['categorias']);
        final huerfanas = <String>{};
        for (final row in notas) {
          for (final nombre in decodeCategorias(row['categorias'])) {
            if (!registradas.contains(nombre)) huerfanas.add(nombre);
          }
        }
        resultado.addAll([
          for (final nombre in huerfanas)
            CategoriaNota(nombre: nombre, color: CategoriaNota.defaultColor),
        ]);
        // Orden manual persistido (prefs): primero las del orden guardado,
        // el resto alfabético. Reordenar no toca notas ni asignaciones.
        final prefs = await SharedPreferences.getInstance();
        final ordenGuardado =
            prefs.getStringList(_categoriasOrdenKey) ?? const [];
        final indice = {
          for (var i = 0; i < ordenGuardado.length; i++) ordenGuardado[i]: i,
        };
        resultado.sort((a, b) {
          final ia = indice[a.nombre] ?? 1 << 30;
          final ib = indice[b.nombre] ?? 1 << 30;
          if (ia != ib) return ia.compareTo(ib);
          return a.nombre.toLowerCase().compareTo(b.nombre.toLowerCase());
        });
        return resultado;
      });

  Future<CategoriaNota> crearCategoria(String nombre, int color) =>
      PersistenceCoordinator.run(() async {
        final limpio = nombre.trim();
        if (limpio.isEmpty) {
          throw ArgumentError('La categoría necesita un nombre');
        }
        final dbClient = await db;
        final existing = await dbClient.query(
          'Categorias',
          where: 'nombre = ?',
          whereArgs: [limpio],
        );
        if (existing.isNotEmpty) {
          return CategoriaNota(
            id: (existing.first['id'] as num?)?.toInt(),
            nombre: limpio,
            color: (existing.first['color'] as num?)?.toInt() ?? color,
          );
        }
        final id = await dbClient.insert('Categorias', {
          'nombre': limpio,
          'color': color,
        });
        return CategoriaNota(id: id, nombre: limpio, color: color);
      });

  /// Renombra (y opcionalmente recolorea) una categoría en todas las notas.
  Future<void> renombrarCategoria(
    String actual,
    String nuevo, {
    int? color,
  }) => PersistenceCoordinator.run(() async {
    final limpio = nuevo.trim();
    if (limpio.isEmpty) throw ArgumentError('La categoría necesita un nombre');
    final dbClient = await db;
    await dbClient.update(
      'Categorias',
      {'nombre': limpio, 'color': ?color},
      where: 'nombre = ?',
      whereArgs: [actual],
    );
    if (color != null && limpio != actual) {
      // Categoría huérfana recoloreada: crear su registro con el nuevo
      // nombre solo si no existe ya una categoría con ese nombre.
      final destino = await dbClient.query(
        'Categorias',
        where: 'nombre = ?',
        whereArgs: [limpio],
      );
      if (destino.isEmpty) {
        await dbClient.insert('Categorias', {'nombre': limpio, 'color': color});
      }
    } else if (color != null) {
      await dbClient.update(
        'Categorias',
        {'color': color},
        where: 'nombre = ?',
        whereArgs: [limpio],
      );
    }
    await _rewriteCategoriasEnNotas(dbClient, (categorias) {
      if (!categorias.contains(actual)) return categorias;
      final nuevas = <String>[];
      for (final nombre in categorias) {
        final asignado = nombre == actual ? limpio : nombre;
        if (!nuevas.contains(asignado)) nuevas.add(asignado);
      }
      return nuevas;
    });
  });

  /// Elimina la categoría del registro y de las notas. Las notas NO se borran.
  Future<void> eliminarCategoria(String nombre) =>
      PersistenceCoordinator.run(() async {
        final dbClient = await db;
        await dbClient.delete(
          'Categorias',
          where: 'nombre = ?',
          whereArgs: [nombre],
        );
        await _rewriteCategoriasEnNotas(dbClient, (categorias) {
          return [
            for (final item in categorias)
              if (item != nombre) item,
          ];
        });
      });

  /// Asegura la categoría de importación (se reutiliza, nunca se duplica).
  Future<String> asegurarCategoriaImportacion() async {
    final categorias = await getCategorias();
    if (categorias.any((c) => c.nombre == categoriaImportacion)) {
      return categoriaImportacion;
    }
    await crearCategoria(categoriaImportacion, CategoriaNota.defaultColor);
    return categoriaImportacion;
  }

  Future<void> _rewriteCategoriasEnNotas(
    DatabaseExecutor dbClient,
    List<String> Function(List<String>) transform,
  ) async {
    final rows = await dbClient.query(taskTable, columns: ['id', 'categorias']);
    for (final row in rows) {
      final actuales = decodeCategorias(row['categorias']);
      final nuevas = transform(actuales);
      final unchanged =
          nuevas.length == actuales.length &&
          List.generate(
            nuevas.length,
            (i) => nuevas[i] == actuales[i],
          ).every((same) => same);
      if (unchanged) continue;
      await dbClient.update(
        taskTable,
        {'categorias': jsonEncode(nuevas)},
        where: 'id = ?',
        whereArgs: [row['id']],
      );
    }
    SyncEvents.instance.notifyLocalChange();
  }

  Future<void> delete(int id) => PersistenceCoordinator.run(() async {
    final dbClient = await db;
    final deleted = await dbClient.delete(
      taskTable,
      where: 'id = ?',
      whereArgs: [id],
    );
    if (deleted > 0) SyncEvents.instance.notifyLocalChange();
  });

  Future<int> pendingCount() async {
    final client = await db;
    final rows = await client.rawQuery('SELECT COUNT(*) AS n FROM sync_outbox');
    return (rows.single['n'] as num).toInt();
  }

  Future<List<Map<String, Object?>>> pendingSyncChanges() async {
    final client = await db;
    return client.query('sync_outbox', orderBy: 'id ASC');
  }

  Future<bool> hasPendingSyncChange(String syncKey) async {
    final client = await db;
    final rows = await client.query(
      'sync_outbox',
      columns: ['id'],
      where: 'sync_key = ?',
      whereArgs: [syncKey],
      limit: 1,
    );
    return rows.isNotEmpty;
  }

  Future<void> acknowledgeSyncChanges(
    List<Map<String, Object?>> changes,
  ) async {
    if (changes.isEmpty) return;
    final client = await db;
    for (final change in changes) {
      await client.delete(
        'sync_outbox',
        where: 'id = ? AND created_at = ? AND operation = ? AND token IS ?',
        whereArgs: [
          change['id'],
          change['created_at'],
          change['operation'],
          change['token'],
        ],
      );
    }
  }

  Future<void> queueSelected(Set<String> keys) async {
    if (keys.isEmpty) return;
    final client = await db;
    await client.transaction((txn) async {
      for (final key in keys) {
        await txn.rawInsert(
          "INSERT OR IGNORE INTO sync_outbox(sync_key,operation,created_at) SELECT syncKey,'upsert',? FROM $taskTable WHERE syncKey=?",
          [DateTime.now().microsecondsSinceEpoch, key],
        );
      }
    });
  }

  Future<void> queueAllForSync() async {
    final client = await db;
    await _backfillMissingSyncKeys(client);
    await client.rawInsert('''
      INSERT OR REPLACE INTO sync_outbox(sync_key, operation, created_at)
      SELECT syncKey, 'upsert', CAST((julianday('now') - 2440587.5) * 86400000000 AS INTEGER)
      FROM $taskTable WHERE syncKey IS NOT NULL
    ''');
  }

  Future<bool> applyRemoteNote(
    Map<String, dynamic> row, {
    Map<String, Object?>? resolving,
  }) async {
    final client = await db;
    final key = row['sync_key']?.toString();
    if (key == null || key.isEmpty) return false;
    return client.transaction((txn) async {
      final pending = await txn.query(
        'sync_outbox',
        where: 'sync_key = ?',
        whereArgs: [key],
        limit: 1,
      );
      if (resolving == null) {
        if (pending.isNotEmpty) return false;
      } else if (pending.isEmpty ||
          [
            'id',
            'sync_key',
            'operation',
            'created_at',
            'token',
          ].any((k) => pending.single[k] != resolving[k])) {
        return false;
      }
      await txn.insert('sync_meta', {
        'key': 'applying_remote',
        'value': '1',
      }, conflictAlgorithm: ConflictAlgorithm.replace);
      try {
        final existing = await txn.query(
          taskTable,
          where: 'syncKey = ?',
          whereArgs: [key],
          limit: 1,
        );
        final incomingRevision = (row['revision'] as num?)?.toInt() ?? 0;
        final currentRevision = existing.isEmpty
            ? 0
            : (existing.first['syncRevision'] as num?)?.toInt() ?? 0;
        if (existing.isNotEmpty && incomingRevision < currentRevision) {
          return resolving == null;
        }
        if (resolving != null) {
          await txn.delete(
            'sync_outbox',
            where: 'sync_key = ?',
            whereArgs: [key],
          );
        } else if (existing.isNotEmpty && incomingRevision == currentRevision) {
          return true;
        }
        if (row['is_deleted'] == true) {
          await txn.delete(taskTable, where: 'syncKey = ?', whereArgs: [key]);
        } else {
          final old = existing.isEmpty ? <String, Object?>{} : existing.first;
          await txn.insert(taskTable, {
            'id': old['id'],
            'syncKey': key,
            'syncRevision': (row['revision'] as num?)?.toInt() ?? 0,
            'title': row['title'],
            'site': row['site'],
            'notes': row['content'] ?? '',
            'startTimeMilliseconds': row['start_time_ms'],
            'endTimeMilliseconds': row['end_time_ms'],
            'isImportant': row['is_important'] == true ? 1 : 0,
            'notificationMode': row['notification_mode'] == 'alarma'
                ? 'alarma'
                : 'notificacion',
            'idAlarma': old['idAlarma'],
            'alarmaHora': old['alarmaHora'],
            'alarmaTimestamp': old['alarmaTimestamp'],
            'alarmaActivadaString': old['alarmaActivadaString'],
            'isAlarmaCreated': old['isAlarmaCreated'] ?? 0,
            // Campos solo locales (aún no sincronizados): se conservan.
            'isCompleted': old['isCompleted'] ?? 0,
            'recurrence': old['recurrence'] ?? '',
            'latitude': old['latitude'],
            'longitude': old['longitude'],
            'categorias': old['categorias'] ?? '[]',
            'systemCalendarId': old['systemCalendarId'],
            'systemCalendarEventId': old['systemCalendarEventId'],
            'systemCalendarOccurrenceStartMs':
                old['systemCalendarOccurrenceStartMs'],
            'systemCalendarTitle': old['systemCalendarTitle'],
            'systemCalendarDescription': old['systemCalendarDescription'],
            'systemCalendarLocation': old['systemCalendarLocation'],
            'systemCalendarSourceStartMs': old['systemCalendarSourceStartMs'],
            'systemCalendarSourceEndMs': old['systemCalendarSourceEndMs'],
          }, conflictAlgorithm: ConflictAlgorithm.replace);
        }
        return true;
      } finally {
        await txn.delete(
          'sync_meta',
          where: 'key = ?',
          whereArgs: ['applying_remote'],
        );
      }
    });
  }

  Future<void> setSyncRevision(String key, int revision) async {
    final client = await db;
    await client.transaction((txn) async {
      await txn.insert('sync_meta', {
        'key': 'applying_remote',
        'value': '1',
      }, conflictAlgorithm: ConflictAlgorithm.replace);
      try {
        await txn.update(
          taskTable,
          {'syncRevision': revision},
          where: 'syncKey = ?',
          whereArgs: [key],
        );
      } finally {
        await txn.delete(
          'sync_meta',
          where: 'key = ?',
          whereArgs: ['applying_remote'],
        );
      }
    });
  }

  Future<Map<String, Object?>?> noteBySyncKey(String key) async {
    final client = await db;
    final rows = await client.query(
      taskTable,
      where: 'syncKey = ?',
      whereArgs: [key],
      limit: 1,
    );
    return rows.isEmpty ? null : rows.first;
  }

  // close() async {
  //   await db.close();
  // }

  Future<void> close() => PersistenceCoordinator.run(_close);

  Future<void> _close() async {
    final database = _db;
    if (database == null) return;
    _db = null;
    await database.close();
  }
}
