import 'package:flutter/material.dart';

import '../../data/app_store.dart';
import '../../models/app_models.dart';
import '../../theme/app_theme.dart';
import '../ui_helpers.dart';

class MomentsPage extends StatelessWidget {
  const MomentsPage({super.key, required this.store, required this.onEdit});

  final AppStore store;
  final ValueChanged<MomentEvent?> onEdit;

  @override
  Widget build(BuildContext context) {
    final countdowns =
        store.events
            .where((event) => event.kind == EventKind.countdown)
            .toList()
          ..sort((a, b) => a.date.compareTo(b.date));
    final anniversaries =
        store.events
            .where((event) => event.kind == EventKind.anniversary)
            .toList()
          ..sort((a, b) => b.date.compareTo(a.date));

    return PageFrame(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('重要日子', style: Theme.of(context).textTheme.headlineMedium),
          const SizedBox(height: 8),
          const Text('期待有回响，回忆有温度。', style: TextStyle(color: AppColors.muted)),
          const SizedBox(height: 32),
          SectionHeading(title: '正在期待', subtitle: '${countdowns.length} 个倒计时'),
          const SizedBox(height: 14),
          _EventGrid(
            events: countdowns,
            emptyText: '还没有正在期待的日子',
            onEdit: onEdit,
            onDelete: _delete,
            store: store,
          ),
          const SizedBox(height: 38),
          SectionHeading(
            title: '值得纪念',
            subtitle: '${anniversaries.length} 个纪念日',
          ),
          const SizedBox(height: 14),
          _EventGrid(
            events: anniversaries,
            emptyText: '还没有珍藏的纪念日',
            onEdit: onEdit,
            onDelete: _delete,
            store: store,
          ),
        ],
      ),
    );
  }

  Future<void> _delete(BuildContext context, MomentEvent event) async {
    if (await confirmDelete(context, '这个日子')) await store.deleteEvent(event.id);
  }
}

class _EventGrid extends StatelessWidget {
  const _EventGrid({
    required this.events,
    required this.emptyText,
    required this.onEdit,
    required this.onDelete,
    required this.store,
  });

  final List<MomentEvent> events;
  final String emptyText;
  final ValueChanged<MomentEvent?> onEdit;
  final void Function(BuildContext, MomentEvent) onDelete;
  final AppStore store;

  @override
  Widget build(BuildContext context) {
    if (events.isEmpty) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Row(
            children: [
              const Icon(Icons.calendar_today_outlined, color: AppColors.muted),
              const SizedBox(width: 12),
              Text(emptyText, style: const TextStyle(color: AppColors.muted)),
            ],
          ),
        ),
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 760 ? 2 : 1;
        const spacing = 16.0;
        final cardWidth =
            (constraints.maxWidth - spacing * (columns - 1)) / columns;
        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: [
            for (var index = 0; index < events.length; index++)
              SizedBox(
                width: cardWidth,
                child: _MomentCard(
                  event: events[index],
                  accent: _accents[index % _accents.length],
                  onTap: () => onEdit(events[index]),
                  onDelete: () => onDelete(context, events[index]),
                ),
              ),
          ],
        );
      },
    );
  }

  static const _accents = [
    AppColors.sky,
    AppColors.rose,
    AppColors.mint,
    AppColors.lavender,
    AppColors.butter,
  ];
}

class _MomentCard extends StatelessWidget {
  const _MomentCard({
    required this.event,
    required this.accent,
    required this.onTap,
    required this.onDelete,
  });

  final MomentEvent event;
  final Color accent;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(24),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(24),
        child: Container(
          constraints: const BoxConstraints(minHeight: 214),
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: AppColors.line),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: accent,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Text(
                      event.icon,
                      style: const TextStyle(fontSize: 24),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          event.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        Text(
                          fullDate(event.date),
                          style: const TextStyle(
                            color: AppColors.muted,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  PopupMenuButton<String>(
                    tooltip: '更多操作',
                    icon: const Icon(
                      Icons.more_horiz_rounded,
                      color: AppColors.muted,
                    ),
                    onSelected: (_) => onDelete(),
                    itemBuilder: (_) => const [
                      PopupMenuItem(value: 'delete', child: Text('删除')),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 25),
              Text(
                event.kind == EventKind.countdown ? '距离这一天还有' : '已经一起走过',
                style: const TextStyle(color: AppColors.muted),
              ),
              const SizedBox(height: 7),
              LiveEventValue(event: event),
              if (event.description.isNotEmpty) ...[
                const SizedBox(height: 15),
                Text(
                  event.description,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: AppColors.muted),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
