import 'package:chinese_lunar_almanac/chinese_lunar_almanac.dart';
import 'package:flutter/material.dart';

import '../../services/almanac_service.dart';
import '../../theme/app_theme.dart';

Future<DateTime?> showChineseCalendarPicker({
  required BuildContext context,
  required DateTime initialDate,
  required DateTime firstDate,
  required DateTime lastDate,
  required String title,
}) {
  return showDialog<DateTime>(
    context: context,
    builder: (_) => ChineseCalendarDialog(
      initialDate: initialDate,
      firstDate: firstDate,
      lastDate: lastDate,
      title: title,
    ),
  );
}

class ChineseCalendarDialog extends StatefulWidget {
  const ChineseCalendarDialog({
    super.key,
    required this.initialDate,
    required this.firstDate,
    required this.lastDate,
    required this.title,
  });

  final DateTime initialDate;
  final DateTime firstDate;
  final DateTime lastDate;
  final String title;

  @override
  State<ChineseCalendarDialog> createState() => _ChineseCalendarDialogState();
}

class _ChineseCalendarDialogState extends State<ChineseCalendarDialog> {
  late DateTime _selectedDate;
  late DateTime _visibleMonth;

  static const _weekdays = ['一', '二', '三', '四', '五', '六', '日'];

  @override
  void initState() {
    super.initState();
    _selectedDate = _dateOnly(widget.initialDate);
    _visibleMonth = DateTime(_selectedDate.year, _selectedDate.month);
  }

  DateTime get _firstMonth =>
      DateTime(widget.firstDate.year, widget.firstDate.month);
  DateTime get _lastMonth =>
      DateTime(widget.lastDate.year, widget.lastDate.month);

  void _moveMonth(int delta) {
    final candidate = DateTime(_visibleMonth.year, _visibleMonth.month + delta);
    if (candidate.isBefore(_firstMonth) || candidate.isAfter(_lastMonth)) {
      return;
    }
    setState(() => _visibleMonth = candidate);
  }

  void _goToday() {
    final today = _dateOnly(DateTime.now());
    if (_isBefore(today, widget.firstDate) ||
        _isAfter(today, widget.lastDate)) {
      return;
    }
    setState(() {
      _selectedDate = today;
      _visibleMonth = DateTime(today.year, today.month);
    });
  }

  void _select(DateTime date) {
    if (_isBefore(date, widget.firstDate) || _isAfter(date, widget.lastDate)) {
      return;
    }
    setState(() {
      _selectedDate = date;
      _visibleMonth = DateTime(date.year, date.month);
    });
  }

  Future<void> _pickMonth() async {
    var year = _visibleMonth.year;
    var month = _visibleMonth.month;
    final result = await showDialog<DateTime>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setInnerState) => AlertDialog(
          title: const Text('跳转到年月'),
          content: Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<int>(
                  initialValue: year,
                  decoration: const InputDecoration(labelText: '年份'),
                  items: [
                    for (
                      var value = widget.firstDate.year;
                      value <= widget.lastDate.year;
                      value++
                    )
                      DropdownMenuItem(value: value, child: Text('$value 年')),
                  ],
                  onChanged: (value) {
                    if (value != null) {
                      setInnerState(() => year = value);
                    }
                  },
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: DropdownButtonFormField<int>(
                  initialValue: month,
                  decoration: const InputDecoration(labelText: '月份'),
                  items: [
                    for (var value = 1; value <= 12; value++)
                      DropdownMenuItem(value: value, child: Text('$value 月')),
                  ],
                  onChanged: (value) {
                    if (value != null) {
                      setInnerState(() => month = value);
                    }
                  },
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('取消'),
            ),
            FilledButton(
              onPressed: () {
                var target = DateTime(year, month);
                if (target.isBefore(_firstMonth)) target = _firstMonth;
                if (target.isAfter(_lastMonth)) target = _lastMonth;
                Navigator.pop(context, target);
              },
              child: const Text('跳转'),
            ),
          ],
        ),
      ),
    );
    if (result != null && mounted) {
      setState(() => _visibleMonth = result);
    }
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final compact = size.width < 620;
    final availableHeight = size.height - (compact ? 28 : 48);
    final dialogHeight = availableHeight > 820 ? 820.0 : availableHeight;

    return Dialog(
      insetPadding: EdgeInsets.symmetric(
        horizontal: compact ? 10 : 24,
        vertical: compact ? 14 : 24,
      ),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: 760, maxHeight: dialogHeight),
        child: Column(
          children: [
            _DialogHeader(
              title: widget.title,
              onClose: () => Navigator.pop(context),
            ),
            const Divider(height: 1),
            Expanded(
              child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(
                  compact ? 14 : 24,
                  18,
                  compact ? 14 : 24,
                  22,
                ),
                child: Column(
                  children: [
                    _MonthHeader(
                      month: _visibleMonth,
                      canGoPrevious: _visibleMonth.isAfter(_firstMonth),
                      canGoNext: _visibleMonth.isBefore(_lastMonth),
                      onPrevious: () => _moveMonth(-1),
                      onNext: () => _moveMonth(1),
                      onMonthTap: _pickMonth,
                      onToday: _goToday,
                    ),
                    const SizedBox(height: 14),
                    _CalendarGrid(
                      visibleMonth: _visibleMonth,
                      selectedDate: _selectedDate,
                      firstDate: widget.firstDate,
                      lastDate: widget.lastDate,
                      weekdays: _weekdays,
                      onSelected: _select,
                    ),
                    const SizedBox(height: 20),
                    _AlmanacPanel(date: _selectedDate),
                  ],
                ),
              ),
            ),
            const Divider(height: 1),
            Padding(
              padding: EdgeInsets.fromLTRB(
                compact ? 16 : 24,
                12,
                compact ? 16 : 24,
                16,
              ),
              child: Row(
                children: [
                  const Expanded(
                    child: Text(
                      '黄历内容源于传统民俗，仅供参考',
                      style: TextStyle(color: AppColors.muted, fontSize: 11),
                    ),
                  ),
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('取消'),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: () => Navigator.pop(context, _selectedDate),
                    child: const Text('确定'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  static DateTime _dateOnly(DateTime date) =>
      DateTime(date.year, date.month, date.day);
  static bool _isBefore(DateTime a, DateTime b) =>
      _dateOnly(a).isBefore(_dateOnly(b));
  static bool _isAfter(DateTime a, DateTime b) =>
      _dateOnly(a).isAfter(_dateOnly(b));
}

class _DialogHeader extends StatelessWidget {
  const _DialogHeader({required this.title, required this.onClose});

  final String title;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 18, 14, 16),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: AppColors.primarySoft,
              borderRadius: BorderRadius.circular(13),
            ),
            child: const Icon(
              Icons.calendar_month_rounded,
              color: AppColors.primary,
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: Theme.of(context).textTheme.titleLarge),
                const Text(
                  '公历 · 农历 · 黄历',
                  style: TextStyle(color: AppColors.muted, fontSize: 12),
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: onClose,
            tooltip: '关闭',
            icon: const Icon(Icons.close_rounded),
          ),
        ],
      ),
    );
  }
}

