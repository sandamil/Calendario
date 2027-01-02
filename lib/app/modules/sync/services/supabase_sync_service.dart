import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../data/local/calendar_database.dart';
import '../../../data/model/shared_shift_type.dart';
import '../../../data/model/turno_type.dart';
import '../../../data/local/task_database.dart';
import '../../notas/services/notificaciones_service.dart';
import 'sync_events.dart';
import 'spaces.dart' show SpaceStore, restoringSpaces, pauseSpaceLinks;
import 'sync_merge_engine.dart';

class SharedCalendarInfo {
  const SharedCalendarInfo({
    required this.id,
    required this.calendarName,
    required this.ownerUid,
    required this.memberCount,
    required this.isOwner,
    this.inviteCode,
  });

  final String id;
  final String calendarName;
  final String ownerUid;
  final int memberCount;
  final bool isOwner;
  final String? inviteCode;
}

class SharedCalendarSyncResult {
  const SharedCalendarSyncResult({
    required this.updatedOnDevice,
    required this.updatedInCloud,
    required this.conflicts,
    required this.pendingChanges,
    this.details = const {},
  });

  final int updatedOnDevice;
  final int updatedInCloud;
  final List<String> conflicts;
  final int pendingChanges;
  final Map<String, String> details;
}

class SupabaseSyncService {
  SupabaseSyncService._();

  static final SupabaseSyncService instance = SupabaseSyncService._();

  static const _savedCalendarIdKey = 'supabase_shared_calendar_id';
  static const _savedCalendarNameKey = 'supabase_shared_calendar_name';
  static const _savedOwnerIdKey = 'supabase_shared_calendar_owner';
  static const _savedRoleKey = 'supabase_shared_calendar_role';
  static const _savedMemberCountKey = 'supabase_shared_calendar_members';
  static const _cursorPrefix = 'supabase_sync_cursor_v1_';
  static const _codeAlphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';

  SupabaseClient get _client => Supabase.instance.client;
  User? get currentUser => _client.auth.currentUser;
  Stream<User?> get authStateChanges =>
      _client.auth.onAuthStateChange.map((state) => state.session?.user);

  RealtimeChannel? _channel;
  String? _activeCalendarId;
  bool _pulling = false;
  StreamSubscription<void>? _localChangesSubscription;
  Timer? _localSyncDebounce;
  Future<SharedCalendarSyncResult>? _activeSync;

  Future<bool> register(String email, String password) async {
    final response = await _client.auth.signUp(
      email: email.trim(),
      password: password,
    );
    return response.session != null;
  }

  Future<void> signIn(String email, String password) async {
    await _client.auth.signInWithPassword(
      email: email.trim(),
      password: password,
    );
  }

  static const _account = 'calendar_cached_uid';
  bool _restoring = false;
  Future<void> localRestore(Future<void> Function() restore) async {
    if (_activeSync != null || _pulling || _restoring) {
      throw StateError('Espera a que termine la sincronización.');
    }
    _restoring = true;
    restoringSpaces = true;
    final linked = _activeCalendarId != null;
    try {
      await _stopLocalChangeListener();
      await _stopRealtime();
      await pauseSpaceLinks();
      await restore();
    } finally {
      restoringSpaces = false;
      _restoring = false;
      if (linked) unawaited(startIfLinked().catchError((Object e) {}));
    }
  }

  String _selection(String group) => 'shared_notes_${_requireUser().id}_$group';
  Future<Set<String>> selectedNotes(String id) async =>
      ((await SharedPreferences.getInstance()).getStringList(_selection(id)) ??
              const <String>[])
          .toSet();
  Future<void> selectNotes(String id, Set<String> keys) async {
    final old = await selectedNotes(id);
    final prefs = await SharedPreferences.getInstance();
    if (!await prefs.setStringList(_selection(id), keys.toList())) {
      throw StateError('No se pudo guardar la selección');
    }
    await NotasDB.instance.queueSelected(keys.difference(old));
  }

