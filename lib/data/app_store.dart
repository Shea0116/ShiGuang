import 'dart:async';
import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../models/app_models.dart';
import '../services/api_client.dart';
import 'app_database.dart';

enum SyncState { offline, syncing, synced, error }

class AppStore extends ChangeNotifier {
  AppStore._({
    required this._database,
    required this.notes,
    required this.events,
    required this.username,
    this._apiClient,
  });

  static const _legacyNotesKey = 'moment_notes_v1';
  static const _legacyEventsKey = 'moment_events_v1';
  static const _ownerKey = 'owner_user_id';
  static const _cursorKey = 'sync_cursor';
  static const _legacyMigratedKey = 'legacy_migrated';
  static const _uuid = Uuid();

  final AppDatabase _database;
  final ApiClient? _apiClient;
  final String username;
  final List<NoteItem> notes;
  final List<MomentEvent> events;

  bool _isSyncing = false;
  DateTime? lastSyncedAt;
  String? syncError;

  SyncState get syncState {
    if (_isSyncing) return SyncState.syncing;
    if (syncError != null) return SyncState.error;
    if (lastSyncedAt != null) return SyncState.synced;
    return SyncState.offline;
  }

  static Future<AppStore> load({
    AppDatabase? database,
    ApiClient? apiClient,
    String userId = 'local',
    String username = '本地用户',
    bool seedIfEmpty = true,
  }) async {
    final db = database ?? AppDatabase();
    await _prepareOwner(db, userId);
    await _migrateLegacyData(db);

    var noteRows = await db.select(db.localNotes).get();
    var eventRows = await db.select(db.localEvents).get();
    if (seedIfEmpty && noteRows.isEmpty && eventRows.isEmpty) {
      await _seedStarterData(db);
      noteRows = await db.select(db.localNotes).get();
      eventRows = await db.select(db.localEvents).get();
    }

    final store = AppStore._(
      database: db,
      apiClient: apiClient,
      username: username,
      notes: noteRows.map(_noteFromRow).toList(),
      events: eventRows.map(_eventFromRow).toList(),
    );
    if (apiClient != null) unawaited(store.sync());
    return store;
  }

  static Future<void> _prepareOwner(AppDatabase db, String userId) async {
    final owner = await _metadata(db, _ownerKey);
    if (owner != null && owner != userId) {
      await db.transaction(() async {
        await db.delete(db.localNotes).go();
        await db.delete(db.localEvents).go();
        await db.delete(db.pendingOperations).go();
        await db.delete(db.syncMetadata).go();
        await _setMetadata(db, _legacyMigratedKey, 'true');
      });
    }
    await _setMetadata(db, _ownerKey, userId);
  }

  static Future<void> _migrateLegacyData(AppDatabase db) async {
    if (await _metadata(db, _legacyMigratedKey) == 'true') return;
    final preferences = await SharedPreferences.getInstance();
    final notesString = preferences.getString(_legacyNotesKey);
    final eventsString = preferences.getString(_legacyEventsKey);
    await db.transaction(() async {
      if (notesString != null) {
        final decoded = jsonDecode(notesString) as List<Object?>;
        for (final value in decoded) {
          final legacy = NoteItem.fromJson(value! as Map<String, Object?>);
          final note = legacy.copyWith(version: 0);
          final id = _uuid.v4();
          await db
              .into(db.localNotes)
              .insert(
                _noteCompanion(note, id: id),
                mode: InsertMode.insertOrReplace,
              );
          await _queue(
            db,
            entityType: 'note',
            entityId: id,
            action: 'upsert',
            baseVersion: 0,
            payload: _notePayload(note),
          );
        }
      }
      if (eventsString != null) {
        final decoded = jsonDecode(eventsString) as List<Object?>;
        for (final value in decoded) {
          final legacy = MomentEvent.fromJson(value! as Map<String, Object?>);
          final event = legacy.copyWith(version: 0);
          final id = _uuid.v4();
          await db
              .into(db.localEvents)
              .insert(
                _eventCompanion(event, id: id),
                mode: InsertMode.insertOrReplace,
              );
          await _queue(
            db,
            entityType: 'event',
            entityId: id,
            action: 'upsert',
            baseVersion: 0,
            payload: _eventPayload(event),
          );
        }
      }
      await _setMetadata(db, _legacyMigratedKey, 'true');
    });
  }

