import 'dart:convert';

import 'package:equatable/equatable.dart';

enum ChatRole { system, user, assistant, tool }

class ChatSession extends Equatable {
  const ChatSession({
    required this.id,
    required this.title,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String title;
  final DateTime createdAt;
  final DateTime updatedAt;

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'title': title,
      'createdAt': createdAt.millisecondsSinceEpoch,
      'updatedAt': updatedAt.millisecondsSinceEpoch,
    };
  }

  factory ChatSession.fromMap(Map<String, dynamic> map) {
    return ChatSession(
      id: map['id'] as String,
      title: map['title'] as String,
      createdAt: DateTime.fromMillisecondsSinceEpoch(map['createdAt'] as int),
      updatedAt: DateTime.fromMillisecondsSinceEpoch(map['updatedAt'] as int),
    );
  }

  @override
  List<Object?> get props => [id, title, createdAt, updatedAt];
}

class ChatMessage extends Equatable {
  const ChatMessage({
    required this.id,
    required this.sessionId,
    required this.role,
    required this.content,
    required this.createdAt,
    this.metadata,
  });

  final String id;
  final String sessionId;
  final ChatRole role;
  final String content;
  final DateTime createdAt;
  final Map<String, dynamic>? metadata;

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'sessionId': sessionId,
      'role': role.name,
      'content': content,
      'createdAt': createdAt.millisecondsSinceEpoch,
      'metadataJson': metadata == null ? null : jsonEncode(metadata),
    };
  }

  factory ChatMessage.fromMap(Map<String, dynamic> map) {
    final metadataJson = map['metadataJson'] as String?;

    return ChatMessage(
      id: map['id'] as String,
      sessionId: map['sessionId'] as String,
      role: ChatRole.values.firstWhere(
        (value) => value.name == map['role'],
        orElse: () => ChatRole.assistant,
      ),
      content: map['content'] as String,
      createdAt: DateTime.fromMillisecondsSinceEpoch(map['createdAt'] as int),
      metadata: metadataJson == null || metadataJson.isEmpty
          ? null
          : jsonDecode(metadataJson) as Map<String, dynamic>,
    );
  }

  @override
  List<Object?> get props =>
      [id, sessionId, role, content, createdAt, metadata];
}

class AiToolCall extends Equatable {
  const AiToolCall({
    required this.name,
    required this.arguments,
  });

  final String name;
  final Map<String, dynamic> arguments;

  Map<String, dynamic> toMap() => {
        'name': name,
        'arguments': arguments,
      };

  factory AiToolCall.fromMap(Map<String, dynamic> map) {
    return AiToolCall(
      name: map['name'] as String,
      arguments: (map['arguments'] as Map<Object?, Object?>)
          .map((key, value) => MapEntry('$key', value)),
    );
  }

  @override
  List<Object?> get props => [name, arguments];
}

enum ChatAttachmentType { image, audio }

class ChatAttachment extends Equatable {
  const ChatAttachment({
    required this.id,
    required this.type,
    required this.path,
    required this.fileName,
    required this.sizeBytes,
    required this.createdAt,
    this.mimeType,
    this.durationMs,
    this.extractedText,
  });

  final String id;
  final ChatAttachmentType type;
  final String path;
  final String fileName;
  final int sizeBytes;
  final DateTime createdAt;
  final String? mimeType;
  final int? durationMs;
  final String? extractedText;

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'type': type.name,
      'path': path,
      'fileName': fileName,
      'sizeBytes': sizeBytes,
      'createdAt': createdAt.millisecondsSinceEpoch,
      'mimeType': mimeType,
      'durationMs': durationMs,
      'extractedText': extractedText,
    };
  }

  factory ChatAttachment.fromMap(Map<String, dynamic> map) {
    return ChatAttachment(
      id: map['id'] as String,
      type: ChatAttachmentType.values.firstWhere(
        (item) => item.name == map['type'],
        orElse: () => ChatAttachmentType.image,
      ),
      path: map['path'] as String,
      fileName: map['fileName'] as String? ?? '',
      sizeBytes: (map['sizeBytes'] as num?)?.toInt() ?? 0,
      createdAt: DateTime.fromMillisecondsSinceEpoch(
        (map['createdAt'] as num?)?.toInt() ?? 0,
      ),
      mimeType: map['mimeType'] as String?,
      durationMs: (map['durationMs'] as num?)?.toInt(),
      extractedText: map['extractedText'] as String?,
    );
  }

  ChatAttachment copyWith({
    String? extractedText,
  }) {
    return ChatAttachment(
      id: id,
      type: type,
      path: path,
      fileName: fileName,
      sizeBytes: sizeBytes,
      createdAt: createdAt,
      mimeType: mimeType,
      durationMs: durationMs,
      extractedText: extractedText ?? this.extractedText,
    );
  }

  @override
  List<Object?> get props => [
        id,
        type,
        path,
        fileName,
        sizeBytes,
        createdAt,
        mimeType,
        durationMs,
        extractedText,
      ];
}

class ToolCallAuditRecord extends Equatable {
  const ToolCallAuditRecord({
    required this.id,
    this.sessionId,
    required this.toolName,
    required this.parameters,
    required this.confirmed,
    required this.executed,
    this.result,
    required this.createdAt,
  });

  final String id;
  final String? sessionId;
  final String toolName;
  final Map<String, dynamic> parameters;
  final bool confirmed;
  final bool executed;
  final Map<String, dynamic>? result;
  final DateTime createdAt;

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'sessionId': sessionId,
      'toolName': toolName,
      'parametersJson': jsonEncode(parameters),
      'confirmed': confirmed ? 1 : 0,
      'executed': executed ? 1 : 0,
      'resultJson': result == null ? null : jsonEncode(result),
      'createdAt': createdAt.millisecondsSinceEpoch,
    };
  }

  factory ToolCallAuditRecord.fromMap(Map<String, dynamic> map) {
    final parametersJson = map['parametersJson'] as String?;
    final resultJson = map['resultJson'] as String?;

    return ToolCallAuditRecord(
      id: map['id'] as String,
      sessionId: map['sessionId'] as String?,
      toolName: map['toolName'] as String,
      parameters: parametersJson == null || parametersJson.isEmpty
          ? <String, dynamic>{}
          : jsonDecode(parametersJson) as Map<String, dynamic>,
      confirmed: (map['confirmed'] as int? ?? 0) == 1,
      executed: (map['executed'] as int? ?? 0) == 1,
      result: resultJson == null || resultJson.isEmpty
          ? null
          : jsonDecode(resultJson) as Map<String, dynamic>,
      createdAt: DateTime.fromMillisecondsSinceEpoch(map['createdAt'] as int),
    );
  }

  @override
  List<Object?> get props => [
        id,
        sessionId,
        toolName,
        parameters,
        confirmed,
        executed,
        result,
        createdAt,
      ];
}
