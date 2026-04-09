import 'package:equatable/equatable.dart';

enum AiModelTaskType {
  llmChat('llm_chat'),
  llmPromptLab('llm_prompt_lab'),
  llmAgentChat('llm_agent_chat'),
  llmAskImage('llm_ask_image'),
  llmAskAudio('llm_ask_audio'),
  llmTinyGarden('llm_tiny_garden'),
  llmMobileActions('llm_mobile_actions');

  const AiModelTaskType(this.value);

  final String value;

  static AiModelTaskType? fromValue(String raw) {
    for (final item in AiModelTaskType.values) {
      if (item.value == raw) {
        return item;
      }
    }
    return null;
  }
}

class AiModelDefaultConfig extends Equatable {
  const AiModelDefaultConfig({
    required this.topK,
    required this.topP,
    required this.temperature,
    required this.maxTokens,
    required this.accelerators,
    this.maxContextLength,
    this.visionAccelerator,
  });

  final int topK;
  final double topP;
  final double temperature;
  final int maxTokens;
  final int? maxContextLength;
  final String accelerators;
  final String? visionAccelerator;

  factory AiModelDefaultConfig.fromMap(Map<String, dynamic> map) {
    return AiModelDefaultConfig(
      topK: (map['topK'] as num?)?.toInt() ?? 0,
      topP: (map['topP'] as num?)?.toDouble() ?? 0,
      temperature: (map['temperature'] as num?)?.toDouble() ?? 0,
      maxTokens: (map['maxTokens'] as num?)?.toInt() ?? 1024,
      maxContextLength: (map['maxContextLength'] as num?)?.toInt(),
      accelerators: (map['accelerators'] as String?) ?? 'cpu',
      visionAccelerator: map['visionAccelerator'] as String?,
    );
  }

  @override
  List<Object?> get props => [
        topK,
        topP,
        temperature,
        maxTokens,
        maxContextLength,
        accelerators,
        visionAccelerator,
      ];
}

class AiModelCatalogItem extends Equatable {
  const AiModelCatalogItem({
    required this.name,
    required this.modelId,
    required this.modelFile,
    required this.description,
    required this.sizeInBytes,
    required this.minDeviceMemoryInGb,
    required this.commitHash,
    required this.llmSupportImage,
    required this.llmSupportAudio,
    required this.llmSupportThinking,
    required this.defaultConfig,
    required this.taskTypes,
    required this.bestForTaskTypes,
  });

  final String name;
  final String modelId;
  final String modelFile;
  final String description;
  final int sizeInBytes;
  final int minDeviceMemoryInGb;
  final String? commitHash;
  final bool llmSupportImage;
  final bool llmSupportAudio;
  final bool llmSupportThinking;
  final AiModelDefaultConfig defaultConfig;
  final List<AiModelTaskType> taskTypes;
  final List<AiModelTaskType> bestForTaskTypes;

  bool get supportsImage => llmSupportImage;
  bool get supportsAudio => llmSupportAudio;
  bool get supportsThinking => llmSupportThinking;

  bool supportsTask(AiModelTaskType taskType) {
    return taskTypes.contains(taskType);
  }

  String buildDownloadUrl() {
    final ref =
        (commitHash?.trim().isNotEmpty ?? false) ? commitHash!.trim() : 'main';
    return 'https://huggingface.co/$modelId/resolve/$ref/$modelFile?download=true';
  }

  String sizeLabel() {
    const units = <String>['B', 'KB', 'MB', 'GB'];
    var unitIndex = 0;
    var value = sizeInBytes.toDouble();

    while (value >= 1024 && unitIndex < units.length - 1) {
      value /= 1024;
      unitIndex++;
    }

    final decimals = unitIndex == 0 || value >= 100 ? 0 : 1;
    return '${value.toStringAsFixed(decimals)} ${units[unitIndex]}';
  }

  factory AiModelCatalogItem.fromMap(Map<String, dynamic> map) {
    final taskRaw = map['taskTypes'] as List<dynamic>? ?? const [];
    final bestForRaw = map['bestForTaskTypes'] as List<dynamic>? ?? const [];

    return AiModelCatalogItem(
      name: (map['name'] as String?) ?? '',
      modelId: (map['modelId'] as String?) ?? '',
      modelFile: (map['modelFile'] as String?) ?? '',
      description: (map['description'] as String?) ?? '',
      sizeInBytes: (map['sizeInBytes'] as num?)?.toInt() ?? 0,
      minDeviceMemoryInGb: (map['minDeviceMemoryInGb'] as num?)?.toInt() ?? 0,
      commitHash: map['commitHash'] as String?,
      llmSupportImage: (map['llmSupportImage'] as bool?) ?? false,
      llmSupportAudio: (map['llmSupportAudio'] as bool?) ?? false,
      llmSupportThinking: (map['llmSupportThinking'] as bool?) ?? false,
      defaultConfig: AiModelDefaultConfig.fromMap(
        (map['defaultConfig'] as Map?)?.cast<String, dynamic>() ??
            const <String, dynamic>{},
      ),
      taskTypes: taskRaw
          .map((item) => AiModelTaskType.fromValue('$item'))
          .whereType<AiModelTaskType>()
          .toList(growable: false),
      bestForTaskTypes: bestForRaw
          .map((item) => AiModelTaskType.fromValue('$item'))
          .whereType<AiModelTaskType>()
          .toList(growable: false),
    );
  }

  @override
  List<Object?> get props => [
        name,
        modelId,
        modelFile,
        description,
        sizeInBytes,
        minDeviceMemoryInGb,
        commitHash,
        llmSupportImage,
        llmSupportAudio,
        llmSupportThinking,
        defaultConfig,
        taskTypes,
        bestForTaskTypes,
      ];
}
