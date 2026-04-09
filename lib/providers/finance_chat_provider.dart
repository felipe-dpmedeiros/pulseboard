import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../database/ai_chat_dao.dart';
import '../models/ai_chat.dart';
import '../models/ai_model_catalog.dart';
import '../models/budget.dart';
import '../models/investment.dart';
import '../models/transaction.dart';
import '../models/transaction_draft.dart';
import '../services/ai/local_ai_service.dart';
import '../services/ai/media_attachment_service.dart';
import 'finance_provider.dart';
import 'investment_provider.dart';
import 'settings_provider.dart';

class FinanceChatProvider extends ChangeNotifier {
  FinanceChatProvider({
    AiChatDao? aiChatDao,
    LocalAiService? localAiService,
    MediaAttachmentService? mediaAttachmentService,
    Uuid? uuid,
  })  : _aiChatDao = aiChatDao ?? const AiChatDao(),
        _localAiService = localAiService ?? const LocalAiService(),
        _mediaAttachmentService =
            mediaAttachmentService ?? const MediaAttachmentService(),
        _uuid = uuid ?? const Uuid();

  final AiChatDao _aiChatDao;
  final LocalAiService _localAiService;
  final MediaAttachmentService _mediaAttachmentService;
  final Uuid _uuid;

  FinanceProvider? _financeProvider;
  InvestmentProvider? _investmentProvider;
  SettingsProvider? _settingsProvider;

  bool _loading = false;
  bool _nativeAvailable = false;
  bool _modelReady = false;
  String _modelPath = '';
  String _backend = 'gpu';
  String? _error;
  ChatSession? _session;
  List<ChatMessage> _messages = <ChatMessage>[];
  List<AiToolCall> _pendingToolCalls = <AiToolCall>[];
  List<ChatAttachment> _composerAttachments = <ChatAttachment>[];
  bool _thinkingModeEnabled = false;

  static const String educationalDisclaimer =
      'Aviso: este assistente tem objetivo educacional e de organizacao financeira. '
      'Ele nao faz recomendacao direta de compra ou venda de ativos.';

  bool get loading => _loading;
  bool get nativeAvailable => _nativeAvailable;
  bool get modelReady => _modelReady;
  String get modelPath => _modelPath;
  String get backend => _backend;
  String? get error => _error;
  ChatSession? get session => _session;
  List<ChatMessage> get messages => List.unmodifiable(_messages);
  List<AiToolCall> get pendingToolCalls => List.unmodifiable(_pendingToolCalls);
  List<ChatAttachment> get composerAttachments =>
      List<ChatAttachment>.unmodifiable(_composerAttachments);
  bool get thinkingModeEnabled => _thinkingModeEnabled;
  AiModelCatalogItem? get selectedModel => _settingsProvider?.selectedAiModel;
  bool get selectedModelSupportsImage =>
      _settingsProvider?.selectedModelSupportsImage ?? false;
  bool get selectedModelSupportsAudio =>
      _settingsProvider?.selectedModelSupportsAudio ?? false;
  bool get selectedModelSupportsThinking =>
      _settingsProvider?.selectedModelSupportsThinking ?? false;

  static const _prefModelPath = 'localAi.modelPath';
  static const _prefBackend = 'localAi.backend';

  void bind(
    FinanceProvider financeProvider,
    InvestmentProvider investmentProvider,
    SettingsProvider settingsProvider,
  ) {
    _financeProvider = financeProvider;
    _investmentProvider = investmentProvider;
    _settingsProvider = settingsProvider;
  }