  static Future<void> _seedStarterData(AppDatabase db) async {
    final now = DateTime.now();
    final starters = [
      NoteItem(
        id: _uuid.v4(),
        title: '欢迎来到「拾光」',
        content: '把散落的想法、惦记的日子，都好好收进这里。点击右下角按钮开始记录吧。',
        updatedAt: now,
        color: NoteColor.butter,
        isPinned: true,
      ),
      NoteItem(
        id: _uuid.v4(),
        title: '周末小计划',
        content: '买一束花\n整理书架\n去河边散步',
        updatedAt: now.subtract(const Duration(hours: 3)),
        color: NoteColor.mint,
      ),
    ];
    for (final note in starters) {
      await db.into(db.localNotes).insert(_noteCompanion(note));
    }
    final event = MomentEvent(
      id: _uuid.v4(),
      title: '夏日旅行',
      date: DateTime(now.year, now.month, now.day + 18, 9),
      kind: EventKind.countdown,
      icon: '🌊',
      description: '去看海，也去看更大的世界',
      updatedAt: now,
    );
    await db.into(db.localEvents).insert(_eventCompanion(event));
  }

  Future<void> saveNote(NoteItem note) async {
    final index = notes.indexWhere((item) => item.id == note.id);
    final existing = index == -1 ? null : notes[index];
    final saved = note.copyWith(version: existing?.version ?? note.version);
    await _database.transaction(() async {
      await _database
          .into(_database.localNotes)
          .insert(_noteCompanion(saved), mode: InsertMode.insertOrReplace);
      await _queue(
        _database,
        entityType: 'note',
        entityId: saved.id,
        action: 'upsert',
        baseVersion: saved.version,
        payload: _notePayload(saved),
      );
    });
    if (index == -1) {
      notes.insert(0, saved);
    } else {
      notes[index] = saved;
    }
    notifyListeners();
    unawaited(sync());
  }

  Future<void> togglePin(NoteItem note) {
    return saveNote(
      note.copyWith(isPinned: !note.isPinned, updatedAt: DateTime.now()),
    );
  }

  Future<void> deleteNote(String id) async {
    final note = notes.cast<NoteItem?>().firstWhere(
      (item) => item?.id == id,
      orElse: () => null,
    );
    if (note == null) return;
    await _database.transaction(() async {
      await (_database.delete(
        _database.localNotes,
      )..where((row) => row.id.equals(id))).go();
      await _queue(
        _database,
        entityType: 'note',
        entityId: id,
        action: 'delete',
        baseVersion: note.version,
      );
    });
    notes.removeWhere((item) => item.id == id);
    notifyListeners();
    unawaited(sync());
  }

  Future<void> saveEvent(MomentEvent event) async {
    final index = events.indexWhere((item) => item.id == event.id);
    final existing = index == -1 ? null : events[index];
    final saved = event.copyWith(
      updatedAt: DateTime.now(),
      version: existing?.version ?? event.version,
    );
    await _database.transaction(() async {
      await _database
          .into(_database.localEvents)
          .insert(_eventCompanion(saved), mode: InsertMode.insertOrReplace);
      await _queue(
        _database,
        entityType: 'event',
        entityId: saved.id,
        action: 'upsert',
        baseVersion: saved.version,
        payload: _eventPayload(saved),
      );
    });
    if (index == -1) {
      events.insert(0, saved);
    } else {
      events[index] = saved;
    }
    notifyListeners();
    unawaited(sync());
  }