  Future<void> signOut() async {
    if (_activeSync != null || _pulling) {
      throw StateError('Espera a que termine la sincronización.');
    }
    final prefs = await SharedPreferences.getInstance();
    if (currentUser != null) {
      final store = SpaceStore(currentUser!.id, prefs);
      if (store.sending) throw StateError('Hay cambios en curso.');
      await store.clearCache();
    }
    for (final key in [
      _account,
      _savedCalendarIdKey,
      _savedCalendarNameKey,
      _savedOwnerIdKey,
      _savedRoleKey,
      _savedMemberCountKey,
    ]) {
      await prefs.remove(key);
    }
    await _stopRealtime();
    await _stopLocalChangeListener();
    await _client.auth.signOut();
  }

  Future<SharedCalendarInfo> createSharedCalendar(
    String calendarName, {
    Set<String> notes = const {},
  }) async {
    final user = _requireUser();
    if (await currentGroup() != null) {
      throw StateError(
        'Ya tienes un calendario compartido vinculado. Desvincúlalo antes de crear otro.',
      );
    }
    final name = calendarName.trim();
    if (name.isEmpty) {
      throw ArgumentError('Selecciona un cuadrante para compartir.');
    }

    final code = _newInviteCode();
    final codeHash = _hash(code);
    final id = await _client.rpc(
      'create_shared_calendar',
      params: {'p_calendar_name': name, 'p_invite_code_hash': codeHash},
    ) as String;

    await _saveGroup(
      id,
      name,
      ownerUid: user.id,
      isOwner: true,
      memberCount: 1,
    );
    await CalendarioDB.db.queueAllForSync(calendarName: name);
    await selectNotes(id, notes);
    await _startRealtime(id, calendarName: name);
    _ensureLocalChangeListener();
    return SharedCalendarInfo(
      id: id,
      calendarName: name,
      ownerUid: user.id,
      memberCount: 1,
      isOwner: true,
      inviteCode: code,
    );
  }

  Future<SharedCalendarInfo> joinSharedCalendar(
    String rawCode, {
    Set<String> notes = const {},
  }) async {
    _requireUser();
    if (await currentGroup() != null) {
      throw StateError(
        'Ya tienes un calendario compartido vinculado. Desvincúlalo antes de unirte a otro.',
      );
    }
    final code = rawCode.trim().toUpperCase().replaceAll(
      RegExp(r'[^A-Z0-9]'),
      '',
    );
    if (code.length != 12) {
      throw const FormatException('El código debe tener 12 caracteres.');
    }

    final id = await _client.rpc(
      'join_shared_calendar',
      params: {'p_invite_code_hash': _hash(code)},
    ) as String;
    final group = await _loadGroup(id);
    await _saveGroup(
      id,
      group.calendarName,
      ownerUid: group.ownerUid,
      isOwner: group.isOwner,
      memberCount: group.memberCount,
    );
    await CalendarioDB.db.queueAllForSync(calendarName: group.calendarName);
    await selectNotes(id, notes);
    await _startRealtime(id, calendarName: group.calendarName);
    _ensureLocalChangeListener();
    return group.copyWith(inviteCode: null);
  }

  Future<SharedCalendarInfo?> currentGroup() async {
    final user = currentUser;
    if (user == null) return null;
    final prefs = await SharedPreferences.getInstance();
    String? id = prefs.getString(_account) == user.id
        ? prefs.getString(_savedCalendarIdKey)
        : null;
    if (id == null || id.isEmpty) {
      final membership = await _client
          .from('shared_calendar_members')
          .select('calendar_id')
          .eq('user_id', user.id)
          .maybeSingle();
      id = membership?['calendar_id']?.toString();
      if (id == null || id.isEmpty) return null;
    }
    try {
      final group = await _loadGroup(id);
      await _saveGroup(
        group.id,
        group.calendarName,
        ownerUid: group.ownerUid,
        isOwner: group.isOwner,
        memberCount: group.memberCount,
      );
      return group;
    } on StateError {
      await prefs.remove(_savedCalendarIdKey);
      await prefs.remove(_savedCalendarNameKey);
      await prefs.remove(_savedOwnerIdKey);
      await prefs.remove(_savedRoleKey);
      await prefs.remove(_savedMemberCountKey);
      await _stopRealtime();
      return null;
    } on PostgrestException catch (error) {
      if (error.code == 'PGRST116' || error.code == '42501') {
        await prefs.remove(_savedCalendarIdKey);
        await prefs.remove(_savedCalendarNameKey);
        await prefs.remove(_savedOwnerIdKey);
        await prefs.remove(_savedRoleKey);
        await prefs.remove(_savedMemberCountKey);
        await _stopRealtime();
        return null;
      }
      rethrow;
    }
  }

