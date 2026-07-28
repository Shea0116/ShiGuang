import 'package:flutter/material.dart';

import '../../data/app_store.dart';
import '../../models/app_models.dart';
import '../../theme/app_theme.dart';
import '../ui_helpers.dart';

class HomePage extends StatelessWidget {
  const HomePage({
    super.key,
    required this.store,
    required this.onOpenNotes,
    required this.onOpenMoments,
    required this.onEditNote,
  });

  final AppStore store;
  final VoidCallback onOpenNotes;
  final VoidCallback onOpenMoments;
  final ValueChanged<NoteItem> onEditNote;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final upcoming =
        store.events
            .where(
              (event) =>
                  event.kind == EventKind.countdown && event.date.isAfter(now),
            )
            .toList()
          ..sort((a, b) => a.date.compareTo(b.date));
    final next = upcoming.firstOrNull;
    final recentNotes = [...store.notes]
      ..sort((a, b) {
        if (a.isPinned != b.isPinned) return a.isPinned ? -1 : 1;
        return b.updatedAt.compareTo(a.updatedAt);
      });
    final wide = MediaQuery.sizeOf(context).width >= 700;

    return PageFrame(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            fullDate(now),
            style: const TextStyle(
              color: AppColors.muted,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            '${greeting(now)}，愿今天也有小小欢喜。',
            style: Theme.of(context).textTheme.headlineMedium,
          ),
          const SizedBox(height: 30),
          if (next != null) _HeroMoment(event: next, onTap: onOpenMoments),
          const SizedBox(height: 28),
          if (wide)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  flex: 3,
                  child: _RecentNotes(
                    notes: recentNotes.take(3).toList(),
                    onOpen: onOpenNotes,
                    onEdit: onEditNote,
                  ),
                ),
                const SizedBox(width: 22),
                Expanded(
                  flex: 2,
                  child: _TodayOverview(
                    store: store,
                    onOpenMoments: onOpenMoments,
                  ),
                ),
              ],
            )
          else ...[
            _TodayOverview(store: store, onOpenMoments: onOpenMoments),
            const SizedBox(height: 28),
            _RecentNotes(
              notes: recentNotes.take(3).toList(),
              onOpen: onOpenNotes,
              onEdit: onEditNote,
            ),
          ],
        ],
      ),
    );
  }
}

class _HeroMoment extends StatelessWidget {
  const _HeroMoment({required this.event, required this.onTap});

  final MomentEvent event;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.lavender,
      borderRadius: BorderRadius.circular(28),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(28),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(28),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(28),
            border: Border.all(color: Colors.white.withValues(alpha: .8)),
          ),
          child: Wrap(
            spacing: 24,
            runSpacing: 18,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 64,
                    height: 64,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: .72),
                      shape: BoxShape.circle,
                    ),
                    child: Text(
                      event.icon,
                      style: const TextStyle(fontSize: 31),
                    ),
                  ),
                  const SizedBox(width: 18),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        '下一个重要日子',
                        style: TextStyle(
                          color: AppColors.muted,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        event.title,
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      Text(
                        shortDate(event.date),
                        style: const TextStyle(color: AppColors.muted),
                      ),
                    ],
                  ),
                ],
              ),
              LiveEventValue(event: event, large: true),
            ],
          ),
        ),
      ),
    );
  }
}

class _RecentNotes extends StatelessWidget {
  const _RecentNotes({
    required this.notes,
    required this.onOpen,
    required this.onEdit,
  });

  final List<NoteItem> notes;
  final VoidCallback onOpen;
  final ValueChanged<NoteItem> onEdit;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        SectionHeading(title: '最近便签', actionLabel: '查看全部', onAction: onOpen),
        const SizedBox(height: 14),
        if (notes.isEmpty)
          const _EmptyHomeCard(
            icon: Icons.edit_note_rounded,
            text: '还没有便签，记下第一件小事吧',
          )
        else
          for (final note in notes) ...[
            Material(
              color: noteColor(note.color).withValues(alpha: .68),
              borderRadius: BorderRadius.circular(18),
              child: InkWell(
                onTap: () => onEdit(note),
                borderRadius: BorderRadius.circular(18),
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (note.isPinned) ...[
                        const Icon(
                          Icons.push_pin_rounded,
                          size: 16,
                          color: AppColors.primary,
                        ),
                        const SizedBox(width: 8),
                      ],
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              note.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 5),
                            Text(
                              note.content,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(color: AppColors.muted),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Text(
                        shortDate(note.updatedAt),
                        style: const TextStyle(
                          color: AppColors.muted,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
          ],
      ],
    );
  }
}

class _TodayOverview extends StatelessWidget {
  const _TodayOverview({required this.store, required this.onOpenMoments});

  final AppStore store;
  final VoidCallback onOpenMoments;

  @override
  Widget build(BuildContext context) {
    final anniversaries = store.events
        .where((event) => event.kind == EventKind.anniversary)
        .length;
    final countdowns = store.events
        .where((event) => event.kind == EventKind.countdown)
        .length;
    return Column(
      children: [
        const SectionHeading(title: '我的拾光'),
        const SizedBox(height: 14),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(22),
            child: Column(
              children: [
                _OverviewRow(
                  icon: Icons.sticky_note_2_rounded,
                  color: AppColors.butter,
                  label: '便签',
                  value: '${store.notes.length} 张',
                ),
                const Divider(height: 28),
                _OverviewRow(
                  icon: Icons.hourglass_bottom_rounded,
                  color: AppColors.sky,
                  label: '倒计时',
                  value: '$countdowns 个',
                ),
                const Divider(height: 28),
                _OverviewRow(
                  icon: Icons.favorite_rounded,
                  color: AppColors.rose,
                  label: '纪念日',
                  value: '$anniversaries 个',
                ),
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: onOpenMoments,
                    icon: const Icon(Icons.calendar_month_rounded, size: 18),
                    label: const Text('查看所有日子'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _OverviewRow extends StatelessWidget {
  const _OverviewRow({
    required this.icon,
    required this.color,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final Color color;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        CircleAvatar(
          backgroundColor: color,
          child: Icon(icon, color: AppColors.ink, size: 19),
        ),
        const SizedBox(width: 13),
        Expanded(child: Text(label)),
        Text(value, style: const TextStyle(fontWeight: FontWeight.w700)),
      ],
    );
  }
}

class _EmptyHomeCard extends StatelessWidget {
  const _EmptyHomeCard({required this.icon, required this.text});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Row(
          children: [
            Icon(icon, color: AppColors.muted),
            const SizedBox(width: 12),
            Expanded(child: Text(text)),
          ],
        ),
      ),
    );
  }
}
