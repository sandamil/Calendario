import '../../../data/local/calendarDatabase.dart';
import '../../../data/local/persistence_coordinator.dart';
import '../../sync/services/supabase_sync_service.dart';
import '../../sync/services/sync_events.dart';
import '../../notas/providers/notas_list_provider.dart';
import '../../notas/services/android_calendar.dart';

import 'package:sqflite/sqflite.dart' show ConflictAlgorithm;

import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:calendario2/app/components/custom_snackbar.dart';
import 'package:calendario2/app/data/local/backup_service.dart';
import 'package:calendario2/app/data/local/my_shared_pref.dart';
import 'package:calendario2/app/modules/home/providers/calendar_providers.dart';
import 'package:calendario2/app/data/model/language.dart';
import 'package:calendario2/config/theme/theme_provider.dart';
import 'package:calendario2/config/translations/localization_service.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class AjustesState {
  final List<Language> languages;
  final Language selectedLanguage;

  const AjustesState({required this.languages, required this.selectedLanguage});

  AjustesState copyWith({
    List<Language>? languages,
    Language? selectedLanguage,
  }) {
    return AjustesState(
      languages: languages ?? this.languages,
      selectedLanguage: selectedLanguage ?? this.selectedLanguage,
    );
  }
}

class AjustesNotifier extends Notifier<AjustesState> {
  @override
  AjustesState build() {
    final languages = _getSupportedLanguages();
    final languageCode = MySharedPref.getCurrentLocal().languageCode;
    final selectedLanguage = languages.firstWhere(
      (language) => language.languageCode == languageCode,
      orElse: () => languages.first,
    );

    return AjustesState(
      languages: List.unmodifiable(languages),
      selectedLanguage: selectedLanguage,
    );
  }

  List<Language> _getSupportedLanguages() => [
    Language(name: 'Español', languageCode: 'es'),
    Language(name: 'العربية', languageCode: 'ar'),
    Language(name: 'English', languageCode: 'en'),
  ];

  Future<void> cambioModo() async {
    final currentMode = ref.read(themeModeProvider);
    await changeTheme(currentMode != ThemeMode.dark);
  }

  Future<void> changeTheme(bool isDark) async {
    final mode = isDark ? ThemeMode.dark : ThemeMode.light;
    if (ref.read(themeModeProvider) == mode) return;

    await ref.read(themeModeProvider.notifier).setMode(mode);

    if (isDark) {
      CustomSnackBar.showCustomSnackBar(
        title: 'Tema oscuro',
        message: 'Modo oscuro activado',
      );
    } else {
      CustomSnackBar.showCustomSnackBar(
        title: 'Tema claro',
        message: 'Modo brillante activado',
      );
    }
  }

  Future<void> onLanguageTilePressed(String languageCode) async {
    if (!LocalizationService.isLanguageSupported(languageCode)) return;

    await ref.read(localeProvider.notifier).changeLanguage(languageCode);

    final languages = _getSupportedLanguages();
    final selected = languages.firstWhere(
      (language) => language.languageCode == languageCode,
    );

    state = state.copyWith(
      languages: List.unmodifiable(languages),
      selectedLanguage: selected,
    );
  }

  /// Exporta una copia JSON completa compatible con Android y web.
  Future<void> backupCompleteJson(BuildContext context) async {
    try {
      final json = await AppBackupService.createBackupJson();
      final bytes = Uint8List.fromList(utf8.encode(json));
      final timestamp = DateTime.now()
          .toIso8601String()
          .replaceAll(':', '-')
          .split('.')
          .first;

      final result = await FilePicker.saveFile(
        dialogTitle: 'Guardar copia de seguridad',
        fileName: 'calendario2_backup_$timestamp.json',
        bytes: bytes,
        mimeType: 'application/json',
      );

      if (result == null) return;

      if (!context.mounted) return;
      CustomSnackBar.showCustomSnackBar(
        title: 'Copia exportada',
        message: 'La copia JSON se ha guardado correctamente.',
      );
    } catch (e) {
      if (!context.mounted) return;
      CustomSnackBar.showCustomErrorSnackBar(
        title: 'Error al crear la copia',
        message: 'No se pudo guardar la copia: $e',
        duration: const Duration(seconds: 6),
      );
    }
  }

  /// Selecciona y restaura una copia JSON completa de la aplicación.
  static String resumen(String antes, String despues) {
    Map<String, Map> filas(String json) {
      final data = jsonDecode(json)['data'];
      final rows = <String, Map>{};
      for (final entry in {
        'Turnos': data['calendar']['Cuadrante'],
        'Tipos': data['calendar']['Turnos'],
        'Notas': data['notes']['Notas'],
      }.entries) {
        for (final row in entry.value as List) {
          final group = row['cuadranteName'] ?? '';
          rows['${entry.key} $group/${row['syncKey'] ?? row['id']}'] =
              row as Map;
        }
      }
      return rows;
    }

    final left = filas(antes), right = filas(despues);
    final counts = <String, List<int>>{};
    for (final key in {...left.keys, ...right.keys}) {
      final x = left[key], y = right[key];
      if (x != null &&
          y != null &&
          x.length == y.length &&
          x.keys.every((k) => y.containsKey(k) && x[k] == y[k]))
        continue;
      final group = key.substring(0, key.lastIndexOf('/')).trim();
      (counts[group] ??= [0, 0, 0])[x == null
          ? 0
          : y == null
          ? 2
          : 1]++;
    }
    return counts.entries
        .map(
          (e) =>
              '${e.key} · ${e.value[0]} altas, ${e.value[1]} cambios, ${e.value[2]} bajas',
        )
        .join('\n');
  }