  Future<SharedCalendarInfo> _loadGroup(String id) async {
    final user = _requireUser();
    final membership = await _client
        .from('shared_calendar_members')
        .select('role')
        .eq('calendar_id', id)
        .eq('user_id', user.id)
        .maybeSingle();
    if (membership == null) {
      throw StateError('Tu cuenta ya no pertenece a este calendario.');
    }
    final calendar = await _client
        .from('shared_calendars')
        .select('id, owner_id, calendar_name')
        .eq('id', id)
        .single();
    final members = await _client
        .from('shared_calendar_members')
        .count(CountOption.exact)
        .eq('calendar_id', id);
    return SharedCalendarInfo(
      id: id,
      calendarName: calendar['calendar_name'] as String,
      ownerUid: calendar['owner_id'] as String,
      memberCount: members,
      isOwner: membership['role'] == 'owner',
    );
  }

  Future<String> regenerateInviteCode() async {
    final group = await currentGroup();
    if (group == null || !group.isOwner) {
      throw StateError('Solo el propietario puede generar un nuevo código.');
    }
    final code = _newInviteCode();
    await _client.rpc(
      'rotate_shared_calendar_invite',
      params: {'p_calendar_id': group.id, 'p_invite_code_hash': _hash(code)},
    );
    return code;
  }

