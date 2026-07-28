import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

import '../../models/app_models.dart';
import '../../services/almanac_service.dart';
import '../../theme/app_theme.dart';
import 'chinese_calendar_dialog.dart';
import '../ui_helpers.dart';

class EditEventDialog extends StatefulWidget {
  const EditEventDialog({super.key, this.event});

  final MomentEvent? event;

  @override
  State<EditEventDialog> createState() => _EditEventDialogState();
}

class _EditEventDialogState extends State<EditEventDialog> {
  static const _icons = ['✨', '💛', '🎂', '🌊', '🚀', '🏠', '🎓', '✈️'];

  late final TextEditingController _titleController;
  late final TextEditingController _descriptionController;
  late EventKind _kind;
  late DateTime _date;
  late String _icon;
  bool _showError = false;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _titleController = TextEditingController(text: widget.event?.title ?? '');
    _descriptionController = TextEditingController(
      text: widget.event?.description ?? '',
    );
    _kind = widget.event?.kind ?? EventKind.countdown;
    _date = widget.event?.date ?? DateTime(now.year, now.month, now.day + 7, 9);
    _icon = widget.event?.icon ?? _icons.first;
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  void _changeKind(EventKind kind) {
    final now = DateTime.now();
    setState(() {
      _kind = kind;
      if (kind == EventKind.anniversary && _date.isAfter(now)) {
        _date = DateTime(now.year - 1, now.month, now.day);
      } else if (kind == EventKind.countdown && _date.isBefore(now)) {
        _date = DateTime(now.year, now.month, now.day + 7, 9);
      }
    });
  }

  Future<void> _chooseDate() async {
    final now = DateTime.now();
    final firstDate = _kind == EventKind.countdown
        ? DateTime(now.year, now.month, now.day)
        : DateTime(1900);
    final lastDate = _kind == EventKind.countdown
        ? DateTime(now.year + 50)
        : DateTime(now.year, now.month, now.day);
    final selected = await showChineseCalendarPicker(
      context: context,
      initialDate: _date.isBefore(firstDate)
          ? firstDate
          : _date.isAfter(lastDate)
          ? lastDate
          : _date,
      firstDate: firstDate,
      lastDate: lastDate,
      title: _kind == EventKind.countdown ? '选择目标日期' : '选择纪念日日期',
    );
    if (selected != null) {
      setState(
        () => _date = DateTime(
          selected.year,
          selected.month,
          selected.day,
          _kind == EventKind.countdown ? 9 : 0,
        ),
      );
    }
  }

  void _save() {
    final title = _titleController.text.trim();
    if (title.isEmpty) {
      setState(() => _showError = true);
      return;
    }
    Navigator.pop(
      context,
      MomentEvent(
        id: widget.event?.id ?? const Uuid().v4(),
        title: title,
        date: _date,
        kind: _kind,
        icon: _icon,
        description: _descriptionController.text.trim(),
        updatedAt: DateTime.now(),
        version: widget.event?.version ?? 0,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(26),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      widget.event == null ? '添加重要日子' : '编辑重要日子',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              SegmentedButton<EventKind>(
                segments: const [
                  ButtonSegment(
                    value: EventKind.countdown,
                    icon: Icon(Icons.hourglass_bottom_rounded),
                    label: Text('倒计时'),
                  ),
                  ButtonSegment(
                    value: EventKind.anniversary,
                    icon: Icon(Icons.favorite_rounded),
                    label: Text('纪念日'),
                  ),
                ],
                selected: {_kind},
                onSelectionChanged: (value) => _changeKind(value.first),
                showSelectedIcon: false,
                style: const ButtonStyle(
                  visualDensity: VisualDensity(vertical: 1),
                ),
              ),
              const SizedBox(height: 18),
              TextField(
                controller: _titleController,
                autofocus: widget.event == null,
                textInputAction: TextInputAction.next,
                onChanged: (_) {
                  if (_showError) setState(() => _showError = false);
                },
                decoration: InputDecoration(
                  labelText: '名称',
                  hintText: '例如：出发去旅行',
                  errorText: _showError ? '请写下名称' : null,
                ),
              ),
              const SizedBox(height: 14),
              InkWell(
                onTap: _chooseDate,
                borderRadius: BorderRadius.circular(16),
                child: InputDecorator(
                  decoration: const InputDecoration(
                    labelText: '日期',
                    prefixIcon: Icon(Icons.calendar_month_rounded),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        fullDate(_date),
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '农历 ${AlmanacService.lunarDate(AlmanacService.day(_date))}',
                        style: const TextStyle(
                          color: AppColors.muted,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _descriptionController,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: '一句话备注（可选）',
                  hintText: '给这一天留一句话',
                ),
              ),
              const SizedBox(height: 20),
              const Text(
                '选择一个标记',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 11),
              Wrap(
                spacing: 9,
                runSpacing: 9,
                children: [
                  for (final icon in _icons)
                    InkWell(
                      onTap: () => setState(() => _icon = icon),
                      borderRadius: BorderRadius.circular(14),
                      child: Container(
                        width: 46,
                        height: 46,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: _icon == icon
                              ? AppColors.primarySoft
                              : const Color(0xFFF3F2EE),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: _icon == icon
                                ? AppColors.primary
                                : Colors.transparent,
                          ),
                        ),
                        child: Text(icon, style: const TextStyle(fontSize: 22)),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 26),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('取消'),
                  ),
                  const SizedBox(width: 10),
                  FilledButton.icon(
                    onPressed: _save,
                    icon: const Icon(Icons.check_rounded, size: 18),
                    label: const Text('保存'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