  Future<bool> _confirmCompleteJsonRestore(
    BuildContext context,
    String summary,
  ) async {
    final actionStyle = kIsWeb
        ? TextButton.styleFrom(
            foregroundColor: Theme.of(context).colorScheme.onSurface,
          )
        : null;
    final confirmed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Restaurar copia completa'),
        content: SingleChildScrollView(
          child: Text(
            'La copia sustituirá el calendario, sus tipos de turno, las notas y el tema en este dispositivo. Se conservará una copia del estado anterior. Esta operación no enviará borrados al grupo.\n\n$summary',
          ),
        ),
        actions: [
          TextButton(
            style: actionStyle,
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancelar'),
          ),
          TextButton(
            style: actionStyle,
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Continuar'),
          ),
        ],
      ),
    );

    return confirmed == true;
  }

  Future<void> restoreCompleteJson(BuildContext context) async {
    try {
      final db = (await CalendarioDB.db.database)!;
      await db.execute(
        'CREATE TABLE IF NOT EXISTS restore_undo (id INTEGER PRIMARY KEY, source TEXT NOT NULL)',
      );
      final last = await db.query('restore_undo', limit: 1);
      if (!context.mounted) return;
      final undo = last.isEmpty
          ? false
          : await showDialog<bool>(
              context: context,
              builder: (ctx) => SimpleDialog(
                title: const Text('Origen de la copia'),
                children: [
                  SimpleDialogOption(
                    onPressed: () => Navigator.pop(ctx, false),
                    child: const Text('Elegir archivo JSON'),
                  ),
                  SimpleDialogOption(
                    onPressed: () => Navigator.pop(ctx, true),
                    child: const Text(
                      'Recuperar el estado anterior a la última restauración',
                    ),
                  ),
                  SimpleDialogOption(
                    onPressed: () => Navigator.pop(ctx),
                    child: const Text('Cancelar'),
                  ),
                ],
              ),
            );
      if (undo == null) return;
      final String json;
      if (undo) {
        json = last.first['source'] as String;
      } else {
        final file = await FilePicker.pickFile(
          type: FileType.custom,
          allowedExtensions: ['json'],
        );
        if (file == null) return;
        json = utf8.decode(await file.readAsBytes());
      }
      AppBackupService.decodeAndValidateBackup(json);
      final before = await AppBackupService.createBackupJson();
      if (!context.mounted ||
          !await _confirmCompleteJsonRestore(context, resumen(before, json)))
        return;
      await SupabaseSyncService.instance.localRestore(
        () => PersistenceCoordinator.run(() async {
          final current = await AppBackupService.createBackupJson();
          if (jsonEncode(jsonDecode(current)['data']) !=
              jsonEncode(jsonDecode(before)['data']))
            throw StateError(
              'El calendario ha cambiado. Revisa la copia otra vez.',
            );
          await db.insert('restore_undo', {
            'id': 1,
            'source': current,
          }, conflictAlgorithm: ConflictAlgorithm.replace);
          try {
            await AppBackupService.restoreBackupJson(json);
          } catch (_) {
            if (last.isNotEmpty)
              await db.insert(
                'restore_undo',
                last.first,
                conflictAlgorithm: ConflictAlgorithm.replace,
              );
            rethrow;
          }
        }),
      );
      SyncEvents.instance.notify();
      await AndroidCalendar.instance.recover();
      await ref.read(notasListProvider.notifier).reload();
      // Actualizar los estados de Riverpod con los datos restaurados.
      await ref.read(cuadranteMapProvider.notifier).reload();
      await ref.read(turnoTypesProvider.notifier).reload();
      ref.invalidate(cuadranteNamesProvider);
      await ref.read(notasProvider.notifier).reload();

      if (!context.mounted) return;

      CustomSnackBar.showCustomSnackBar(
        title: 'Copia restaurada',
        message: 'Los datos se han restaurado correctamente.',
      );
    } on FormatException catch (e) {
      if (!context.mounted) return;

      CustomSnackBar.showCustomErrorSnackBar(
        title: 'Copia no válida',
        message: e.message,
        duration: const Duration(seconds: 6),
      );
    } catch (e) {
      if (!context.mounted) return;

      CustomSnackBar.showCustomErrorSnackBar(
        title: 'Error al restaurar la copia',
        message: 'No se pudo restaurar la copia: $e',
        duration: const Duration(seconds: 6),
      );
    }
  }
}

final ajustesProvider = NotifierProvider<AjustesNotifier, AjustesState>(
  AjustesNotifier.new,
);
