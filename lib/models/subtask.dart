import 'package:equatable/equatable.dart';

class Subtask extends Equatable {
  const Subtask({
    required this.id,
    required this.title,
    required this.isDone,
  });

  final String id;
  final String title;
  final bool isDone;

  Subtask copyWith({
    String? id,
    String? title,
    bool? isDone,
  }) {
    return Subtask(
      id: id ?? this.id,
      title: title ?? this.title,
      isDone: isDone ?? this.isDone,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'title': title,
      'isDone': isDone ? 1 : 0,
    };
  }

  factory Subtask.fromMap(Map<String, dynamic> map) {
    return Subtask(
      id: map['id'] as String,
      title: map['title'] as String,
      isDone: (map['isDone'] as int? ?? 0) == 1,
    );
  }

  @override
  List<Object?> get props => [id, title, isDone];
}