  Future<void> deleteEvent(String id) async {
    final event = events.cast<MomentEvent?>().firstWhere(
      (item) => item?.id == id,
      orElse: () => null,
    );
    if (event == null) return;
    await _database.transaction(() async {
      await (_database.delete(
        _database.localEvents,
      )..where((row) => row.id.equals(id))).go();
      await _queue(
        _database,
        entityType: 'event',
        entityId: id,
        action: 'delete',
        baseVersion: event.version,
      );
    });
    events.removeWhere((item) => item.id == id);
    notifyListeners();
    unawaited(sync());
  }

  Future<void> sync() async {
    final api = _apiClient;
    if (api == null || _isSyncing) return;
    _isSyncing = true;
    syncError = null;
    notifyListeners();
    try {
      await _pushPending(api);
      await _pullChanges(api);
      lastSyncedAt = DateTime.now();
    } on ApiException catch (error) {
      syncError = error.message;
    } on Object {
      syncError = '同步暂时失败，本地内容已经保存';
    } finally {
      _isSyncing = false;
      notifyListeners();
    }
  }

  Future<void> _pushPending(ApiClient api) async {
    final pending =
        await (_database.select(_database.pendingOperations)
              ..orderBy([(row) => OrderingTerm.asc(row.createdAt)])
              ..limit(200))
            .get();
    if (pending.isEmpty) return;
    final response = await api.push(
      pending
          .map(
            (operation) => <String, Object?>{
              'operation_id': operation.operationId,
              'entity_type': operation.entityType,
              'entity_id': operation.entityId,
              'action': operation.action,
              'base_version': operation.baseVersion,
              'payload': operation.payloadJson == null
                  ? null
                  : jsonDecode(operation.payloadJson!),
            },
          )
          .toList(),
    );
    final results = response['results']! as List<Object?>;
    for (final raw in results) {
      final result = Map<String, Object?>.from(raw! as Map);
      final operationId = result['operation_id']! as String;
      final entityType = result['entity_type']! as String;
      final entity = Map<String, Object?>.from(result['entity']! as Map);
      await _database.transaction(() async {
        final current =
            await (_database.select(_database.pendingOperations)..where(
                  (row) =>
                      row.entityType.equals(entityType) &
                      row.entityId.equals(entity['id']! as String),
                ))
                .getSingleOrNull();
        if (current?.operationId != operationId) return;
        await (_database.delete(_database.pendingOperations)..where(
              (row) =>
                  row.entityType.equals(entityType) &
                  row.entityId.equals(entity['id']! as String),
            ))
            .go();
        await _applyRemote(entityType, entity);
      });
    }
    await _reloadFromDatabase();
    if (pending.length == 200) await _pushPending(api);
  }

  Future<void> _pullChanges(ApiClient api) async {
    var cursor =
        int.tryParse(await _metadata(_database, _cursorKey) ?? '') ?? 0;
    var hasMore = true;
    while (hasMore) {
      final response = await api.pull(cursor);
      final changes = response['changes']! as List<Object?>;
      await _database.transaction(() async {
        for (final raw in changes) {
          final change = Map<String, Object?>.from(raw! as Map);
          final entityType = change['entity_type']! as String;
          final entity = Map<String, Object?>.from(change['entity']! as Map);
          final pending =
              await (_database.select(_database.pendingOperations)..where(
                    (row) =>
                        row.entityType.equals(entityType) &
                        row.entityId.equals(entity['id']! as String),
                  ))
                  .getSingleOrNull();
          if (pending == null) await _applyRemote(entityType, entity);
        }
        cursor = response['next_cursor']! as int;
        await _setMetadata(_database, _cursorKey, cursor.toString());
      });
      hasMore = response['has_more']! as bool;
    }
    await _reloadFromDatabase();
  }