  Future<void> leaveGroup() async {
    final group = await currentGroup();
    if (group == null) return;
    await _client.rpc(
      'leave_shared_calendar',
      params: {'p_calendar_id': group.id},
    );
    await _stopRealtime();
    await _stopLocalChangeListener();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_savedCalendarIdKey);
    await prefs.remove(_savedCalendarNameKey);
    await prefs.remove(_savedOwnerIdKey);
    await prefs.remove(_savedRoleKey);
    await prefs.remove(_savedMemberCountKey);
  }

  Future<SharedCalendarSyncResult> sync({
    bool forcePull = false,
    Map<String, SyncConflictResolution> choices = const {},
  }) async {
    if (_restoring) throw StateError('Restauración en curso.');
    final requestedBy = _requireUser().id;
    while (_activeSync != null) {
      try {
        await _activeSync;
      } catch (_) {
        /* retry this request independently */
      }
    }
    if (_restoring || _requireUser().id != requestedBy) {
      throw StateError('Sesión cambiada');
    }
    final operation = _performSync(forcePull: forcePull, choices: choices);
    _activeSync = operation;
    try {
      return await operation;
    } finally {
      _activeSync = null;
    }
  }

  Future<SharedCalendarSyncResult> _performSync({
    bool forcePull = false,
    Map<String, SyncConflictResolution> choices = const {},
  }) async {
    _requireUser();
    final group = await _cachedGroup();
    if (group == null) {
      throw StateError('No hay un calendario compartido vinculado.');
    }
    await _startRealtime(group.id, calendarName: group.calendarName);

    var cloudWrites = 0;
    var deviceUpdates = 0;
    final conflicts = <String>[];
    final details = <String, String>{};
    final account = _requireUser().id;
    void check() {
      if (currentUser?.id != account || _activeCalendarId != group.id) {
        throw StateError('Sesión cambiada');
      }
    }

    String describe(
      String label,
      Map<String, Object?>? local,
      Map<String, dynamic>? remote,
      Map<String, Object?> change,
    ) {
      final id = jsonEncode([
        group.id,
        label,
        change['sync_key'],
        change['token'],
        change['id'],
        remote?['revision'],
      ]);
      String summary(Map<String, Object?>? r) {
        if (r == null || r['is_deleted'] == true) return 'Eliminado';
        return [
          r['title'],
          r['datetime'] ?? r['shift_date'] ?? r['note_date'],
          r['description'] ?? r['content'] ?? r['notes'],
          r['startHour'] ?? r['start_hour'],
          r['endHour'] ?? r['end_hour'],
          r['site'],
        ].whereType<String>().where((s) => s.isNotEmpty).join(' · ');
      }

      details[id] =
          '$label · ${group.calendarName}\nEn este dispositivo · ${summary(local)}\nCompartido · ${summary(remote)}';
      return id;
    }

    final shiftChanges = await CalendarioDB.db.pendingSyncChanges();
    final selected = await selectedNotes(group.id);
    bool included(Map<String, Object?> c) => selected.contains(c['sync_key']);
    final noteChanges = (await NotasDB.instance.pendingSyncChanges()).where(
      included,
    );
    final acknowledgedShifts = <Map<String, Object?>>[];
    final acknowledgedNotes = <Map<String, Object?>>[];

    for (final change in shiftChanges) {
      check();
      final key = change['sync_key']?.toString();
      if (key == null) continue;
      if (change['scope'] != null && change['scope'] != group.calendarName) {
        continue;
      }
      final local = await CalendarioDB.db.shiftBySyncKey(key);
      if (local != null &&
          local['cuadranteName']?.toString() != group.calendarName) {
        continue;
      }
      if (local == null && change['operation'] != 'delete') continue;
      final isDelete = change['operation'] == 'delete';
      final expectedRevision =
          ((local?['syncRevision'] ?? change['base_revision']) as num?)
              ?.toInt() ??
          0;
      final params = <String, dynamic>{
        'p_calendar_id': group.id,
        'p_sync_key': key,
        'p_expected_revision': expectedRevision,
      };
      if (!isDelete && local != null) {
        params.addAll({
          'p_shift_date': local['datetime'],
          'p_title': local['title'],
          'p_description': local['description'],
          'p_start_hour': local['startHour'],
          'p_end_hour': local['endHour'],
          'p_color': local['color'],
        });
      }

      try {
        final rawRevision = await _client.rpc(
          isDelete
              ? 'tombstone_shared_calendar_shift'
              : 'save_shared_calendar_shift',
          params: params,
        );
        final revision = (rawRevision as num?)?.toInt();
        check();
        if (!isDelete && revision == null) {
          throw StateError('Falta confirmación del servidor');
        }
        if (!isDelete && revision != null) {
          await CalendarioDB.db.setSyncRevision(key, revision);
        }
        if (revision != null) cloudWrites++;
        acknowledgedShifts.add(change);
      } on PostgrestException catch (error) {
        if (error.code != '40001') rethrow;
        final remote = await _client
            .from('shared_calendar_shifts')
            .select()
            .eq('calendar_id', group.id)
            .eq('sync_key', key)
            .maybeSingle();
        if (isDelete && remote?['is_deleted'] == true) {
          acknowledgedShifts.add(change);
          continue;
        }
        check();
        final id = describe('Turno', local, remote, change);
        final resolution = choices[id] ?? SyncConflictResolution.none;
        if (remote != null &&
            ((local != null && _sameShiftFields(local, remote)) ||
                resolution == SyncConflictResolution.useSharedCopy)) {
          final applied = await CalendarioDB.db.applyRemoteShift(
            remote,
            calendarName: group.calendarName,
            resolving: change,
          );
          if (applied) {
            deviceUpdates++;
            SyncEvents.instance.notify();
          } else {
            conflicts.add(id);
          }
          continue;
        }
        if (resolution != SyncConflictResolution.keepThisDevice) {
          conflicts.add(id);
          continue;
        }
        final remoteRevision = (remote?['revision'] as num?)?.toInt() ?? 0;
        params['p_expected_revision'] = remoteRevision;
        final rawRevision = await _client.rpc(
          isDelete
              ? 'tombstone_shared_calendar_shift'
              : 'save_shared_calendar_shift',
          params: params,
        );
        final revision = (rawRevision as num?)?.toInt();
        check();
        if (!isDelete && revision == null) {
          throw StateError('Falta confirmación del servidor');
        }
        if (!isDelete && revision != null) {
          await CalendarioDB.db.setSyncRevision(key, revision);
        }
        if (revision != null) cloudWrites++;
        acknowledgedShifts.add(change);
      }
    }

    for (final change in noteChanges) {
      check();
      final key = change['sync_key']?.toString();
      if (key == null) continue;
      final local = await NotasDB.instance.noteBySyncKey(key);
      if (local == null && change['operation'] != 'delete') continue;
      final isDelete = change['operation'] == 'delete';
      final expectedRevision =
          ((local?['syncRevision'] ?? change['base_revision']) as num?)
              ?.toInt() ??
          0;
      final params = <String, dynamic>{
        'p_calendar_id': group.id,
        'p_sync_key': key,
        'p_expected_revision': expectedRevision,
      };
      if (!isDelete && local != null) {
        final start = (local['startTimeMilliseconds'] as num?)?.toInt();
        final noteDate = start == null
            ? null
            : DateTime.fromMillisecondsSinceEpoch(start)
                  .toIso8601String()
                  .substring(0, 10);
        params.addAll({
          'p_note_date': noteDate,
          'p_title': local['title'],
          'p_content': local['notes'] ?? '',
          'p_site': local['site'],
          'p_start_time_ms': local['startTimeMilliseconds'],
          'p_end_time_ms': local['endTimeMilliseconds'],
          'p_is_important': local['isImportant'] == 1,
          'p_notification_mode': local['notificationMode'] == 'alarma'
              ? 'alarma'
              : 'notificacion',
        });
      }

      try {
        final rawRevision = await _client.rpc(
          isDelete
              ? 'tombstone_shared_calendar_note'
              : 'save_shared_calendar_note',
          params: params,
        );
        final revision = (rawRevision as num?)?.toInt();
        check();
        if (!isDelete && revision == null) {
          throw StateError('Falta confirmación del servidor');
        }
        if (!isDelete && revision != null) {
          await NotasDB.instance.setSyncRevision(key, revision);
        }
        if (revision != null) cloudWrites++;
        acknowledgedNotes.add(change);
      } on PostgrestException catch (error) {
        if (error.code != '40001') rethrow;
        final remote = await _client
            .from('shared_calendar_notes')
            .select()
            .eq('calendar_id', group.id)
            .eq('sync_key', key)
            .maybeSingle();
        if (isDelete && remote?['is_deleted'] == true) {
          acknowledgedNotes.add(change);
          continue;
        }
        check();
        final id = describe('Nota', local, remote, change);
        final resolution = choices[id] ?? SyncConflictResolution.none;
        if (remote != null &&
            ((local != null && _sameNoteFields(local, remote)) ||
                resolution == SyncConflictResolution.useSharedCopy)) {
          final applied = await _applyRemoteNoteLocally(
            remote,
            resolving: change,
          );
          if (applied) {
            deviceUpdates++;
            SyncEvents.instance.notify();
          } else {
            conflicts.add(id);
          }
          continue;
        }
        if (resolution != SyncConflictResolution.keepThisDevice) {
          conflicts.add(id);
          continue;
        }
        final remoteRevision = (remote?['revision'] as num?)?.toInt() ?? 0;
        params['p_expected_revision'] = remoteRevision;
        final rawRevision = await _client.rpc(
          isDelete
              ? 'tombstone_shared_calendar_note'
              : 'save_shared_calendar_note',
          params: params,
        );
        final revision = (rawRevision as num?)?.toInt();
        check();
        if (!isDelete && revision == null) {
          throw StateError('Falta confirmación del servidor');
        }
        if (!isDelete && revision != null) {
          await NotasDB.instance.setSyncRevision(key, revision);
        }
        if (revision != null) cloudWrites++;
        acknowledgedNotes.add(change);
      }
    }

    check();
    await CalendarioDB.db.acknowledgeSyncChanges(acknowledgedShifts);
    await NotasDB.instance.acknowledgeSyncChanges(acknowledgedNotes);

    final prefs = await SharedPreferences.getInstance();
    final uid = _requireUser().id;
    final cursorKey = '$_cursorPrefix${uid}_${group.id}';
    final cursor = prefs.getString(cursorKey);
    final shouldPull = conflicts.isEmpty && (forcePull || cursor == null);
    if (shouldPull) {
      final pulled = await _pullChanges(
        group.id,
        group.calendarName,
        cursorKey,
        cursor,
        group.isOwner ? null : uid,
      );
      deviceUpdates += pulled;
    }

    final remainingShifts = await CalendarioDB.db.pendingSyncChanges();
    final remainingNotes = await NotasDB.instance.pendingSyncChanges();
    return SharedCalendarSyncResult(
      updatedOnDevice: deviceUpdates,
      updatedInCloud: cloudWrites,
      conflicts: List.unmodifiable(conflicts),
      details: details,
      pendingChanges:
          remainingShifts
              .where(
                (r) => r["scope"] == null || r["scope"] == group.calendarName,
              )
              .length +
          remainingNotes.where(included).length,
    );
  }

  Future<int> _pullChanges(
    String calendarId,
    String calendarName,
    String cursorKey,
    String? cursor,
    String? invitedUid,
  ) async {
    final account = _requireUser().id;
    while (_pulling) {
      await Future<void>.delayed(const Duration(milliseconds: 80));
    }
    void check() {
      if (_restoring ||
          account != currentUser?.id ||
          _activeCalendarId != calendarId) {
        throw StateError('Sesión cambiada');
      }
    }

    check();
    bool deferred = false;
    _pulling = true;
    try {
      final serverTime = await _client.rpc('get_sync_server_time');
      final upperBound = DateTime.parse(serverTime.toString())
          .toUtc()
          .toIso8601String();

      Future<List<Map<String, dynamic>>> pages(String table) async {
        final rows = <Map<String, dynamic>>[];
        while (true) {
          var q = _client
              .from(table)
              .select()
              .eq('calendar_id', calendarId)
              .lte('updated_at', upperBound);
          if (cursor != null) q = q.gt('updated_at', cursor);
          if (rows.isNotEmpty) {
            q = q.gt('sync_key', rows.last['sync_key'] as String);
          }
          final page = await q.order('sync_key').limit(250);
          if (page.isEmpty) break;
          rows.addAll(page);
        }
        return rows;
      }

      final shifts = await pages('shared_calendar_shifts');
      final notes = await pages('shared_calendar_notes');
      var updated = 0;
      final types = <String, TurnoType>{};
      for (final row in shifts) {
        check();
        final key = row['sync_key']?.toString();
        if (key != null && await CalendarioDB.db.hasPendingSyncChange(key)) {
          deferred = true;
          continue;
        }
        final applied = await CalendarioDB.db.applyRemoteShift(
          row,
          calendarName: calendarName,
        );
        if (!applied) deferred = true;
        if (applied) {
          updated++;
          if (invitedUid != null) {
            final type = receivedType(row, null);
            if (type != null) {
              types.putIfAbsent(
                bindingKey(invitedUid, calendarId, type),
                () => type,
              );
            }
          }
        }
      }
      if (types.isNotEmpty) {
        await CalendarioDB.db.ensureSharedTypes(
          types,
          stillActive: () => currentUser?.id == invitedUid,
        );
      }
      for (final row in notes) {
        check();
        final key = row['sync_key']?.toString();
        if (key != null && await NotasDB.instance.hasPendingSyncChange(key)) {
          deferred = true;
          continue;
        }
        final applied = await _applyRemoteNoteLocally(row);
        if (applied) {
          updated++;
        } else {
          deferred = true;
        }
      }

      check();
      final safeCursor = DateTime.parse(upperBound)
          .subtract(const Duration(seconds: 2))
          .toUtc()
          .toIso8601String();
      if (!deferred) {
        await (await SharedPreferences.getInstance()).setString(
          cursorKey,
          safeCursor,
        );
      }
      if (updated > 0) SyncEvents.instance.notify();
      return updated;
    } finally {
      _pulling = false;
    }
  }

  Future<void> startIfLinked() async {
    if (currentUser == null) return;
    final group = await currentGroup();
    if (group != null) {
      _ensureLocalChangeListener();
      await _startRealtime(group.id, calendarName: group.calendarName);
    }
  }

  void _ensureLocalChangeListener() {
    if (_localChangesSubscription != null) return;
    _localChangesSubscription = SyncEvents.instance.localChanges.listen((_) {
      _localSyncDebounce?.cancel();
      _localSyncDebounce = Timer(const Duration(milliseconds: 650), () {
        unawaited(_uploadPendingLocalChanges());
      });
    });
  }

  Future<void> _uploadPendingLocalChanges() async {
    if (currentUser == null || await _cachedGroup() == null) return;
    try {
      await sync();
    } catch (error) {
      // The durable SQLite outbox is retained; reconnect or manual sync retries it.
      if (kDebugMode) {
        debugPrint('[SYNC] Envío pendiente: ${error.runtimeType}');
      }
    }
  }

  Future<void> _stopLocalChangeListener() async {
    _localSyncDebounce?.cancel();
    _localSyncDebounce = null;
    await _localChangesSubscription?.cancel();
    _localChangesSubscription = null;
  }

  Future<void> _startRealtime(
    String calendarId, {
    required String calendarName,
  }) async {
    if (_activeCalendarId == calendarId && _channel != null) return;
    await _stopRealtime();
    _activeCalendarId = calendarId;
    final prefs = await SharedPreferences.getInstance();
    final uid = _requireUser().id;
    final invitedUid =
        prefs.getString(_account) == uid &&
            prefs.getString(_savedCalendarIdKey) == calendarId &&
            prefs.getString(_savedRoleKey) == 'member'
        ? uid
        : null;
    final cursorKey = '$_cursorPrefix${uid}_$calendarId';
    _channel = _client
        .channel('calendar-sync-$calendarId')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'shared_calendar_shifts',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'calendar_id',
            value: calendarId,
          ),
          callback: (payload) {
            final row = payload.newRecord;
            if (!_restoring &&
                _activeCalendarId == calendarId &&
                row.isNotEmpty) {
              unawaited(
                _handleRealtimeShift(row, calendarName, calendarId, invitedUid),
              );
            }
          },
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'shared_calendar_notes',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'calendar_id',
            value: calendarId,
          ),
          callback: (payload) {
            final row = payload.newRecord;
            if (!_restoring &&
                _activeCalendarId == calendarId &&
                row.isNotEmpty) {
              unawaited(_handleRealtimeNote(row));
            }
          },
        )
        .subscribe((status, [error]) {
          if (status == RealtimeSubscribeStatus.subscribed) {
            final cursor = prefs.getString(cursorKey);
            unawaited(() async {
              try {
                await _pullChanges(
                  calendarId,
                  calendarName,
                  cursorKey,
                  cursor,
                  invitedUid,
                );
                await sync();
              } catch (error) {
                // Local outbox is durable; next reconnect or manual sync retries.
                if (kDebugMode) {
                  debugPrint(
                    '[SYNC] Reanudación pendiente: ${error.runtimeType}',
                  );
                }
              }
            }());
          }
        });
  }

  Future<void> _handleRealtimeShift(
    Map<String, dynamic> row,
    String calendarName,
    String calendarId,
    String? invitedUid,
  ) async {
    final key = row['sync_key']?.toString();
    if (key == null || key.isEmpty) return;
    if (await CalendarioDB.db.hasPendingSyncChange(key)) {
      await _uploadPendingLocalChanges();
      return;
    }
    final applied = await CalendarioDB.db.applyRemoteShift(
      row,
      calendarName: calendarName,
    );
    if (!applied) {
      await _uploadPendingLocalChanges();
      return;
    }
    SyncEvents.instance.notify();
    final type = receivedType(row, null);
    if (type != null && invitedUid != null && currentUser?.id == invitedUid) {
      try {
        await CalendarioDB.db.ensureSharedTypes(
          {bindingKey(invitedUid, calendarId, type): type},
          stillActive: () =>
              currentUser?.id == invitedUid && _activeCalendarId == calendarId,
        );
      } catch (_) {
        debugPrint(
          'Se reintentará cargar el catálogo de turnos al abrir el calendario.',
        );
      }
    }
  }

  Future<void> _handleRealtimeNote(Map<String, dynamic> row) async {
    final key = row['sync_key']?.toString();
    if (key == null || key.isEmpty) return;
    if (await NotasDB.instance.hasPendingSyncChange(key)) {
      await _uploadPendingLocalChanges();
      return;
    }
    final applied = await _applyRemoteNoteLocally(row);
    if (!applied) {
      await _uploadPendingLocalChanges();
      return;
    }
    SyncEvents.instance.notify();
  }

  Future<bool> _applyRemoteNoteLocally(
    Map<String, dynamic> row, {
    Map<String, Object?>? resolving,
  }) async {
    final key = row['sync_key']?.toString();
    if (key == null || key.isEmpty) return false;

    final previous = await NotasDB.instance.noteBySyncKey(key);
    final applied = await NotasDB.instance.applyRemoteNote(
      row,
      resolving: resolving,
    );
    if (!applied || previous == null) return applied;

    final alarmId =
        (previous['idAlarma'] as num?)?.toInt() ??
        (previous['id'] as num?)?.toInt();
    if (alarmId == null) return true;

    try {
      if (row['is_deleted'] == true) {
        await NotificacionesService.instance.cancelar(alarmId);
      } else if (previous['isAlarmaCreated'] == 1) {
        final alarmTimestamp = (previous['alarmaTimestamp'] as num?)?.toInt();
        if (alarmTimestamp != null) {
          await NotificacionesService.instance.programarNota(
            recurrence: previous["recurrence"]?.toString() ?? "",
            id: alarmId,
            titulo: 'Nota: ${row['title'] ?? ''}',
            mensaje: row['content']?.toString() ?? '',
            fechaRecordatorio: DateTime.fromMillisecondsSinceEpoch(
              alarmTimestamp,
            ),
            modoAviso: row['notification_mode'] == 'alarma'
                ? 'alarma'
                : 'notificacion',
          );
        }
      }
    } catch (error) {
      // A notification failure must not roll back the already-saved note.
      if (kDebugMode) debugPrint('[SYNC] Alarma local: ${error.runtimeType}');
    }
    return true;
  }

  bool _sameShiftFields(
    Map<String, Object?> local,
    Map<String, dynamic> remote,
  ) {
    return local['datetime']?.toString() == remote['shift_date']?.toString() &&
        local['title'] == remote['title'] &&
        local['description'] == remote['description'] &&
        local['startHour'] == remote['start_hour'] &&
        local['endHour'] == remote['end_hour'] &&
        local['color'] == remote['color'] &&
        remote['is_deleted'] != true;
  }

  bool _sameNoteFields(
    Map<String, Object?> local,
    Map<String, dynamic> remote,
  ) {
    return local['title'] == remote['title'] &&
        local['site'] == remote['site'] &&
        (local['notes'] ?? '') == (remote['content'] ?? '') &&
        (local['startTimeMilliseconds'] as num?)?.toInt() ==
            (remote['start_time_ms'] as num?)?.toInt() &&
        (local['endTimeMilliseconds'] as num?)?.toInt() ==
            (remote['end_time_ms'] as num?)?.toInt() &&
        (local['isImportant'] == 1) == (remote['is_important'] == true) &&
        local['notificationMode'] == remote['notification_mode'] &&
        remote['is_deleted'] != true;
  }

  Future<void> _stopRealtime() async {
    final channel = _channel;
    _channel = null;
    _activeCalendarId = null;
    if (channel != null) {
      await _client.removeChannel(channel);
    }
  }

  Future<void> _saveGroup(
    String id,
    String name, {
    required String ownerUid,
    required bool isOwner,
    required int memberCount,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_account, _requireUser().id);
    await prefs.setString(_savedCalendarIdKey, id);
    await prefs.setString(_savedCalendarNameKey, name);
    await prefs.setString(_savedOwnerIdKey, ownerUid);
    await prefs.setString(_savedRoleKey, isOwner ? 'owner' : 'member');
    await prefs.setInt(_savedMemberCountKey, memberCount);
  }

  Future<SharedCalendarInfo?> _cachedGroup() async {
    final user = currentUser;
    if (user == null) return null;
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getString(_account) != user.id) return null;
    final id = prefs.getString(_savedCalendarIdKey);
    final name = prefs.getString(_savedCalendarNameKey);
    final owner = prefs.getString(_savedOwnerIdKey);
    final role = prefs.getString(_savedRoleKey);
    if (id == null || name == null || owner == null || role == null) {
      return null;
    }
    return SharedCalendarInfo(
      id: id,
      calendarName: name,
      ownerUid: owner,
      memberCount: prefs.getInt(_savedMemberCountKey) ?? 1,
      isOwner: role == 'owner',
    );
  }

  User _requireUser() {
    final user = currentUser;
    if (user == null) {
      throw StateError('Inicia sesión para sincronizar.');
    }
    return user;
  }

  String _newInviteCode() {
    final random = Random.secure();
    return List.generate(
      12,
      (_) => _codeAlphabet[random.nextInt(_codeAlphabet.length)],
    ).join();
  }

  String _hash(String value) => sha256.convert(utf8.encode(value)).toString();
}

extension on SharedCalendarInfo {
  SharedCalendarInfo copyWith({String? inviteCode}) => SharedCalendarInfo(
    id: id,
    calendarName: calendarName,
    ownerUid: ownerUid,
    memberCount: memberCount,
    isOwner: isOwner,
    inviteCode: inviteCode,
  );
}
