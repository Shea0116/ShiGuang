import 'dart:async';

import 'package:flutter/material.dart';

import '../models/app_models.dart';
import '../theme/app_theme.dart';

Color noteColor(NoteColor color) => switch (color) {
  NoteColor.butter => AppColors.butter,
  NoteColor.rose => AppColors.rose,
  NoteColor.mint => AppColors.mint,
  NoteColor.sky => AppColors.sky,
  NoteColor.lavender => AppColors.lavender,
};

String shortDate(DateTime date) => '${date.month}月${date.day}日';

String fullDate(DateTime date) {
  const weekdays = ['一', '二', '三', '四', '五', '六', '日'];
  return '${date.year}年${date.month}月${date.day}日 · 周${weekdays[date.weekday - 1]}';
}

String greeting(DateTime time) {
  if (time.hour < 6) return '夜深了';
  if (time.hour < 11) return '早上好';
  if (time.hour < 14) return '中午好';
  if (time.hour < 18) return '下午好';
  return '晚上好';
}

class PageFrame extends StatelessWidget {
  const PageFrame({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        width < 600 ? 20 : 40,
        width < 600 ? 24 : 40,
        width < 600 ? 20 : 40,
        110,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1120),
          child: child,
        ),
      ),
    );
  }
}

class SectionHeading extends StatelessWidget {
  const SectionHeading({
    super.key,
    required this.title,
    this.subtitle,
    this.actionLabel,
    this.onAction,
  });

  final String title;
  final String? subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: Theme.of(context).textTheme.titleLarge),
              if (subtitle != null) ...[
                const SizedBox(height: 3),
                Text(subtitle!, style: const TextStyle(color: AppColors.muted)),
              ],
            ],
          ),
        ),
        if (actionLabel != null)
          TextButton(onPressed: onAction, child: Text(actionLabel!)),
      ],
    );
  }
}

class LiveEventValue extends StatefulWidget {
  const LiveEventValue({super.key, required this.event, this.large = false});

  final MomentEvent event;
  final bool large;

  @override
  State<LiveEventValue> createState() => _LiveEventValueState();
}

class _LiveEventValueState extends State<LiveEventValue> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final date = widget.event.date;
    final textStyle = TextStyle(
      fontSize: widget.large ? 46 : 32,
      height: 1,
      fontWeight: FontWeight.w800,
      letterSpacing: -1.5,
      color: AppColors.ink,
    );
    if (widget.event.kind == EventKind.anniversary) {
      final start = DateTime(date.year, date.month, date.day);
      final today = DateTime(now.year, now.month, now.day);
      final days = today.difference(start).inDays.abs();
      return Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('$days', style: textStyle),
          const Padding(
            padding: EdgeInsets.only(left: 6, bottom: 3),
            child: Text('天', style: TextStyle(fontWeight: FontWeight.w600)),
          ),
        ],
      );
    }

    final difference = date.difference(now);
    if (difference.isNegative) {
      return Text(
        '已到达',
        style: textStyle.copyWith(fontSize: widget.large ? 34 : 27),
      );
    }
    final days = difference.inDays;
    final hours = difference.inHours.remainder(24).toString().padLeft(2, '0');
    final minutes = difference.inMinutes
        .remainder(60)
        .toString()
        .padLeft(2, '0');
    final seconds = difference.inSeconds
        .remainder(60)
        .toString()
        .padLeft(2, '0');
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text('$days', style: textStyle),
        Padding(
          padding: const EdgeInsets.only(left: 6, bottom: 3),
          child: Text(
            '天  $hours:$minutes:$seconds',
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
      ],
    );
  }
}

Future<bool> confirmDelete(BuildContext context, String subject) async {
  return await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text('删除$subject？'),
          content: const Text('删除后无法恢复。'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('取消'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFFB64A52),
              ),
              child: const Text('删除'),
            ),
          ],
        ),
      ) ??
      false;
}