  Future<void> initialize() async {
    _loading = true;
    notifyListeners();

    try {
      final prefs = await SharedPreferences.getInstance();
      _modelPath = prefs.getString(_prefModelPath) ?? '';
      _backend = prefs.getString(_prefBackend) ?? 'gpu';

      final sessions = await _aiChatDao.getSessions(limit: 1);
      if (sessions.isNotEmpty) {
        _session = sessions.first;
        _messages = await _aiChatDao.getMessages(_session!.id);
      } else {
        final now = DateTime.now();
        _session = ChatSession(
          id: _uuid.v4(),
          title: 'Consultor Financeiro',
          createdAt: now,
          updatedAt: now,
        );
        await _aiChatDao.upsertSession(_session!);
        await _appendAssistantMessage(educationalDisclaimer, metadata: {
          'type': 'disclaimer',
        });
      }

      _nativeAvailable = await _localAiService.isAvailable();
      _modelReady = false;

      if (!selectedModelSupportsThinking) {
        _thinkingModeEnabled = false;
      }

      if (_nativeAvailable && _modelPath.trim().isNotEmpty) {
        final selected = selectedModel;
        _modelReady = await _localAiService.initializeModel(
          modelId: selected?.modelId ?? 'gemma-3n-e2b',
          modelPath: _modelPath,
          backend: _backend,
          maxTokens: selected?.defaultConfig.maxTokens ?? 1024,
        );
      }
    } catch (e) {
      _error = '$e';
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  Future<void> setModelPath(String path) async {
    _modelPath = path.trim();
    _modelReady = false;
    _error = null;

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefModelPath, _modelPath);
    await _settingsProvider?.setAiModelPath(_modelPath);
    notifyListeners();
  }

  Future<void> setBackend(String backend) async {
    _backend = backend.trim().isEmpty ? 'gpu' : backend.trim();
    _modelReady = false;

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefBackend, _backend);
    notifyListeners();
  }

