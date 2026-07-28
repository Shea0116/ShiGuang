import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/app_models.dart';

class AppStore extends ChangeNotifier {
  AppStore._(this._preferences, this.notes, this.events);

  static const _notesKey = 'moment_notes_v1';
  static const _eventsKey = 'moment_events_v1';

  final SharedPreferences _preferences;
  final List<NoteItem> notes;
  final List<MomentEvent> events;

  static Future<AppStore> load() async {
    final preferences = await SharedPreferences.getInstance();
    final notesString = preferences.getString(_notesKey);
    final eventsString = preferences.getString(_eventsKey);

    final notes = notesString == null
        ? _starterNotes()
        : (jsonDecode(notesString) as List<Object?>)
              .map((item) => NoteItem.fromJson(item! as Map<String, Object?>))
              .toList();
    final events = eventsString == null
        ? _starterEvents()
        : (jsonDecode(eventsString) as List<Object?>)
              .map(
                (item) => MomentEvent.fromJson(item! as Map<String, Object?>),
              )
              .toList();

    final store = AppStore._(preferences, notes, events);
    if (notesString == null || eventsString == null) await store._save();
    return store;
  }

  static List<NoteItem> _starterNotes() {
    final now = DateTime.now();
    return [
      NoteItem(
        id: 'welcome',
        title: '欢迎来到「拾光」',
        content: '把散落的想法、惦记的日子，都好好收进这里。点击右下角按钮开始记录吧。',
        updatedAt: now,
        color: NoteColor.butter,
        isPinned: true,
      ),
      NoteItem(
        id: 'weekend',
        title: '周末小计划',
        content: '买一束花\n整理书架\n去河边散步',
        updatedAt: now.subtract(const Duration(hours: 3)),
        color: NoteColor.mint,
      ),
      NoteItem(
        id: 'idea',
        title: '灵感碎片',
        content: '生活不是赶路，是感受路。',
        updatedAt: now.subtract(const Duration(days: 1)),
        color: NoteColor.lavender,
      ),
    ];
  }

  static List<MomentEvent> _starterEvents() {
    final now = DateTime.now();
    return [
      MomentEvent(
        id: 'trip',
        title: '夏日旅行',
        date: DateTime(now.year, now.month, now.day + 18, 9),
        kind: EventKind.countdown,
        icon: '🌊',
        description: '去看海，也去看更大的世界',
      ),
      MomentEvent(
        id: 'project',
        title: '作品上线',
        date: DateTime(now.year, now.month, now.day + 42, 10),
        kind: EventKind.countdown,
        icon: '🚀',
        description: '一步一步，让想法发生',
      ),
      MomentEvent(
        id: 'together',
        title: '我们相识的日子',
        date: DateTime(now.year - 2, 5, 20),
        kind: EventKind.anniversary,
        icon: '💛',
        description: '平凡日子里的闪闪发光',
      ),
    ];
  }

  Future<void> saveNote(NoteItem note) async {
    final index = notes.indexWhere((item) => item.id == note.id);
    if (index == -1) {
      notes.insert(0, note);
    } else {
      notes[index] = note;
    }
    notifyListeners();
    await _save();
  }

  Future<void> togglePin(NoteItem note) {
    return saveNote(
      note.copyWith(isPinned: !note.isPinned, updatedAt: DateTime.now()),
    );
  }

  Future<void> deleteNote(String id) async {
    notes.removeWhere((note) => note.id == id);
    notifyListeners();
    await _save();
  }

  Future<void> saveEvent(MomentEvent event) async {
    final index = events.indexWhere((item) => item.id == event.id);
    if (index == -1) {
      events.insert(0, event);
    } else {
      events[index] = event;
    }
    notifyListeners();
    await _save();
  }

  Future<void> deleteEvent(String id) async {
    events.removeWhere((event) => event.id == id);
    notifyListeners();
    await _save();
  }

  Future<void> _save() async {
    await Future.wait([
      _preferences.setString(
        _notesKey,
        jsonEncode(notes.map((note) => note.toJson()).toList()),
      ),
      _preferences.setString(
        _eventsKey,
        jsonEncode(events.map((event) => event.toJson()).toList()),
      ),
    ]);
  }
}