class _MonthHeader extends StatelessWidget {
  const _MonthHeader({
    required this.month,
    required this.canGoPrevious,
    required this.canGoNext,
    required this.onPrevious,
    required this.onNext,
    required this.onMonthTap,
    required this.onToday,
  });

  final DateTime month;
  final bool canGoPrevious;
  final bool canGoNext;
  final VoidCallback onPrevious;
  final VoidCallback onNext;
  final VoidCallback onMonthTap;
  final VoidCallback onToday;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        IconButton.filledTonal(
          onPressed: canGoPrevious ? onPrevious : null,
          tooltip: '上个月',
          icon: const Icon(Icons.chevron_left_rounded),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: TextButton(
            onPressed: onMonthTap,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '${month.year} 年 ${month.month} 月',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(width: 4),
                const Icon(Icons.expand_more_rounded, size: 19),
              ],
            ),
          ),
        ),
        TextButton(onPressed: onToday, child: const Text('今天')),
        const SizedBox(width: 6),
        IconButton.filledTonal(
          onPressed: canGoNext ? onNext : null,
          tooltip: '下个月',
          icon: const Icon(Icons.chevron_right_rounded),
        ),
      ],
    );
  }
}

class _CalendarGrid extends StatelessWidget {
  const _CalendarGrid({
    required this.visibleMonth,
    required this.selectedDate,
    required this.firstDate,
    required this.lastDate,
    required this.weekdays,
    required this.onSelected,
  });

  final DateTime visibleMonth;
  final DateTime selectedDate;
  final DateTime firstDate;
  final DateTime lastDate;
  final List<String> weekdays;
  final ValueChanged<DateTime> onSelected;