  Future<void> initializeLocalModel() async {
    if (!_nativeAvailable) {
      _error = 'Este dispositivo nao suporta IA local (requer Android 12+).';
      notifyListeners();
      return;
    }

    if (_modelPath.trim().isEmpty) {
      _error = 'Selecione um arquivo .litertlm antes de inicializar.';
      notifyListeners();
      return;
    }

    _loading = true;
    _error = null;
    notifyListeners();

    try {
      final selected = selectedModel;
      _modelReady = await _localAiService.initializeModel(
        modelId: selected?.modelId ?? 'gemma-3n-e2b',
        modelPath: _modelPath,
        backend: _backend,
        maxTokens: selected?.defaultConfig.maxTokens ?? 1024,
      );

      if (!_modelReady) {
        _error = 'Falha ao inicializar o modelo local.';
      } else {
        await _appendAssistantMessage(
          'Modelo local inicializado com sucesso. Agora as respostas usam inferencia no dispositivo.',
          metadata: {
            'type': 'model_initialized',
            'backend': _backend,
            'modelId': selected?.modelId,
            'modelName': selected?.name,
          },
        );
      }
    } catch (e) {
      _modelReady = false;
      _error = '$e';
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  void clearError() {
    _error = null;
    notifyListeners();
  }

  Future<void> setThinkingModeEnabled(bool enabled) async {
    _thinkingModeEnabled = enabled;
    notifyListeners();
  }

  Future<void> addImageAttachment(String filePath) async {
    final trimmed = filePath.trim();
    if (trimmed.isEmpty) {
      return;
    }

    final file = File(trimmed);
    if (!await file.exists()) {
      _error = 'Imagem selecionada nao foi encontrada.';
      notifyListeners();
      return;
    }

    final stats = await file.stat();
    final attachment = ChatAttachment(
      id: _uuid.v4(),
      type: ChatAttachmentType.image,
      path: file.path,
      fileName: p.basename(file.path),
      sizeBytes: stats.size,
      createdAt: DateTime.now(),
      mimeType: 'image/*',
    );

    _composerAttachments = [..._composerAttachments, attachment];
    _error = null;
    notifyListeners();
  }

  Future<void> addAudioAttachment(
    String filePath, {
    int? durationMs,
  }) async {
    final trimmed = filePath.trim();
    if (trimmed.isEmpty) {
      return;
    }

    final file = File(trimmed);
    if (!await file.exists()) {
      _error = 'Audio gravado nao foi encontrado.';
      notifyListeners();
      return;
    }

    final stats = await file.stat();
    final attachment = ChatAttachment(
      id: _uuid.v4(),
      type: ChatAttachmentType.audio,
      path: file.path,
      fileName: p.basename(file.path),
      sizeBytes: stats.size,
      durationMs: durationMs,
      createdAt: DateTime.now(),
      mimeType: 'audio/*',
    );

    _composerAttachments = [..._composerAttachments, attachment];
    _error = null;
    notifyListeners();
  }

  void removeComposerAttachment(String attachmentId) {
    _composerAttachments = _composerAttachments
        .where((item) => item.id != attachmentId)
        .toList(growable: false);
    notifyListeners();
  }

  void clearComposerAttachments() {
    if (_composerAttachments.isEmpty) {
      return;
    }
    _composerAttachments = <ChatAttachment>[];
    notifyListeners();
  }

  Future<void> sendUserMessage(String content) async {
    final text = content.trim();
    final attachments = List<ChatAttachment>.from(_composerAttachments);
    if (text.isEmpty && attachments.isEmpty) {
      return;
    }

    if (_thinkingModeEnabled && !selectedModelSupportsThinking) {
      _thinkingModeEnabled = false;
    }

    if (_session == null) {
      await initialize();
    }

    final session = _session;
    if (session == null) {
      return;
    }

    if (!_nativeAvailable) {
      await _appendAssistantMessage(
        'IA local indisponivel neste dispositivo. Android 12+ e obrigatorio para este recurso.',
        metadata: {'type': 'local_ai_unavailable'},
      );
      notifyListeners();
      return;
    }

    if (!_modelReady) {
      await _appendAssistantMessage(
        'Modelo local ainda nao inicializado. Selecione um arquivo .litertlm e toque em "Inicializar modelo".',
        metadata: {'type': 'model_not_initialized'},
      );
      notifyListeners();
      return;
    }

    _loading = true;
    _error = null;
    notifyListeners();

    try {
      final enrichedAttachments = await _enrichAttachments(attachments);
      final prompt = _buildPrompt(
        text: text,
        attachments: enrichedAttachments,
      );

      final displayContent = text.isEmpty
          ? 'Mensagem enviada com ${enrichedAttachments.length} anexo(s).'
          : text;

      final userMessage = ChatMessage(
        id: _uuid.v4(),
        sessionId: session.id,
        role: ChatRole.user,
        content: displayContent,
        createdAt: DateTime.now(),
        metadata: {
          'attachments':
              enrichedAttachments.map((item) => item.toMap()).toList(),
          'thinkingMode': _thinkingModeEnabled,
        },
      );
      await _persistMessage(userMessage);

      final context = _buildContext(attachments: enrichedAttachments);
      final result = await _localAiService.generate(
        prompt: prompt,
        context: context,
        tools: _toolSpecs(),
        allowFallback: false,
      );

      _pendingToolCalls = result.toolCalls;

      final responseText = result.text.trim().isEmpty
          ? 'Posso ajudar a analisar seu fluxo financeiro, metas e investimentos de forma educacional.'
          : result.text;

      await _appendAssistantMessage(
        responseText,
        metadata: {
          'model': result.model,
          'attachments':
              enrichedAttachments.map((item) => item.toMap()).toList(),
          'thinkingMode': _thinkingModeEnabled,
          'pendingTools':
              _pendingToolCalls.map((item) => item.toMap()).toList(),
        },
      );

      if (_pendingToolCalls.isNotEmpty) {
        await _appendAssistantMessage(
          'Identifiquei ${_pendingToolCalls.length} acao(oes). Confirme para executar dentro do app.',
          metadata: {'type': 'tool_confirmation_required'},
        );
      }

      _composerAttachments = <ChatAttachment>[];
    } catch (e) {
      _error = '$e';
      await _appendAssistantMessage(
        'Nao consegui processar sua solicitacao agora. Tente novamente em instantes.',
      );
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  Future<void> rejectToolCall(int index) async {
    if (index < 0 || index >= _pendingToolCalls.length) {
      return;
    }

    final tool = _pendingToolCalls[index];
    await _aiChatDao.addToolAudit(
      ToolCallAuditRecord(
        id: _uuid.v4(),
        sessionId: _session?.id,
        toolName: tool.name,
        parameters: tool.arguments,
        confirmed: false,
        executed: false,
        createdAt: DateTime.now(),
      ),
    );

    _removePendingToolCall(index, tool);

    await _appendAssistantMessage('Acao ${tool.name} cancelada pelo usuario.');
    notifyListeners();
  }

  Future<void> confirmToolCall(int index) async {
    if (index < 0 || index >= _pendingToolCalls.length) {
      return;
    }

    final tool = _pendingToolCalls[index];
    final result = await _executeToolCall(tool);

    await _aiChatDao.addToolAudit(
      ToolCallAuditRecord(
        id: _uuid.v4(),
        sessionId: _session?.id,
        toolName: tool.name,
        parameters: tool.arguments,
        confirmed: true,
        executed: result['success'] == true,
        result: result,
        createdAt: DateTime.now(),
      ),
    );

    _removePendingToolCall(index, tool);

    final summary = result['message'] as String? ?? 'Acao processada.';
    await _appendAssistantMessage(summary, metadata: {'toolResult': result});
    notifyListeners();
  }

  void _removePendingToolCall(int preferredIndex, AiToolCall tool) {
    final updated = List<AiToolCall>.from(_pendingToolCalls);

    if (preferredIndex >= 0 &&
        preferredIndex < updated.length &&
        identical(updated[preferredIndex], tool)) {
      updated.removeAt(preferredIndex);
      _pendingToolCalls = updated;
      return;
    }

    for (int i = 0; i < updated.length; i++) {
      if (identical(updated[i], tool)) {
        updated.removeAt(i);
        _pendingToolCalls = updated;
        return;
      }
    }

    if (preferredIndex >= 0 && preferredIndex < updated.length) {
      updated.removeAt(preferredIndex);
      _pendingToolCalls = updated;
    }
  }

  Future<Map<String, dynamic>> _executeToolCall(AiToolCall tool) async {
    final finance = _financeProvider;
    final investment = _investmentProvider;

    if (finance == null || investment == null) {
      return {
        'success': false,
        'message': 'Dependencias de dados ainda nao estao prontas.',
      };
    }

    switch (tool.name) {
      case 'addExpense':
        return _execAddTransaction(
          finance: finance,
          tool: tool,
          type: TransactionType.expense,
        );
      case 'addIncome':
        return _execAddTransaction(
          finance: finance,
          tool: tool,
          type: TransactionType.income,
        );
      case 'setBudget':
        final category = _parseCategory(tool.arguments['category'] as String?);
        final limit = _toDouble(tool.arguments['limit']);
        if (category == null || limit == null || limit <= 0) {
          return {
            'success': false,
            'message': 'Parametros invalidos para orcamento.'
          };
        }

        await finance.setBudget(Budget(category: category, limit: limit));
        return {
          'success': true,
          'message':
              'Orcamento de ${category.name} atualizado para R\$ ${limit.toStringAsFixed(2)}.',
        };
      case 'addInvestmentContribution':
        final ticker = (tool.arguments['ticker'] as String?)?.trim() ?? '';
        final name = (tool.arguments['name'] as String?)?.trim() ?? ticker;
        final type = _parseInvestmentType(tool.arguments['type'] as String?);
        final quantity = _toDouble(tool.arguments['quantity']);
        final price = _toDouble(tool.arguments['price']);

        if (ticker.isEmpty ||
            type == null ||
            quantity == null ||
            price == null) {
          return {
            'success': false,
            'message': 'Parametros invalidos para aporte em investimento.',
          };
        }

        await investment.addContribution(
          ticker: ticker,
          name: name,
          type: type,
          quantity: quantity,
          price: price,
        );
        await investment.refreshQuotes();

        return {
          'success': true,
          'message':
              'Aporte registrado em ${ticker.toUpperCase()} com quantidade ${quantity.toStringAsFixed(4)}.',
        };
      default:
        return {
          'success': false,
          'message':
              'Ferramenta ${tool.name} ainda nao suportada nesta versao.',
        };
    }
  }

  Future<Map<String, dynamic>> _execAddTransaction({
    required FinanceProvider finance,
    required AiToolCall tool,
    required TransactionType type,
  }) async {
    final title = (tool.arguments['title'] as String?)?.trim() ?? '';
    final amount = _toDouble(tool.arguments['amount']);
    final category = _parseCategory(tool.arguments['category'] as String?);
    final dateRaw = tool.arguments['date'] as String?;

    if (title.isEmpty || amount == null || amount <= 0 || category == null) {
      return {
        'success': false,
        'message': 'Parametros invalidos para lancamento financeiro.',
      };
    }

    final date = _parseDate(dateRaw) ?? DateTime.now();

    await finance.addTransactionDraft(
      TransactionDraft(
        title: title,
        amount: amount,
        type: type,
        category: category,
        date: date,
        sourceType: TransactionSourceType.toolCall,
        sourceRef: _session?.id,
        confidenceScore: 1,
      ),
    );

    return {
      'success': true,
      'message':
          '${type == TransactionType.expense ? 'Despesa' : 'Receita'} "$title" registrada com sucesso.',
    };
  }

  Future<List<ChatAttachment>> _enrichAttachments(
    List<ChatAttachment> attachments,
  ) async {
    if (attachments.isEmpty) {
      return const <ChatAttachment>[];
    }

    final futures = attachments.map((attachment) async {
      final enriched =
          await _mediaAttachmentService.enrichAttachment(attachment);
      return enriched;
    });

    return Future.wait(futures);
  }

  String _buildPrompt({
    required String text,
    required List<ChatAttachment> attachments,
  }) {
    final basePrompt = text.trim().isEmpty
        ? 'Analise os anexos enviados e descreva os pontos mais importantes para ajudar no planejamento financeiro.'
        : text.trim();

    final modalityNotes = <String>[];
    if (attachments.isNotEmpty) {
      final imageCount = attachments
          .where((item) => item.type == ChatAttachmentType.image)
          .length;
      final audioCount = attachments
          .where((item) => item.type == ChatAttachmentType.audio)
          .length;

      if (imageCount > 0) {
        modalityNotes.add(
          'O usuario anexou $imageCount imagem(ns). Use os dados de OCR presentes no contexto para responder.',
        );
      }

      if (audioCount > 0) {
        modalityNotes.add(
          'O usuario anexou $audioCount arquivo(s) de audio. Considere os metadados de audio do contexto.',
        );
      }
    }

    if (_thinkingModeEnabled && selectedModelSupportsThinking) {
      modalityNotes.add(
        'Thinking mode habilitado: explique o raciocinio em etapas curtas e objetivas.',
      );
    }

    if (modalityNotes.isEmpty) {
      return basePrompt;
    }

    return '$basePrompt\n\n${modalityNotes.join('\n')}';
  }

  Map<String, dynamic> _buildContext({
    required List<ChatAttachment> attachments,
  }) {
    final finance = _financeProvider;
    final investment = _investmentProvider;

    return {
      'disclaimer': educationalDisclaimer,
      'now': DateTime.now().toIso8601String(),
      'runtime': {
        'thinkingModeEnabled': _thinkingModeEnabled,
        'selectedModel': {
          'name': selectedModel?.name,
          'modelId': selectedModel?.modelId,
          'supportsImage': selectedModelSupportsImage,
          'supportsAudio': selectedModelSupportsAudio,
          'supportsThinking': selectedModelSupportsThinking,
        },
      },
      'attachments': attachments
          .map((item) => {
                'id': item.id,
                'type': item.type.name,
                'fileName': item.fileName,
                'sizeBytes': item.sizeBytes,
                'durationMs': item.durationMs,
                'ocrText': item.extractedText,
              })
          .toList(growable: false),
      'finance': {
        'balance': finance?.currentBalance ?? 0,
        'monthlyIncome': finance?.monthlyIncome ?? 0,
        'monthlyExpenses': finance?.monthlyExpenses ?? 0,
        'recentTransactions':
            (finance?.recentTransactions ?? const <Transaction>[])
                .map((tx) => {
                      'title': tx.title,
                      'amount': tx.amount,
                      'type': tx.type.name,
                      'category': tx.category.name,
                      'date': tx.date.toIso8601String(),
                    })
                .toList(),
      },
      'investments': {
        'totalInvested': investment?.totalInvested ?? 0,
        'totalMarketValue': investment?.totalMarketValue ?? 0,
        'totalPnL': investment?.totalPnL ?? 0,
        'assets': (investment?.assets ?? const <InvestmentAsset>[])
            .map((asset) => {
                  'ticker': asset.ticker,
                  'name': asset.name,
                  'quantity': asset.quantity,
                  'averagePrice': asset.averagePrice,
                })
            .toList(),
      },
    };
  }

  List<Map<String, dynamic>> _toolSpecs() {
    return [
      {
        'name': 'addExpense',
        'description': 'Registra uma despesa no app.',
        'parameters': {
          'title': 'string',
          'amount': 'number',
          'category': 'string',
          'date': 'string(yyyy-mm-dd)',
        },
      },
      {
        'name': 'addIncome',
        'description': 'Registra uma receita no app.',
        'parameters': {
          'title': 'string',
          'amount': 'number',
          'category': 'string',
          'date': 'string(yyyy-mm-dd)',
        },
      },
      {
        'name': 'setBudget',
        'description': 'Define limite de orcamento por categoria.',
        'parameters': {
          'category': 'string',
          'limit': 'number',
        },
      },
      {
        'name': 'addInvestmentContribution',
        'description': 'Registra aporte manual em investimento.',
        'parameters': {
          'ticker': 'string',
          'name': 'string',
          'type': 'string',
          'quantity': 'number',
          'price': 'number',
        },
      },
    ];
  }

  Future<void> _appendAssistantMessage(
    String content, {
    Map<String, dynamic>? metadata,
  }) async {
    final session = _session;
    if (session == null) {
      return;
    }

    final message = ChatMessage(
      id: _uuid.v4(),
      sessionId: session.id,
      role: ChatRole.assistant,
      content: content,
      createdAt: DateTime.now(),
      metadata: metadata,
    );
    await _persistMessage(message);
  }

  Future<void> _persistMessage(ChatMessage message) async {
    await _aiChatDao.addMessage(message);
    _messages = [..._messages, message];

    final session = _session;
    if (session != null) {
      final updatedSession = ChatSession(
        id: session.id,
        title: session.title,
        createdAt: session.createdAt,
        updatedAt: message.createdAt,
      );
      _session = updatedSession;
      await _aiChatDao.upsertSession(updatedSession);
    }
  }

  FinanceCategory? _parseCategory(String? raw) {
    if (raw == null || raw.trim().isEmpty) {
      return null;
    }

    final normalized = raw.trim().toLowerCase();
    for (final category in FinanceCategory.values) {
      if (category.name == normalized) {
        return category;
      }
    }

    switch (normalized) {
      case 'alimentacao':
      case 'food':
        return FinanceCategory.food;
      case 'transporte':
      case 'transport':
        return FinanceCategory.transport;
      case 'lazer':
      case 'leisure':
        return FinanceCategory.leisure;
      case 'saude':
      case 'health':
        return FinanceCategory.health;
      case 'moradia':
      case 'housing':
        return FinanceCategory.housing;
      case 'educacao':
      case 'education':
        return FinanceCategory.education;
      case 'salario':
      case 'salary':
        return FinanceCategory.salary;
      default:
        return FinanceCategory.other;
    }
  }

  InvestmentType? _parseInvestmentType(String? raw) {
    if (raw == null || raw.trim().isEmpty) {
      return null;
    }

    final normalized = raw.trim().toLowerCase();
    for (final type in InvestmentType.values) {
      if (type.name == normalized) {
        return type;
      }
    }

    switch (normalized) {
      case 'acao':
      case 'stock':
        return InvestmentType.stock;
      case 'fii':
        return InvestmentType.fii;
      case 'etf':
        return InvestmentType.etf;
      case 'cripto':
      case 'crypto':
        return InvestmentType.crypto;
      case 'renda fixa':
      case 'bond':
        return InvestmentType.bond;
      default:
        return InvestmentType.other;
    }
  }

  double? _toDouble(Object? value) {
    if (value == null) {
      return null;
    }

    if (value is num) {
      return value.toDouble();
    }

    return double.tryParse(value.toString().replaceAll(',', '.'));
  }

  DateTime? _parseDate(String? raw) {
    if (raw == null || raw.trim().isEmpty) {
      return null;
    }

    try {
      return DateTime.parse(raw);
    } catch (_) {
      return null;
    }
  }

  String exportMessagesAsJson() {
    final payload = _messages
        .map((message) => {
              'id': message.id,
              'role': message.role.name,
              'content': message.content,
              'createdAt': message.createdAt.toIso8601String(),
              'metadata': message.metadata,
            })
        .toList(growable: false);

    return jsonEncode(payload);
  }
}
