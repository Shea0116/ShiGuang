import 'package:flutter/material.dart';

import '../../data/app_store.dart';
import '../../models/app_models.dart';
import '../../theme/app_theme.dart';
import '../ui_helpers.dart';

class NotesPage extends StatefulWidget {
  const NotesPage({super.key, required this.store, required this.onEdit});

  final AppStore store;
  final ValueChanged<NoteItem?> onEdit;

  @override
  State<NotesPage> createState() => _NotesPageState();
}

class _NotesPageState extends State<NotesPage> {
  final _searchController = TextEditingController();
  bool _pinnedOnly = false;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<NoteItem> get _filteredNotes {
    final query = _searchController.text.trim().toLowerCase();
    final items = widget.store.notes.where((note) {
      final matchesSearch =
          query.isEmpty ||
          note.title.toLowerCase().contains(query) ||
          note.content.toLowerCase().contains(query);
      return matchesSearch && (!_pinnedOnly || note.isPinned);
    }).toList();
    items.sort((a, b) {
      if (a.isPinned != b.isPinned) return a.isPinned ? -1 : 1;
      return b.updatedAt.compareTo(a.updatedAt);
    });
    return items;
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final notes = _filteredNotes;
    return PageFrame(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '我的便签',
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
              ),
              Text(
                '${widget.store.notes.length} 张',
                style: const TextStyle(color: AppColors.muted),
              ),
            ],
          ),
          const SizedBox(height: 8),
          const Text(
            '收好每一个突然冒出来的念头。',
            style: TextStyle(color: AppColors.muted),
          ),
          const SizedBox(height: 24),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              SizedBox(
                width: width < 600 ? double.infinity : 360,
                child: TextField(
                  controller: _searchController,
                  onChanged: (_) => setState(() {}),
                  decoration: const InputDecoration(
                    hintText: '搜索便签',
                    prefixIcon: Icon(Icons.search_rounded),
                  ),
                ),
              ),
              FilterChip(
                selected: _pinnedOnly,
                label: const Text('只看置顶'),
                avatar: Icon(
                  _pinnedOnly
                      ? Icons.push_pin_rounded
                      : Icons.push_pin_outlined,
                  size: 18,
                ),
                onSelected: (value) => setState(() => _pinnedOnly = value),
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 10,
                ),
                side: BorderSide.none,
                selectedColor: AppColors.primarySoft,
                backgroundColor: AppColors.surface,
              ),
            ],
          ),
          const SizedBox(height: 26),
          if (notes.isEmpty)
            _EmptyNotes(
              hasQuery: _searchController.text.isNotEmpty || _pinnedOnly,
            )
          else
            LayoutBuilder(
              builder: (context, constraints) {
                final columns = constraints.maxWidth >= 920
                    ? 3
                    : constraints.maxWidth >= 560
                    ? 2
                    : 1;
                final spacing = 16.0;
                final cardWidth =
                    (constraints.maxWidth - spacing * (columns - 1)) / columns;
                return Wrap(
                  spacing: spacing,
                  runSpacing: spacing,
                  children: [
                    for (final note in notes)
                      SizedBox(
                        width: cardWidth,
                        child: _NoteCard(
                          note: note,
                          onTap: () => widget.onEdit(note),
                          onPin: () => widget.store.togglePin(note),
                          onDelete: () async {
                            if (await confirmDelete(context, '便签')) {
                              await widget.store.deleteNote(note.id);
                            }
                          },
                        ),
                      ),
                  ],
                );
              },
            ),
        ],
      ),
    );
  }
}

class _NoteCard extends StatelessWidget {
  const _NoteCard({
    required this.note,
    required this.onTap,
    required this.onPin,
    required this.onDelete,
  });

  final NoteItem note;
  final VoidCallback onTap;
  final VoidCallback onPin;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: noteColor(note.color),
      borderRadius: BorderRadius.circular(22),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(22),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 205),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 12, 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    if (note.isPinned)
                      const Padding(
                        padding: EdgeInsets.only(left: 2),
                        child: Icon(
                          Icons.push_pin_rounded,
                          size: 17,
                          color: AppColors.primary,
                        ),
                      ),
                    const Spacer(),
                    PopupMenuButton<String>(
                      tooltip: '更多操作',
                      icon: const Icon(
                        Icons.more_horiz_rounded,
                        color: AppColors.muted,
                      ),
                      onSelected: (value) =>
                          value == 'pin' ? onPin() : onDelete(),
                      itemBuilder: (_) => [
                        PopupMenuItem(
                          value: 'pin',
                          child: Text(note.isPinned ? '取消置顶' : '置顶'),
                        ),
                        const PopupMenuItem(value: 'delete', child: Text('删除')),
                      ],
                    ),
                  ],
                ),
                Text(
                  note.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 11),
                SizedBox(
                  height: 76,
                  child: Text(
                    note.content,
                    maxLines: 5,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      height: 1.65,
                      color: Color(0xFF54545A),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  '${shortDate(note.updatedAt)} 更新',
                  style: const TextStyle(fontSize: 11, color: AppColors.muted),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _EmptyNotes extends StatelessWidget {
  const _EmptyNotes({required this.hasQuery});
  final bool hasQuery;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 70),
        child: Column(
          children: [
            const Icon(
              Icons.note_alt_outlined,
              size: 52,
              color: AppColors.muted,
            ),
            const SizedBox(height: 14),
            Text(hasQuery ? '没有找到相关便签' : '这里还空空的'),
            const SizedBox(height: 4),
            Text(
              hasQuery ? '换个关键词试试吧' : '点击右下角，写下第一张便签',
              style: const TextStyle(color: AppColors.muted),
            ),
          ],
        ),
      ),
    );
  }
}
