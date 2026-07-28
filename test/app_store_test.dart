import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:flutter_app/data/app_database.dart';
import 'package:flutter_app/data/app_store.dart';
import 'package:flutter_app/models/app_models.dart';


void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('offline edits are persisted and queued for sync', () async {
    SharedPreferences.setMockInitialValues({});
    final database = AppDatabase.forTesting(NativeDatabase.memory());
    final store = await AppStore.load(
      database: database,
      userId: 'test-user',
      seedIfEmpty: false,
    );

    final note = NoteItem(
      id: '9c5fa059-d211-4d47-879a-925670a2ec72',
      title: '离线便签',
      content: '网络恢复后再上传',
      updatedAt: DateTime(2026, 7, 28, 12),
      color: NoteColor.sky,
    );
    await store.saveNote(note);

    final saved = await database.select(database.localNotes).getSingle();
    final pending = await database
        .select(database.pendingOperations)
        .getSingle();
    expect(saved.title, '离线便签');
    expect(saved.serverVersion, 0);
    expect(pending.entityType, 'note');
    expect(pending.action, 'upsert');
    expect(pending.baseVersion, 0);

    await store.deleteNote(note.id);
    expect(await database.select(database.localNotes).get(), isEmpty);
    final deletion = await database
        .select(database.pendingOperations)
        .getSingle();
    expect(deletion.action, 'delete');

    store.dispose();
  });
}