  Future<void> _applyRemote(
    String entityType,
    Map<String, Object?> entity,
  ) async {
    final id = entity['id']! as String;
    if (entity['deletedAt'] != null) {
      if (entityType == 'note') {
        await (_database.delete(
          _database.localNotes,
        )..where((row) => row.id.equals(id))).go();
      } else {
        await (_database.delete(
          _database.localEvents,
        )..where((row) => row.id.equals(id))).go();
      }
      return;
    }
    if (entityType == 'note') {
      final note = NoteItem.fromJson(entity);
      await _database
          .into(_database.localNotes)
          .insert(_noteCompanion(note), mode: InsertMode.insertOrReplace);
    } else {
      final event = MomentEvent.fromJson(entity);
      await _database
          .into(_database.localEvents)
          .insert(_eventCompanion(event), mode: InsertMode.insertOrReplace);
    }
  }

  Future<void> _reloadFromDatabase() async {
    final noteRows = await _database.select(_database.localNotes).get();
    final eventRows = await _database.select(_database.localEvents).get();
    notes
      ..clear()
      ..addAll(noteRows.map(_noteFromRow));
    events
      ..clear()
      ..addAll(eventRows.map(_eventFromRow));
  }

  static NoteItem _noteFromRow(LocalNote row) {
    return NoteItem(
      id: row.id,
      title: row.title,
      content: row.content,
      updatedAt: row.updatedAt,
      color: NoteColor.values.firstWhere(
        (color) => color.name == row.color,
        orElse: () => NoteColor.butter,
      ),
      isPinned: row.isPinned,
      version: row.serverVersion,
    );
  }

  static MomentEvent _eventFromRow(LocalEvent row) {
    return MomentEvent(
      id: row.id,
      title: row.title,
      date: row.date,
      kind: EventKind.values.firstWhere(
        (kind) => kind.name == row.kind,
        orElse: () => EventKind.countdown,
      ),
      icon: row.icon,
      description: row.description,
      updatedAt: row.updatedAt,
      version: row.serverVersion,
    );
  }

  static LocalNotesCompanion _noteCompanion(NoteItem note, {String? id}) {
    return LocalNotesCompanion.insert(
      id: id ?? note.id,
      title: note.title,
      content: Value(note.content),
      updatedAt: note.updatedAt,
      color: Value(note.color.name),
      isPinned: Value(note.isPinned),
      serverVersion: Value(note.version),
    );
  }

  static LocalEventsCompanion _eventCompanion(MomentEvent event, {String? id}) {
    return LocalEventsCompanion.insert(
      id: id ?? event.id,
      title: event.title,
      date: event.date,
      kind: event.kind.name,
      icon: Value(event.icon),
      description: Value(event.description),
      updatedAt: event.updatedAt,
      serverVersion: Value(event.version),
    );
  }

  static Map<String, Object?> _notePayload(NoteItem note) => {
    'title': note.title,
    'content': note.content,
    'color': note.color.name,
    'is_pinned': note.isPinned,
  };

  static Map<String, Object?> _eventPayload(MomentEvent event) => {
    'title': event.title,
    'date': event.date.toIso8601String(),
    'kind': event.kind.name,
    'icon': event.icon,
    'description': event.description,
  };

  static Future<void> _queue(
    AppDatabase db, {
    required String entityType,
    required String entityId,
    required String action,
    required int baseVersion,
    Map<String, Object?>? payload,
  }) async {
    await db
        .into(db.pendingOperations)
        .insertOnConflictUpdate(
          PendingOperationsCompanion.insert(
            operationId: _uuid.v4(),
            entityType: entityType,
            entityId: entityId,
            action: action,
            baseVersion: Value(baseVersion),
            payloadJson: Value(payload == null ? null : jsonEncode(payload)),
            createdAt: DateTime.now(),
          ),
        );
  }

  static Future<String?> _metadata(AppDatabase db, String key) async {
    final row = await (db.select(
      db.syncMetadata,
    )..where((table) => table.key.equals(key))).getSingleOrNull();
    return row?.value;
  }

  static Future<void> _setMetadata(AppDatabase db, String key, String value) {
    return db
        .into(db.syncMetadata)
        .insertOnConflictUpdate(
          SyncMetadataCompanion.insert(key: key, value: value),
        );
  }

  @override
  void dispose() {
    unawaited(_database.close());
    super.dispose();
  }
}
