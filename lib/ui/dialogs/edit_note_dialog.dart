import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

import '../../models/app_models.dart';
import '../../theme/app_theme.dart';
import '../ui_helpers.dart';

class EditNoteDialog extends StatefulWidget {
  const EditNoteDialog({super.key, this.note});

  final NoteItem? note;

  @override
  State<EditNoteDialog> createState() => _EditNoteDialogState();
}

class _EditNoteDialogState extends State<EditNoteDialog> {
  late final TextEditingController _titleController;
  late final TextEditingController _contentController;
  late NoteColor _color;
  late bool _isPinned;
  bool _showError = false;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(text: widget.note?.title ?? '');
    _contentController = TextEditingController(
      text: widget.note?.content ?? '',
    );
    _color = widget.note?.color ?? NoteColor.butter;
    _isPinned = widget.note?.isPinned ?? false;
  }

  @override
  void dispose() {
    _titleController.dispose();
    _contentController.dispose();
    super.dispose();
  }

  void _save() {
    final title = _titleController.text.trim();
    if (title.isEmpty) {
      setState(() => _showError = true);
      return;
    }
    Navigator.pop(
      context,
      NoteItem(
        id: widget.note?.id ?? const Uuid().v4(),
        title: title,
        content: _contentController.text.trim(),
        updatedAt: DateTime.now(),
        color: _color,
        isPinned: _isPinned,
        version: widget.note?.version ?? 0,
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
                      widget.note == null ? '写一张便签' : '编辑便签',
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
              TextField(
                controller: _titleController,
                autofocus: widget.note == null,
                textInputAction: TextInputAction.next,
                onChanged: (_) {
                  if (_showError) setState(() => _showError = false);
                },
                decoration: InputDecoration(
                  labelText: '标题',
                  hintText: '今天想记点什么？',
                  errorText: _showError ? '请写下标题' : null,
                ),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _contentController,
                minLines: 6,
                maxLines: 10,
                keyboardType: TextInputType.multiline,
                decoration: const InputDecoration(
                  labelText: '内容',
                  hintText: '写下想法、清单或一段心情……',
                  alignLabelWithHint: true,
                ),
              ),
              const SizedBox(height: 21),
              const Text('便签颜色', style: TextStyle(fontWeight: FontWeight.w600)),
              const SizedBox(height: 11),
              Wrap(
                spacing: 12,
                children: [
                  for (final color in NoteColor.values)
                    Semantics(
                      label: '选择${color.name}颜色',
                      button: true,
                      child: InkWell(
                        onTap: () => setState(() => _color = color),
                        borderRadius: BorderRadius.circular(99),
                        child: Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: noteColor(color),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: _color == color
                                  ? AppColors.primary
                                  : Colors.transparent,
                              width: 2.5,
                            ),
                          ),
                          child: _color == color
                              ? const Icon(
                                  Icons.check_rounded,
                                  size: 19,
                                  color: AppColors.primary,
                                )
                              : null,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 13),
              CheckboxListTile(
                value: _isPinned,
                onChanged: (value) =>
                    setState(() => _isPinned = value ?? false),
                title: const Text('置顶这张便签'),
                secondary: const Icon(Icons.push_pin_outlined),
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.trailing,
              ),
              const SizedBox(height: 18),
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
