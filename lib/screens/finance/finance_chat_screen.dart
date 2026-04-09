import 'dart:async';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:record/record.dart';

import '../../models/ai_chat.dart';
import '../../providers/finance_chat_provider.dart';
import '../../providers/settings_provider.dart';
import '../more/settings_screen.dart';

class FinanceChatScreen extends StatefulWidget {
  const FinanceChatScreen({super.key});

  @override
  State<FinanceChatScreen> createState() => _FinanceChatScreenState();
}

class _FinanceChatScreenState extends State<FinanceChatScreen> {
  final TextEditingController _controller = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final ImagePicker _imagePicker = ImagePicker();
  final AudioRecorder _audioRecorder = AudioRecorder();

  Timer? _recordingTicker;
  bool _recording = false;
  Duration _recordingDuration = Duration.zero;
  DateTime? _recordingStartedAt;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<FinanceChatProvider>().initialize();
    });
  }

  @override
  void dispose() {
    _recordingTicker?.cancel();
    _audioRecorder.dispose();
    _controller.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<FinanceChatProvider>();
    final settings = context.watch<SettingsProvider>().settings;
    final aiEnabled = settings.aiFeaturesEnabled;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Assistente Financeiro IA Local'),
        actions: [
          if (provider.error != null)
            IconButton(
              tooltip: 'Limpar erro',
              onPressed: () => context.read<FinanceChatProvider>().clearError(),
              icon: const Icon(Icons.clear_all_outlined),
            ),
        ],
      ),
      body: Column(
        children: [
          _LocalModelCard(
            enabled: aiEnabled,
            nativeAvailable: provider.nativeAvailable,
            modelReady: provider.modelReady,
            loading: provider.loading,
            modelPath: provider.modelPath,
            backend: provider.backend,
            selectedModelName: provider.selectedModel?.name,
            selectedModelId: provider.selectedModel?.modelId,
            supportsImage: provider.selectedModelSupportsImage,
            supportsAudio: provider.selectedModelSupportsAudio,
            supportsThinking: provider.selectedModelSupportsThinking,
            thinkingModeEnabled: provider.thinkingModeEnabled,
            onPickModel: _pickModelFile,
            onInitModel: () =>
                context.read<FinanceChatProvider>().initializeLocalModel(),
            onBackendChanged: (value) =>
                context.read<FinanceChatProvider>().setBackend(value),
            onThinkingModeChanged: (enabled) => context
                .read<FinanceChatProvider>()
                .setThinkingModeEnabled(enabled),
          ),
          if (!aiEnabled)
            _AiDisabledBanner(
              onOpenSettings: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const SettingsScreen(),
                  ),
                );
              },
            ),
          const _DisclaimerCard(
            text: FinanceChatProvider.educationalDisclaimer,
          ),
          if (provider.error != null)
            _ErrorBanner(
              message: provider.error!,
              onClose: () => context.read<FinanceChatProvider>().clearError(),
            ),
          if (provider.pendingToolCalls.isNotEmpty)
            _PendingActionsPanel(
              toolCallsCount: provider.pendingToolCalls.length,
            ),
          Expanded(
            child: Container(
              margin: const EdgeInsets.fromLTRB(12, 8, 12, 8),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                color: Theme.of(context)
                    .colorScheme
                    .surfaceContainerLowest
                    .withValues(alpha: 0.6),
                border: Border.all(
                  color: Theme.of(context).colorScheme.outlineVariant,
                ),
              ),
              child: ListView.builder(
                controller: _scrollController,
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                itemCount: provider.messages.length,
                itemBuilder: (context, index) {
                  final message = provider.messages[index];
                  final isUser = message.role.name == 'user';
                  final attachments = _messageAttachments(message);
                  return Align(
                    alignment:
                        isUser ? Alignment.centerRight : Alignment.centerLeft,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 340),
                      child: Card(
                        color: isUser
                            ? Theme.of(context).colorScheme.primaryContainer
                            : Theme.of(context).colorScheme.surfaceContainer,
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(message.content),
                              if (attachments.isNotEmpty) ...[
                                const SizedBox(height: 8),
                                ...attachments.map(
                                  (attachment) => Padding(
                                    padding: const EdgeInsets.only(bottom: 6),
                                    child: _MessageAttachmentTile(
                                      attachment: attachment,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
          if (provider.pendingToolCalls.isNotEmpty)
            SizedBox(
              height: 162,
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                itemCount: provider.pendingToolCalls.length,
                itemBuilder: (context, index) {
                  final tool = provider.pendingToolCalls[index];
                  return SizedBox(
                    width: 280,
                    child: Card(
                      child: Padding(
                        padding: const EdgeInsets.all(10),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const Icon(Icons.build_circle_outlined,
                                    size: 18),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    tool.name,
                                    style:
                                        Theme.of(context).textTheme.titleSmall,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Expanded(
                              child: SingleChildScrollView(
                                child: Text(
                                  tool.arguments.entries
                                      .map((entry) =>
                                          '${entry.key}: ${entry.value}')
                                      .join('\n'),
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ),
                            ),
                            const SizedBox(height: 6),
                            Row(
                              children: [
                                Expanded(
                                  child: OutlinedButton(
                                    onPressed: provider.loading
                                        ? null
                                        : () => context
                                            .read<FinanceChatProvider>()
                                            .rejectToolCall(index),
                                    child: const Text('Cancelar'),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: FilledButton(
                                    onPressed: provider.loading
                                        ? null
                                        : () => context
                                            .read<FinanceChatProvider>()
                                            .confirmToolCall(index),
                                    child: const Text('Confirmar'),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          if (provider.composerAttachments.isNotEmpty)
            SizedBox(
              height: 74,
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 6),
                itemCount: provider.composerAttachments.length,
                itemBuilder: (context, index) {
                  final attachment = provider.composerAttachments[index];
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: _ComposerAttachmentChip(
                      attachment: attachment,
                      onRemove: () => context
                          .read<FinanceChatProvider>()
                          .removeComposerAttachment(attachment.id),
                    ),
                  );
                },
              ),
            ),
          if (_recording)
            Container(
              width: double.infinity,
              margin: const EdgeInsets.fromLTRB(12, 0, 12, 8),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.errorContainer,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.mic,
                    color: Theme.of(context).colorScheme.onErrorContainer,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Gravando audio: ${_formatDuration(_recordingDuration)}',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onErrorContainer,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: _stopAudioRecording,
                    child: const Text('Parar'),
                  ),
                ],
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            child: Row(
              children: [
                IconButton(
                  tooltip: 'Anexar imagem',
                  onPressed:
                      provider.loading || !provider.modelReady || !aiEnabled
                          ? null
                          : _openAttachMenu,
                  icon: const Icon(Icons.attach_file),
                ),
                IconButton(
                  tooltip: _recording ? 'Parar gravacao' : 'Gravar audio',
                  onPressed:
                      provider.loading || !provider.modelReady || !aiEnabled
                          ? null
                          : _toggleAudioRecording,
                  icon: Icon(_recording ? Icons.stop_circle : Icons.mic_none),
                ),
                Expanded(
                  child: TextField(
                    controller: _controller,
                    minLines: 1,
                    maxLines: 4,
                    decoration: InputDecoration(
                      hintText: !aiEnabled
                          ? 'Ative as funcoes de IA em Configuracoes'
                          : provider.modelReady
                              ? 'Texto, imagem e audio para analise financeira...'
                              : 'Inicialize o modelo local para conversar',
                    ),
                    enabled:
                        aiEnabled && provider.modelReady && !provider.loading,
                    onSubmitted: (_) {
                      if (aiEnabled) {
                        _send();
                      }
                    },
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  onPressed:
                      provider.loading || !provider.modelReady || !aiEnabled
                          ? null
                          : _send,
                  icon: provider.loading
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.send),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _pickModelFile() async {
    final result = await FilePicker.platform.pickFiles(
      allowMultiple: false,
      type: FileType.custom,
      allowedExtensions: const ['litertlm'],
    );

    if (!mounted) {
      return;
    }

    final filePath = result?.files.single.path;
    if (filePath == null || filePath.trim().isEmpty) {
      return;
    }

    final file = File(filePath);
    if (!await file.exists()) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Arquivo selecionado nao encontrado no dispositivo.'),
        ),
      );
      return;
    }

    if (!mounted) {
      return;
    }

    await context.read<FinanceChatProvider>().setModelPath(file.path);

    if (!mounted) {
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Modelo local selecionado.')),
    );
  }

  Future<void> _openAttachMenu() async {
    final selected = await showModalBottomSheet<String>(
      context: context,
      builder: (context) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.photo_library_outlined),
                title: const Text('Imagem da galeria'),
                onTap: () => Navigator.of(context).pop('gallery'),
              ),
              ListTile(
                leading: const Icon(Icons.photo_camera_outlined),
                title: const Text('Tirar foto'),
                onTap: () => Navigator.of(context).pop('camera'),
              ),
            ],
          ),
        );
      },
    );

    if (!mounted || selected == null) {
      return;
    }

    switch (selected) {
      case 'gallery':
        await _pickImageFromGallery();
        break;
      case 'camera':
        await _captureImage();
        break;
      default:
        break;
    }
  }

  Future<void> _pickImageFromGallery() async {
    final file = await _imagePicker.pickImage(source: ImageSource.gallery);
    if (!mounted || file == null) {
      return;
    }

    await context.read<FinanceChatProvider>().addImageAttachment(file.path);
    if (!mounted) {
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Imagem anexada ao chat.')),
    );
  }

  Future<void> _captureImage() async {
    final file = await _imagePicker.pickImage(source: ImageSource.camera);
    if (!mounted || file == null) {
      return;
    }

    await context.read<FinanceChatProvider>().addImageAttachment(file.path);
    if (!mounted) {
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Foto anexada ao chat.')),
    );
  }

  Future<void> _toggleAudioRecording() async {
    if (_recording) {
      await _stopAudioRecording();
      return;
    }
    await _startAudioRecording();
  }

  Future<void> _startAudioRecording() async {
    final permission = await _audioRecorder.hasPermission();
    if (!permission) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Permissao de microfone negada.')),
      );
      return;
    }

    final docsDir = await getApplicationDocumentsDirectory();
    final audioDir = Directory(p.join(docsDir.path, 'ai_audio'));
    if (!await audioDir.exists()) {
      await audioDir.create(recursive: true);
    }

    final now = DateTime.now();
    final filePath =
        p.join(audioDir.path, 'audio_${now.millisecondsSinceEpoch}.m4a');

    await _audioRecorder.start(
      const RecordConfig(
        encoder: AudioEncoder.aacLc,
        bitRate: 128000,
        sampleRate: 16000,
      ),
      path: filePath,
    );

    if (!mounted) {
      return;
    }

    setState(() {
      _recording = true;
      _recordingStartedAt = now;
      _recordingDuration = Duration.zero;
    });

    _recordingTicker?.cancel();
    _recordingTicker = Timer.periodic(const Duration(seconds: 1), (_) {
      final startedAt = _recordingStartedAt;
      if (!mounted || startedAt == null) {
        return;
      }
      setState(() {
        _recordingDuration = DateTime.now().difference(startedAt);
      });
    });
  }

  Future<void> _stopAudioRecording() async {
    final path = await _audioRecorder.stop();
    _recordingTicker?.cancel();
    _recordingTicker = null;

    if (mounted) {
      setState(() {
        _recording = false;
        _recordingStartedAt = null;
      });
    }

    if (path == null || path.trim().isEmpty || !mounted) {
      return;
    }

    await context.read<FinanceChatProvider>().addAudioAttachment(
          path,
          durationMs: _recordingDuration.inMilliseconds,
        );

    if (!mounted) {
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Audio anexado ao chat.')),
    );
  }

  Future<void> _send() async {
    final text = _controller.text.trim();
    final provider = context.read<FinanceChatProvider>();
    if (text.isEmpty && provider.composerAttachments.isEmpty) {
      return;
    }

    _controller.clear();
    await provider.sendUserMessage(text);

    if (!_scrollController.hasClients) {
      return;
    }

    await Future<void>.delayed(const Duration(milliseconds: 120));
    if (mounted) {
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
      );
    }
  }

  List<ChatAttachment> _messageAttachments(ChatMessage message) {
    final metadata = message.metadata;
    if (metadata == null) {
      return const <ChatAttachment>[];
    }

    final raw = metadata['attachments'];
    if (raw is! List) {
      return const <ChatAttachment>[];
    }

    final parsed = <ChatAttachment>[];
    for (final item in raw) {
      if (item is Map) {
        parsed.add(ChatAttachment.fromMap(item.cast<String, dynamic>()));
      }
    }
    return parsed;
  }

  String _formatDuration(Duration duration) {
    final minutes = duration.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = duration.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }
}

class _LocalModelCard extends StatelessWidget {
  const _LocalModelCard({
    required this.enabled,
    required this.nativeAvailable,
    required this.modelReady,
    required this.loading,
    required this.modelPath,
    required this.backend,
    required this.selectedModelName,
    required this.selectedModelId,
    required this.supportsImage,
    required this.supportsAudio,
    required this.supportsThinking,
    required this.thinkingModeEnabled,
    required this.onPickModel,
    required this.onInitModel,
    required this.onBackendChanged,
    required this.onThinkingModeChanged,
  });

  final bool enabled;
  final bool nativeAvailable;
  final bool modelReady;
  final bool loading;
  final String modelPath;
  final String backend;
  final String? selectedModelName;
  final String? selectedModelId;
  final bool supportsImage;
  final bool supportsAudio;
  final bool supportsThinking;
  final bool thinkingModeEnabled;
  final VoidCallback onPickModel;
  final VoidCallback onInitModel;
  final ValueChanged<String> onBackendChanged;
  final ValueChanged<bool> onThinkingModeChanged;

  @override
  Widget build(BuildContext context) {
    final runtimeText = !enabled
        ? 'Desativado em Configuracoes'
        : !nativeAvailable
            ? 'Indisponivel (requer Android 12+)'
            : modelReady
                ? 'Ativo (inferencia local real)'
                : 'Disponivel (modelo nao inicializado)';

    final runtimeColor = !enabled
        ? Theme.of(context).colorScheme.outline
        : !nativeAvailable
            ? Theme.of(context).colorScheme.error
            : modelReady
                ? Theme.of(context).colorScheme.primary
                : Theme.of(context).colorScheme.tertiary;

    return Card(
      margin: const EdgeInsets.fromLTRB(12, 10, 12, 6),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.memory_outlined),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Runtime de IA local',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(99),
                    color: runtimeColor.withValues(alpha: 0.12),
                  ),
                  child: Text(
                    runtimeText,
                    style: TextStyle(color: runtimeColor),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              modelPath.trim().isEmpty
                  ? 'Modelo: nenhum arquivo selecionado'
                  : 'Modelo: $modelPath',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 6),
            Text(
              selectedModelName == null
                  ? 'Catalogo: selecione um modelo em Configuracoes'
                  : 'Catalogo: $selectedModelName',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodySmall,
            ),
            if (selectedModelId != null) ...[
              const SizedBox(height: 2),
              Text(
                selectedModelId!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.labelSmall,
              ),
            ],
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<String>(
                    value: backend,
                    decoration: const InputDecoration(
                      labelText: 'Backend',
                    ),
                    items: const [
                      DropdownMenuItem(value: 'gpu', child: Text('GPU')),
                      DropdownMenuItem(value: 'cpu', child: Text('CPU')),
                      DropdownMenuItem(value: 'npu', child: Text('NPU')),
                    ],
                    onChanged: !enabled || loading || modelReady
                        ? null
                        : (value) {
                            if (value != null) {
                              onBackendChanged(value);
                            }
                          },
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: !enabled || loading ? null : onPickModel,
                    icon: const Icon(Icons.file_open_outlined),
                    label: const Text('Selecionar .litertlm'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _FeatureBadge(label: 'Imagem', enabled: supportsImage),
                _FeatureBadge(label: 'Audio', enabled: supportsAudio),
                _FeatureBadge(label: 'Thinking', enabled: supportsThinking),
              ],
            ),
            const SizedBox(height: 4),
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              title: const Text('Thinking mode'),
              subtitle: const Text(
                  'Mostra resposta com raciocinio em etapas curtas.'),
              value: thinkingModeEnabled,
              onChanged: !enabled || loading || !supportsThinking
                  ? null
                  : onThinkingModeChanged,
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: !enabled || loading ? null : onInitModel,
                icon: loading
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.play_circle_outline),
                label: Text(modelReady
                    ? 'Reinicializar modelo local'
                    : 'Inicializar modelo local'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FeatureBadge extends StatelessWidget {
  const _FeatureBadge({required this.label, required this.enabled});

  final String label;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final color = enabled
        ? Theme.of(context).colorScheme.primary
        : Theme.of(context).colorScheme.outline;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(999),
        color: color.withValues(alpha: 0.12),
      ),
      child: Text(
        label,
        style: TextStyle(color: color),
      ),
    );
  }
}

class _ComposerAttachmentChip extends StatelessWidget {
  const _ComposerAttachmentChip({
    required this.attachment,
    required this.onRemove,
  });

  final ChatAttachment attachment;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final icon = attachment.type == ChatAttachmentType.image
        ? Icons.image_outlined
        : Icons.audio_file_outlined;

    return Container(
      constraints: const BoxConstraints(maxWidth: 220),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        color: Theme.of(context).colorScheme.surfaceContainerHigh,
      ),
      child: Row(
        children: [
          Icon(icon, size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  attachment.fileName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelLarge,
                ),
                Text(
                  _formatBytes(attachment.sizeBytes),
                  style: Theme.of(context).textTheme.labelSmall,
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: onRemove,
            icon: const Icon(Icons.close),
            iconSize: 16,
            visualDensity: VisualDensity.compact,
          ),
        ],
      ),
    );
  }
}

class _MessageAttachmentTile extends StatelessWidget {
  const _MessageAttachmentTile({required this.attachment});

  final ChatAttachment attachment;

  @override
  Widget build(BuildContext context) {
    final exists = File(attachment.path).existsSync();
    final isImage = attachment.type == ChatAttachmentType.image;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                isImage ? Icons.image_outlined : Icons.audio_file_outlined,
                size: 16,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  attachment.fileName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelMedium,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            exists
                ? _formatBytes(attachment.sizeBytes)
                : 'Arquivo nao encontrado neste dispositivo',
            style: Theme.of(context).textTheme.labelSmall,
          ),
          if (isImage && exists) ...[
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image.file(
                File(attachment.path),
                height: 96,
                width: double.infinity,
                fit: BoxFit.cover,
              ),
            ),
          ],
          if (attachment.extractedText != null &&
              attachment.extractedText!.trim().isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              'OCR: ${attachment.extractedText!}',
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelSmall,
            ),
          ],
        ],
      ),
    );
  }
}