  @override
  Widget build(BuildContext context) {
    final firstOfMonth = DateTime(visibleMonth.year, visibleMonth.month);
    final gridStart = firstOfMonth.subtract(
      Duration(days: firstOfMonth.weekday - DateTime.monday),
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 520;
        return Column(
          children: [
            Row(
              children: [
                for (var index = 0; index < weekdays.length; index++)
                  Expanded(
                    child: Center(
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Text(
                          weekdays[index],
                          style: TextStyle(
                            color: index >= 5
                                ? AppColors.primary
                                : AppColors.muted,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: 42,
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 7,
                mainAxisExtent: compact ? 52 : 60,
                mainAxisSpacing: 4,
                crossAxisSpacing: 4,
              ),
              itemBuilder: (context, index) {
                final date = gridStart.add(Duration(days: index));
                return _DayCell(
                  date: date,
                  inCurrentMonth: date.month == visibleMonth.month,
                  selected: _sameDay(date, selectedDate),
                  today: _sameDay(date, DateTime.now()),
                  disabled:
                      date.isBefore(_dateOnly(firstDate)) ||
                      date.isAfter(_dateOnly(lastDate)),
                  onTap: () => onSelected(date),
                );
              },
            ),
          ],
        );
      },
    );
  }

  static DateTime _dateOnly(DateTime date) =>
      DateTime(date.year, date.month, date.day);
  static bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.date,
    required this.inCurrentMonth,
    required this.selected,
    required this.today,
    required this.disabled,
    required this.onTap,
  });

  final DateTime date;
  final bool inCurrentMonth;
  final bool selected;
  final bool today;
  final bool disabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final lunar = AlmanacService.lunarCellLabel(date);
    final isSpecial = AlmanacService.isCalendarHighlight(date);
    final muted = disabled || !inCurrentMonth;
    final foreground = selected
        ? Colors.white
        : muted
        ? AppColors.muted.withValues(alpha: .45)
        : AppColors.ink;

    return Semantics(
      button: true,
      selected: selected,
      label: '${date.month}月${date.day}日，农历$lunar',
      child: Material(
        color: selected ? AppColors.primary : Colors.transparent,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: disabled ? null : onTap,
          borderRadius: BorderRadius.circular(14),
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: today && !selected
                  ? Border.all(color: AppColors.primary)
                  : null,
            ),
            padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 2),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  '${date.day}',
                  style: TextStyle(
                    color: foreground,
                    fontSize: 15,
                    height: 1.1,
                    fontWeight: selected || today
                        ? FontWeight.w700
                        : FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  lunar,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: selected
                        ? Colors.white.withValues(alpha: .85)
                        : isSpecial && !muted
                        ? AppColors.primary
                        : foreground.withValues(alpha: .65),
                    fontSize: 9,
                    height: 1,
                    fontWeight: isSpecial ? FontWeight.w600 : FontWeight.w400,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _AlmanacPanel extends StatelessWidget {
  const _AlmanacPanel({required this.date});

  final DateTime date;

  @override
  Widget build(BuildContext context) {
    final day = AlmanacService.day(date);
    final suitable = AlmanacService.suitable(day);
    final taboo = AlmanacService.taboo(day);
    final compact = MediaQuery.sizeOf(context).width < 620;

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(compact ? 16 : 20),
      decoration: BoxDecoration(
        color: const Color(0xFFF3F2EE),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _SelectedDateSummary(date: date, day: day),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 16),
            child: Divider(height: 1),
          ),
          if (compact)
            Column(
              children: [
                _ActivityRow(
                  label: '宜',
                  color: const Color(0xFF5F8A6D),
                  activities: suitable,
                ),
                const SizedBox(height: 12),
                _ActivityRow(
                  label: '忌',
                  color: const Color(0xFFB8666C),
                  activities: taboo,
                ),
              ],
            )
          else
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: _ActivityRow(
                    label: '宜',
                    color: const Color(0xFF5F8A6D),
                    activities: suitable,
                  ),
                ),
                const SizedBox(width: 20),
                Expanded(
                  child: _ActivityRow(
                    label: '忌',
                    color: const Color(0xFFB8666C),
                    activities: taboo,
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

class _SelectedDateSummary extends StatelessWidget {
  const _SelectedDateSummary({required this.date, required this.day});

  final DateTime date;
  final HuangliDay day;

  @override
  Widget build(BuildContext context) {
    const weekdays = ['周一', '周二', '周三', '周四', '周五', '周六', '周日'];
    final special = <String>[
      ...day.festivals,
      if (day.solarTerm != null && !day.festivals.contains(day.solarTerm))
        day.solarTerm!,
    ];

    return Wrap(
      spacing: 18,
      runSpacing: 12,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Container(
          width: 58,
          height: 58,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: AppColors.primary,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Text(
            '${date.day}',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 27,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 220),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${date.year}年${date.month}月${date.day}日 · ${weekdays[date.weekday - 1]}',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 4),
              Text(
                '农历 ${day.yearGanZhi}年 ${AlmanacService.lunarDate(day)} · 属${AlmanacService.zodiac(day)}',
                style: const TextStyle(color: AppColors.muted, fontSize: 12),
              ),
              const SizedBox(height: 3),
              Text(
                '${day.ganZhi}日 · ${day.naYin} · ${day.chongSha}',
                style: const TextStyle(color: AppColors.muted, fontSize: 11),
              ),
            ],
          ),
        ),
        if (special.isNotEmpty)
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final item in special.take(3))
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.primarySoft,
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Text(
                    item,
                    style: const TextStyle(
                      color: AppColors.primary,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
            ],
          ),
      ],
    );
  }
}

class _ActivityRow extends StatelessWidget {
  const _ActivityRow({
    required this.label,
    required this.color,
    required this.activities,
  });

  final String label;
  final Color color;
  final List<String> activities;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 30,
          height: 30,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          child: Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: activities.isEmpty
              ? const Padding(
                  padding: EdgeInsets.only(top: 5),
                  child: Text('诸事平常', style: TextStyle(color: AppColors.muted)),
                )
              : Wrap(
                  spacing: 7,
                  runSpacing: 7,
                  children: [
                    for (final activity in activities)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: color.withValues(alpha: .11),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          activity,
                          style: TextStyle(
                            color: color,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                  ],
                ),
        ),
      ],
    );
  }
}
