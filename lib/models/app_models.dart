enum NoteColor { butter, rose, mint, sky, lavender }

class NoteItem {
  const NoteItem({
    required this.id,
    required this.title,
    required this.content,
    required this.updatedAt,
    this.color = NoteColor.butter,
    this.isPinned = false,
    this.version = 0,
  });

  final String id;
  final String title;
  final String content;
  final DateTime updatedAt;
  final NoteColor color;
  final bool isPinned;
  final int version;

  NoteItem copyWith({
    String? title,
    String? content,
    DateTime? updatedAt,
    NoteColor? color,
    bool? isPinned,
    int? version,
  }) {
    return NoteItem(
      id: id,
      title: title ?? this.title,
      content: content ?? this.content,
      updatedAt: updatedAt ?? this.updatedAt,
      color: color ?? this.color,
      isPinned: isPinned ?? this.isPinned,
      version: version ?? this.version,
    );
  }

  Map<String, Object?> toJson() => {
    'id': id,
    'title': title,
    'content': content,
    'updatedAt': updatedAt.toIso8601String(),
    'color': color.name,
    'isPinned': isPinned,
    'version': version,
  };

  factory NoteItem.fromJson(Map<String, Object?> json) {
    return NoteItem(
      id: json['id']! as String,
      title: json['title']! as String,
      content: json['content']! as String,
      updatedAt: DateTime.parse(json['updatedAt']! as String).toLocal(),
      color: NoteColor.values.firstWhere(
        (value) => value.name == json['color'],
        orElse: () => NoteColor.butter,
      ),
      isPinned: json['isPinned'] as bool? ?? false,
      version: json['version'] as int? ?? 0,
    );
  }
}

enum EventKind { countdown, anniversary }

class MomentEvent {
  const MomentEvent({
    required this.id,
    required this.title,
    required this.date,
    required this.kind,
    required this.icon,
    this.description = '',
    DateTime? updatedAt,
    this.version = 0,
  }) : updatedAt = updatedAt ?? date;

  final String id;
  final String title;
  final DateTime date;
  final EventKind kind;
  final String icon;
  final String description;
  final DateTime updatedAt;
  final int version;

  MomentEvent copyWith({
    String? title,
    DateTime? date,
    EventKind? kind,
    String? icon,
    String? description,
    DateTime? updatedAt,
    int? version,
  }) {
    return MomentEvent(
      id: id,
      title: title ?? this.title,
      date: date ?? this.date,
      kind: kind ?? this.kind,
      icon: icon ?? this.icon,
      description: description ?? this.description,
      updatedAt: updatedAt ?? this.updatedAt,
      version: version ?? this.version,
    );
  }

  Map<String, Object?> toJson() => {
    'id': id,
    'title': title,
    'date': date.toIso8601String(),
    'kind': kind.name,
    'icon': icon,
    'description': description,
    'updatedAt': updatedAt.toIso8601String(),
    'version': version,
  };

  factory MomentEvent.fromJson(Map<String, Object?> json) {
    return MomentEvent(
      id: json['id']! as String,
      title: json['title']! as String,
      date: DateTime.parse(json['date']! as String),
      kind: EventKind.values.firstWhere(
        (value) => value.name == json['kind'],
        orElse: () => EventKind.countdown,
      ),
      icon: json['icon'] as String? ?? '✨',
      description: json['description'] as String? ?? '',
      updatedAt:
          (DateTime.tryParse(json['updatedAt'] as String? ?? '') ??
                  DateTime.parse(json['date']! as String))
              .toLocal(),
      version: json['version'] as int? ?? 0,
    );
  }
}
