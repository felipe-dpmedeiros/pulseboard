import 'dart:convert';

import 'package:flutter/services.dart';

import '../../models/ai_chat.dart';

class LocalAiResult {
  const LocalAiResult({
    required this.text,
    this.toolCalls = const <AiToolCall>[],
    this.model = 'fallback-rule-based',
  });

  final String text;
  final List<AiToolCall> toolCalls;
  final String model;
}

class LocalAiService {
  const LocalAiService();

  static const MethodChannel _channel = MethodChannel('pulseboard/local_ai');

  Future<bool> isAvailable() async {
    try {
      final result = await _channel.invokeMethod<bool>('isAvailable');
      return result ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> initializeModel({
    String modelId = 'gemma-3n-e2b',
    String? modelPath,
    String backend = 'gpu',
    int maxTokens = 1024,
  }) async {
    try {
      final result = await _channel.invokeMethod<bool>(
        'initializeModel',
        <String, dynamic>{
          'modelId': modelId,
          'modelPath': modelPath,
          'backend': backend,
          'maxTokens': maxTokens,
        },
      );
      return result ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<void> disposeModel() async {
    try {
      await _channel.invokeMethod<bool>('disposeModel');
    } catch (_) {
      // Ignore disposal errors to keep UX resilient.
    }
  }

  Future<LocalAiResult> generate({
    required String prompt,
    required Map<String, dynamic> context,
    required List<Map<String, dynamic>> tools,
    bool allowFallback = false,
  }) async {
    try {
      final result = await _channel.invokeMapMethod<String, dynamic>(
        'generate',
        <String, dynamic>{
          'prompt': prompt,
          'context': context,
          'tools': tools,
        },
      );

      if (result == null) {
        if (allowFallback) {
          return _fallback(prompt);
        }
        throw const LocalAiException('IA local retornou resposta vazia.');
      }

      final toolCallsRaw = result['toolCalls'] as List<dynamic>? ?? const [];
      final toolCalls = toolCallsRaw
          .whereType<Map>()
          .map((item) => AiToolCall.fromMap(item.cast<String, dynamic>()))
          .toList(growable: false);

      return LocalAiResult(
        text: (result['text'] as String?) ?? '',
        toolCalls: toolCalls,
        model: (result['model'] as String?) ?? 'gemma-3n-e2b',
      );
    } catch (e) {
      if (allowFallback) {
        return _fallback(prompt);
      }
      throw LocalAiException('$e');
    }
  }

  LocalAiResult _fallback(String prompt) {
    final normalized = prompt.toLowerCase();

    if (normalized.contains('saldo')) {
      return const LocalAiResult(
        text:
            'Estou em modo local de contingencia. Posso explicar seu saldo, gastos e metas usando os dados ja salvos no app.',
      );
    }

    final toolCall = _tryParseInlineToolCall(prompt);
    if (toolCall != null) {
      return LocalAiResult(
        text:
            'Entendi sua intencao. Preciso da sua confirmacao para executar a acao solicitada no app.',
        toolCalls: [toolCall],
      );
    }

    return const LocalAiResult(
      text:
          'Modo educacional ativo. Posso ajudar com organizacao financeira, leitura de gastos e simulacoes sem recomendacao direta de compra ou venda.',
    );
  }

  AiToolCall? _tryParseInlineToolCall(String prompt) {
    const marker = 'TOOL_CALL:';
    if (!prompt.contains(marker)) {
      return null;
    }

    final payload = prompt.split(marker).last.trim();
    try {
      final jsonMap = jsonDecode(payload) as Map<String, dynamic>;
      return AiToolCall.fromMap(jsonMap);
    } catch (_) {
      return null;
    }
  }
}

class LocalAiException implements Exception {
  const LocalAiException(this.message);

  final String message;

  @override
  String toString() => message;
}