String _formatBytes(int bytes) {
  const units = <String>['B', 'KB', 'MB', 'GB'];
  var value = bytes.toDouble();
  var unitIndex = 0;

  while (value >= 1024 && unitIndex < units.length - 1) {
    value /= 1024;
    unitIndex++;
  }

  final decimals = unitIndex == 0 || value >= 100 ? 0 : 1;
  return '${value.toStringAsFixed(decimals)} ${units[unitIndex]}';
}

class _AiDisabledBanner extends StatelessWidget {
  const _AiDisabledBanner({required this.onOpenSettings});

  final VoidCallback onOpenSettings;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 6),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.secondaryContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          const Icon(Icons.info_outline),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'As funcoes de IA estao desativadas. Ative em Configuracoes para usar o assistente.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
          TextButton(
            onPressed: onOpenSettings,
            child: const Text('Abrir'),
          ),
        ],
      ),
    );
  }
}

class _DisclaimerCard extends StatelessWidget {
  const _DisclaimerCard({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 6),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(text, style: Theme.of(context).textTheme.bodySmall),
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({
    required this.message,
    required this.onClose,
  });

  final String message;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 6),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.errorContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(Icons.error_outline,
              color: Theme.of(context).colorScheme.onErrorContainer),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                color: Theme.of(context).colorScheme.onErrorContainer,
              ),
            ),
          ),
          IconButton(
            onPressed: onClose,
            icon: Icon(
              Icons.close,
              color: Theme.of(context).colorScheme.onErrorContainer,
            ),
          ),
        ],
      ),
    );
  }
}

class _PendingActionsPanel extends StatelessWidget {
  const _PendingActionsPanel({required this.toolCallsCount});

  final int toolCallsCount;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 6),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.tertiaryContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        '$toolCallsCount acao(oes) aguardando confirmacao manual.',
        style: Theme.of(context).textTheme.bodyMedium,
      ),
    );
  }
}
