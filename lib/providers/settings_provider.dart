import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:ui' show IsolateNameServer;

import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter_downloader/flutter_downloader.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/ai_model_catalog.dart';
import '../models/app_settings.dart';
import '../services/ai/model_allowlist_service.dart';

class SettingsProvider extends ChangeNotifier {
  SettingsProvider({ModelAllowlistService? modelAllowlistService})
      : _modelAllowlistService =
            modelAllowlistService ?? const ModelAllowlistService() {
    _bindDownloadPort();
  }

  static const seedOptions = <Color>[
    Color(0xFF4285F4),
    Color(0xFF34A853),
    Color(0xFFEA4335),
    Color(0xFFFBBC04),
    Color(0xFF9C27B0),
    Color(0xFFE91E63),
    Color(0xFF009688),
  ];

  static const String _downloadPortName = 'pulseboard.aiModelDownloadPort';
  static const String _prefAiDownloadTaskId = 'aiModelDownloadTaskId';
  static const String _prefAiDownloadTargetPath = 'aiModelDownloadTargetPath';
  static const String _prefAiDownloadTotalBytes = 'aiModelDownloadTotalBytes';
  static const String _prefAiSelectedModelId = 'aiSelectedModelId';
  static const Duration _downloadStallThreshold = Duration(seconds: 20);

  final ModelAllowlistService _modelAllowlistService;
  final ReceivePort _downloadPort = ReceivePort();

  AppSettings _settings = AppSettings.defaults();
  AppSettings get settings => _settings;

  List<AiModelCatalogItem> _aiModelCatalog = const <AiModelCatalogItem>[];
  String _selectedAiModelId = '';
  bool _aiModelCatalogLoading = false;
  String? _aiModelCatalogError;

  bool _aiModelDownloading = false;
  double _aiModelDownloadProgress = 0;
  String? _aiModelDownloadError;

  String? _aiModelDownloadTaskId;
  String? _aiModelDownloadTargetPath;
  int _aiModelDownloadTotalBytes = 0;
  int _aiModelDownloadedBytes = 0;
  double _aiModelDownloadBytesPerSecond = 0;
  DownloadTaskStatus _aiModelTaskStatus = DownloadTaskStatus.undefined;
  bool _aiModelDownloadStalled = false;
  Timer? _backgroundProgressPollTimer;
  DateTime? _lastDownloadProgressAt;
  DateTime? _lastDownloadSampleAt;
  int _lastDownloadSampleBytes = 0;

  bool get aiModelDownloading => _aiModelDownloading;
  double get aiModelDownloadProgress => _aiModelDownloadProgress;
  String? get aiModelDownloadError => _aiModelDownloadError;

  List<AiModelCatalogItem> get aiModelCatalog =>
      List<AiModelCatalogItem>.unmodifiable(_aiModelCatalog);

  bool get aiModelCatalogLoading => _aiModelCatalogLoading;
  String? get aiModelCatalogError => _aiModelCatalogError;

  AiModelCatalogItem? get selectedAiModel {
    if (_aiModelCatalog.isEmpty) {
      return null;
    }

    for (final model in _aiModelCatalog) {
      if (model.modelId == _selectedAiModelId) {
        return model;
      }
    }

    return _aiModelCatalog.first;
  }

  bool get selectedModelSupportsImage =>
      selectedAiModel?.supportsImage ?? false;
  bool get selectedModelSupportsAudio =>
      selectedAiModel?.supportsAudio ?? false;
  bool get selectedModelSupportsThinking =>
      selectedAiModel?.supportsThinking ?? false;

  bool get supportsBackgroundModelDownload => Platform.isAndroid;
  int get aiModelDownloadTotalBytes => _aiModelDownloadTotalBytes;
  int get aiModelDownloadedBytes => _aiModelDownloadedBytes;
  double get aiModelDownloadSpeedBytesPerSecond =>
      _aiModelDownloadBytesPerSecond;
  bool get aiModelDownloadPaused =>
      _aiModelTaskStatus == DownloadTaskStatus.paused;
  bool get aiModelDownloadHasActiveSession =>
      aiModelDownloading || aiModelDownloadPaused;
  bool get aiModelCanPause =>
      supportsBackgroundModelDownload &&
      _aiModelTaskStatus == DownloadTaskStatus.running;
  bool get aiModelCanResume =>
      supportsBackgroundModelDownload &&
      _aiModelTaskStatus == DownloadTaskStatus.paused;
  bool get aiModelCanRetry =>
      !_aiModelDownloading &&
      (_aiModelTaskStatus == DownloadTaskStatus.failed ||
          _aiModelDownloadError != null);
  bool get aiModelDownloadStalled => _aiModelDownloadStalled;
  String get aiModelDownloadStatusLabel => _statusLabel(_aiModelTaskStatus);

  int get aiModelDownloadPercent =>
      (_aiModelDownloadProgress * 100).clamp(0.0, 100.0).round();

  String get aiModelDownloadSpeedLabel =>
      _formatSpeed(_aiModelDownloadBytesPerSecond);

  String get aiModelDownloadTransferredLabel =>
      _formatTransferred(_aiModelDownloadedBytes, _aiModelDownloadTotalBytes);

  String get aiModelDownloadEtaLabel => _formatEta(_estimateRemaining());

  Future<void> refreshAiModelCatalog() async {
    await _loadAiModelCatalog();
    notifyListeners();
  }

  Future<void> setSelectedAiModel(
    String modelId, {
    bool updateDownloadUrl = true,
  }) async {
    final trimmed = modelId.trim();
    if (trimmed.isEmpty) {
      return;
    }

    AiModelCatalogItem? selected;
    for (final item in _aiModelCatalog) {
      if (item.modelId == trimmed) {
        selected = item;
        break;
      }
    }

    if (selected == null) {
      return;
    }

    _selectedAiModelId = selected.modelId;
    if (updateDownloadUrl) {
      _settings =
          _settings.copyWith(aiModelDownloadUrl: selected.buildDownloadUrl());
    }

    notifyListeners();
    await _save();
  }

  Future<void> applySelectedModelDownloadUrl() async {
    final selected = selectedAiModel;
    if (selected == null) {
      return;
    }
    await setSelectedAiModel(selected.modelId, updateDownloadUrl: true);
  }

  Future<void> load() async {
    await _loadAiModelCatalog();

    final prefs = await SharedPreferences.getInstance();
    final modeName = prefs.getString('themeMode') ?? 'system';
    final colorValue = prefs.getInt('seedColor') ?? 0xFF4285F4;
    final aiModelPath = prefs.getString('aiModelPath') ??
        prefs.getString('localAi.modelPath') ??
        '';
    final storedAiUrl = prefs.getString('aiModelDownloadUrl');
    final normalizedAiUrl = _normalizeAiModelUrl(storedAiUrl);
    final storedModelId = prefs.getString(_prefAiSelectedModelId) ?? '';

    _selectedAiModelId = _resolveSelectedModelId(
      preferredModelId: storedModelId,
      currentDownloadUrl: normalizedAiUrl,
    );

    _settings = _settings.copyWith(
      themeMode: _themeModeFromString(modeName),
      seedColor: Color(colorValue),
      useDynamicColor: prefs.getBool('useDynamicColor') ?? true,
      currencyCode: prefs.getString('currencyCode') ?? 'BRL',
      closingDay: prefs.getInt('closingDay') ?? 30,
      salaryDay: prefs.getInt('salaryDay') ?? AppSettings.defaults().salaryDay,
      expenseDay:
          prefs.getInt('expenseDay') ?? AppSettings.defaults().expenseDay,
      taskReminders: prefs.getBool('taskReminders') ?? true,
      budgetAlerts: prefs.getBool('budgetAlerts') ?? true,
      onboardingCompleted: prefs.getBool('onboardingCompleted') ?? false,
      aiFeaturesEnabled: prefs.getBool('aiFeaturesEnabled') ?? false,
      aiModelPath: aiModelPath,
      aiModelDownloadUrl: normalizedAiUrl,
      appLockEnabled: prefs.getBool('appLockEnabled') ?? false,
      appPinHash: prefs.getString('appPinHash') ?? '',
    );

    if (storedAiUrl != null && storedAiUrl != normalizedAiUrl) {
      await prefs.setString('aiModelDownloadUrl', normalizedAiUrl);
    }

    if (_selectedAiModelId.isNotEmpty && storedModelId != _selectedAiModelId) {
      await prefs.setString(_prefAiSelectedModelId, _selectedAiModelId);
    }

    _aiModelDownloadTaskId = prefs.getString(_prefAiDownloadTaskId);
    _aiModelDownloadTargetPath = prefs.getString(_prefAiDownloadTargetPath);
    _aiModelDownloadTotalBytes = prefs.getInt(_prefAiDownloadTotalBytes) ?? 0;

    if (supportsBackgroundModelDownload) {
      await _recoverBackgroundDownloadState();
    }

    notifyListeners();
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    _settings = _settings.copyWith(themeMode: mode);
    notifyListeners();
    await _save();
  }

  Future<void> setSeedColor(Color color) async {
    _settings = _settings.copyWith(seedColor: color);
    notifyListeners();
    await _save();
  }

  Future<void> toggleDynamicColor(bool enabled) async {
    _settings = _settings.copyWith(useDynamicColor: enabled);
    notifyListeners();
    await _save();
  }

  Future<void> setCurrency(String code) async {
    _settings = _settings.copyWith(currencyCode: code);
    notifyListeners();
    await _save();
  }

  Future<void> setClosingDay(int day) async {
    _settings = _settings.copyWith(closingDay: day);
    notifyListeners();
    await _save();
  }

  Future<void> setSalaryDay(int day) async {
    final normalized = day < 1 ? 1 : (day > 31 ? 31 : day);
    _settings = _settings.copyWith(salaryDay: normalized);
    notifyListeners();
    await _save();
  }

  Future<void> setExpenseDay(int day) async {
    final normalized = day < 1 ? 1 : (day > 31 ? 31 : day);
    _settings = _settings.copyWith(expenseDay: normalized);
    notifyListeners();
    await _save();
  }

  Future<void> toggleTaskReminders(bool value) async {
    _settings = _settings.copyWith(taskReminders: value);
    notifyListeners();
    await _save();
  }

  Future<void> toggleBudgetAlerts(bool value) async {
    _settings = _settings.copyWith(budgetAlerts: value);
    notifyListeners();
    await _save();
  }

  Future<void> completeOnboarding() async {
    _settings = _settings.copyWith(onboardingCompleted: true);
    notifyListeners();
    await _save();
  }

  Future<void> setAiFeaturesEnabled(bool enabled) async {
    _settings = _settings.copyWith(aiFeaturesEnabled: enabled);
    notifyListeners();
    await _save();
  }

  Future<void> setAiModelDownloadUrl(String url) async {
    final normalized = _normalizeAiModelUrl(url);
    _settings = _settings.copyWith(aiModelDownloadUrl: normalized);
    notifyListeners();
    await _save();
  }

  Future<void> setAiModelPath(String path) async {
    _settings = _settings.copyWith(aiModelPath: path.trim());
    notifyListeners();
    await _save();

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('localAi.modelPath', _settings.aiModelPath);
  }

  Future<void> _loadAiModelCatalog() async {
    _aiModelCatalogLoading = true;
    _aiModelCatalogError = null;

    final loaded = await _modelAllowlistService.loadFromAsset();
    if (loaded.isEmpty) {
      _aiModelCatalog = const <AiModelCatalogItem>[];
      _aiModelCatalogError = 'Nao foi possivel carregar o catalogo de modelos.';
    } else {
      _aiModelCatalog = loaded;
    }

    _aiModelCatalogLoading = false;
  }

  String _resolveSelectedModelId({
    required String preferredModelId,
    required String currentDownloadUrl,
  }) {
    if (_aiModelCatalog.isEmpty) {
      return '';
    }

    if (preferredModelId.trim().isNotEmpty) {
      for (final model in _aiModelCatalog) {
        if (model.modelId == preferredModelId.trim()) {
          return model.modelId;
        }
      }
    }

    final lowerUrl = currentDownloadUrl.toLowerCase();
    for (final model in _aiModelCatalog) {
      final fileMatch = lowerUrl.contains(model.modelFile.toLowerCase());
      final idMatch = lowerUrl.contains(model.modelId.toLowerCase());
      if (fileMatch || idMatch) {
        return model.modelId;
      }
    }

    return _aiModelCatalog.first.modelId;
  }

  Future<void> clearAiDownloadError() async {
    _aiModelDownloadError = null;
    _aiModelDownloadStalled = false;
    notifyListeners();
  }

  Future<bool> cancelAiModelDownload() async {
    final taskId = _aiModelDownloadTaskId;
    if (taskId == null || taskId.isEmpty || !supportsBackgroundModelDownload) {
      return false;
    }

    try {
      await FlutterDownloader.cancel(taskId: taskId);
      _aiModelDownloading = false;
      _aiModelTaskStatus = DownloadTaskStatus.canceled;
      _aiModelDownloadBytesPerSecond = 0;
      _aiModelDownloadStalled = false;
      _aiModelDownloadError = 'Download cancelado pelo usuario.';
      _aiModelDownloadTaskId = null;
      _aiModelDownloadTargetPath = null;
      _stopBackgroundProgressPolling();
      await _clearPersistedActiveDownload();
      notifyListeners();
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> pauseAiModelDownload() async {
    final taskId = _aiModelDownloadTaskId;
    if (!supportsBackgroundModelDownload ||
        taskId == null ||
        taskId.isEmpty ||
        (_aiModelTaskStatus != DownloadTaskStatus.running &&
            _aiModelTaskStatus != DownloadTaskStatus.enqueued)) {
      return false;
    }

    try {
      await FlutterDownloader.pause(taskId: taskId);
      _aiModelDownloading = false;
      _aiModelTaskStatus = DownloadTaskStatus.paused;
      _aiModelDownloadBytesPerSecond = 0;
      _aiModelDownloadStalled = false;
      _stopBackgroundProgressPolling();
      notifyListeners();
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> resumeAiModelDownload() async {
    final taskId = _aiModelDownloadTaskId;
    if (!supportsBackgroundModelDownload ||
        taskId == null ||
        taskId.isEmpty ||
        _aiModelTaskStatus != DownloadTaskStatus.paused) {
      return false;
    }

    try {
      final resumedTaskId = await FlutterDownloader.resume(taskId: taskId);
      if (resumedTaskId == null || resumedTaskId.trim().isEmpty) {
        _aiModelDownloadError = 'Nao foi possivel retomar o download pausado.';
        notifyListeners();
        return false;
      }

      _aiModelDownloadTaskId = resumedTaskId;
      _aiModelDownloading = true;
      _aiModelTaskStatus = DownloadTaskStatus.running;
      _aiModelDownloadError = null;
      _aiModelDownloadStalled = false;
      _lastDownloadSampleAt = DateTime.now();
      _lastDownloadSampleBytes = _aiModelDownloadedBytes;
      _lastDownloadProgressAt = DateTime.now();
      _startBackgroundProgressPolling();

      final targetPath = _aiModelDownloadTargetPath;
      if (targetPath != null && targetPath.trim().isNotEmpty) {
        await _persistActiveDownload(
          taskId: resumedTaskId,
          targetPath: targetPath,
          totalBytes: _aiModelDownloadTotalBytes,
        );
      }

      notifyListeners();
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> retryAiModelDownload() async {
    _aiModelDownloadError = null;
    _aiModelDownloadStalled = false;
    notifyListeners();
    return downloadAiModelFromHuggingFace();
  }

  Future<bool> downloadAiModelFromHuggingFace() async {
    final primaryUrl = _settings.aiModelDownloadUrl.trim();
    if (primaryUrl.isEmpty) {
      _aiModelDownloadError =
          'Informe a URL do modelo no Hugging Face para iniciar o download.';
      notifyListeners();
      return false;
    }

    final candidates = _buildDownloadCandidates(primaryUrl);
    final failures = <String>[];

    _aiModelDownloadError = null;
    _aiModelDownloadStalled = false;
    notifyListeners();

    for (final candidate in candidates) {
      final uri = Uri.tryParse(candidate);
      if (uri == null || !uri.hasScheme || !uri.hasAuthority) {
        failures.add('URL invalida para download: $candidate');
        continue;
      }

      if (!_isAllowedHuggingFaceHost(uri)) {
        failures.add(
          'Por seguranca, use uma URL de modelo hospedado no Hugging Face.',
        );
        continue;
      }

      final preflight = await _preflightModelUri(uri);
      if (!preflight.allowed) {
        if (preflight.message != null && preflight.message!.trim().isNotEmpty) {
          failures.add(preflight.message!);
        }
        continue;
      }

      final started = supportsBackgroundModelDownload
          ? await _startBackgroundDownloadAndroid(
              uri,
              knownTotalBytes: preflight.totalBytes,
            )
          : await _downloadAiModelDirect(
              uri,
              knownTotalBytes: preflight.totalBytes,
            );

      if (started) {
        if (_settings.aiModelDownloadUrl != candidate) {
          _settings = _settings.copyWith(aiModelDownloadUrl: candidate);
          await _save();
          notifyListeners();
        }
        return true;
      }

      final errorMessage = _aiModelDownloadError?.trim();
      if (errorMessage != null && errorMessage.isNotEmpty) {
        failures.add(errorMessage);
      }
    }

    _aiModelTaskStatus = DownloadTaskStatus.failed;
    _aiModelDownloadError = failures.isNotEmpty
        ? failures.first
        : 'Nao foi possivel iniciar o download do modelo.';
    notifyListeners();
    return false;
  }

  List<String> _buildDownloadCandidates(String primaryUrl) {
    final candidates = <String>[];
    final selected = selectedAiModel;

    void addCandidate(String value) {
      final normalized = _normalizeAiModelUrl(value);
      if (normalized.isEmpty || candidates.contains(normalized)) {
        return;
      }
      candidates.add(normalized);
    }

    addCandidate(primaryUrl);
    if (selected != null) {
      addCandidate(selected.buildDownloadUrl());
    }
    addCandidate(_settings.aiModelDownloadUrl);
    addCandidate(AppSettings.publicGemma3nUrl);

    return candidates;
  }

  Future<_DownloadPreflightResult> _preflightModelUri(Uri uri) async {
    final client = http.Client();
    try {
      final response =
          await client.head(uri).timeout(const Duration(seconds: 12));
      final lengthHeader = _headerValue(response.headers, 'content-length');
      final totalBytes = int.tryParse(lengthHeader) ?? 0;
      final errorCode =
          _headerValue(response.headers, 'x-error-code').toLowerCase();

      if (response.statusCode >= 200 && response.statusCode < 400) {
        return _DownloadPreflightResult(
          allowed: true,
          totalBytes: totalBytes > 0 ? totalBytes : 0,
        );
      }

      if (response.statusCode == 401 && errorCode == 'gatedrepo') {
        return const _DownloadPreflightResult(
          allowed: false,
          message:
              'Esse modelo exige permissao no Hugging Face (GatedRepo). Use uma URL publica.',
        );
      }

      // Alguns hosts rejeitam HEAD; permitimos o download e validamos no GET.
      if (response.statusCode == 403 || response.statusCode == 405) {
        return const _DownloadPreflightResult(
          allowed: true,
          totalBytes: 0,
        );
      }

      return _DownloadPreflightResult(
        allowed: false,
        message:
            'Servidor respondeu ${response.statusCode} para ${uri.host}. Tente outra URL.',
      );
    } on TimeoutException {
      return const _DownloadPreflightResult(allowed: true, totalBytes: 0);
    } catch (_) {
      return const _DownloadPreflightResult(allowed: true, totalBytes: 0);
    } finally {
      client.close();
    }
  }

  Future<bool> _startBackgroundDownloadAndroid(
    Uri uri, {
    int knownTotalBytes = 0,
  }) async {
    if (_aiModelDownloading &&
        _aiModelDownloadTaskId != null &&
        _aiModelDownloadTaskId!.isNotEmpty) {
      return true;
    }

    _aiModelDownloadError = null;
    _aiModelDownloadStalled = false;
    final totalBytes =
        knownTotalBytes > 0 ? knownTotalBytes : await _fetchContentLength(uri);
    _setDownloadSessionStart(
      totalBytes: totalBytes,
      initialStatus: DownloadTaskStatus.enqueued,
    );

    try {
      final externalDir = await getExternalStorageDirectory();
      final docsDir = await getApplicationDocumentsDirectory();
      final baseDir = externalDir ?? docsDir;

      final modelsDir = Directory(p.join(baseDir.path, 'models'));
      if (!await modelsDir.exists()) {
        await modelsDir.create(recursive: true);
      }

      final nameFromUrl = _extractFileNameFromUri(uri);
      final safeName = nameFromUrl.endsWith('.litertlm')
          ? nameFromUrl
          : '$nameFromUrl.litertlm';
      final filePath = p.join(modelsDir.path, safeName);

      final existing = File(filePath);
      if (await existing.exists()) {
        if (totalBytes > 0 && await existing.length() == totalBytes) {
          _aiModelDownloading = false;
          _aiModelTaskStatus = DownloadTaskStatus.complete;
          _aiModelDownloadProgress = 1;
          _aiModelDownloadedBytes = totalBytes;
          _aiModelDownloadBytesPerSecond = 0;
          _aiModelDownloadTaskId = null;
          _aiModelDownloadTargetPath = filePath;
          _stopBackgroundProgressPolling();
          await setAiModelPath(filePath);
          await _clearPersistedActiveDownload();
          notifyListeners();
          return true;
        }
        await existing.delete();
      }

      final taskId = await FlutterDownloader.enqueue(
        url: uri.toString(),
        savedDir: modelsDir.path,
        fileName: safeName,
        showNotification: true,
        openFileFromNotification: false,
        requiresStorageNotLow: true,
        allowCellular: true,
      );

      if (taskId == null || taskId.trim().isEmpty) {
        _aiModelDownloading = false;
        _aiModelTaskStatus = DownloadTaskStatus.failed;
        _aiModelDownloadError = 'Falha ao iniciar o download em background.';
        notifyListeners();
        return false;
      }

      _aiModelDownloading = true;
      _aiModelTaskStatus = DownloadTaskStatus.enqueued;
      _aiModelDownloadTaskId = taskId;
      _aiModelDownloadTargetPath = filePath;
      _lastDownloadProgressAt = DateTime.now();
      await _persistActiveDownload(
        taskId: taskId,
        targetPath: filePath,
        totalBytes: totalBytes,
      );
      _startBackgroundProgressPolling();
      notifyListeners();
      return true;
    } catch (e) {
      _aiModelDownloading = false;
      _aiModelTaskStatus = DownloadTaskStatus.failed;
      _aiModelDownloadError = '$e';
      _stopBackgroundProgressPolling();
      notifyListeners();
      return false;
    }
  }

  Future<bool> _downloadAiModelDirect(
    Uri uri, {
    int knownTotalBytes = 0,
  }) async {
    _setDownloadSessionStart(
      totalBytes: knownTotalBytes,
      initialStatus: DownloadTaskStatus.running,
    );
    notifyListeners();

    final client = http.Client();
    File? downloadedFile;
    IOSink? sink;
    var downloadCompleted = false;

    try {
      final request = http.Request('GET', uri);
      final streamed = await client.send(request);

      if (streamed.statusCode < 200 || streamed.statusCode >= 300) {
        final errorCode = _headerValue(streamed.headers, 'x-error-code');
        if (streamed.statusCode == 401 &&
            errorCode.toLowerCase() == 'gatedrepo') {
          throw Exception(
            'Download bloqueado (401/GatedRepo). Esse modelo exige permissao no Hugging Face. '
            'Use uma URL publica, por exemplo: ${AppSettings.publicGemma3nUrl}',
          );
        }

        throw Exception('Download falhou com status ${streamed.statusCode}.');
      }

      final docs = await getApplicationDocumentsDirectory();
      final modelsDir = Directory(p.join(docs.path, 'models'));
      if (!await modelsDir.exists()) {
        await modelsDir.create(recursive: true);
      }

      final nameFromUrl = _extractFileNameFromUri(uri);
      final safeName = nameFromUrl.endsWith('.litertlm')
          ? nameFromUrl
          : '$nameFromUrl.litertlm';
      final filePath = p.join(modelsDir.path, safeName);
      final file = File(filePath);
      downloadedFile = file;

      final total = streamed.contentLength ?? 0;
      if (total > 0) {
        _aiModelDownloadTotalBytes = total;
      }

      if (_aiModelDownloadTotalBytes > 0 && await file.exists()) {
        final existingBytes = await file.length();
        if (existingBytes == _aiModelDownloadTotalBytes) {
          _aiModelDownloading = false;
          _aiModelTaskStatus = DownloadTaskStatus.complete;
          _aiModelDownloadProgress = 1;
          _aiModelDownloadedBytes = _aiModelDownloadTotalBytes;
          _aiModelDownloadBytesPerSecond = 0;
          await setAiModelPath(filePath);
          downloadCompleted = true;
          return true;
        }
      }

      sink = file.openWrite();

      var received = 0;

      await for (final chunk in streamed.stream) {
        sink.add(chunk);
        received += chunk.length;
        _aiModelDownloadedBytes = received;

        if (_aiModelDownloadTotalBytes > 0) {
          _aiModelDownloadProgress = received / _aiModelDownloadTotalBytes;
        }

        _updateDownloadSpeed(received);
        notifyListeners();
      }

      _aiModelDownloadedBytes = _aiModelDownloadTotalBytes > 0
          ? _aiModelDownloadTotalBytes
          : received;
      _aiModelTaskStatus = DownloadTaskStatus.complete;
      _aiModelDownloadProgress = 1;
      _aiModelDownloadBytesPerSecond = 0;
      await setAiModelPath(filePath);
      downloadCompleted = true;
      return true;
    } catch (e) {
      _aiModelTaskStatus = DownloadTaskStatus.failed;
      _aiModelDownloadError = '$e';

      if (!downloadCompleted && downloadedFile != null) {
        try {
          if (await downloadedFile.exists()) {
            await downloadedFile.delete();
          }
        } catch (_) {
          // Keep original download error; deletion is best-effort cleanup.
        }
      }

      return false;
    } finally {
      if (sink != null) {
        try {
          await sink.flush();
        } catch (_) {
          // Ignore sink flush errors on cleanup.
        }
        try {
          await sink.close();
        } catch (_) {
          // Ignore sink close errors on cleanup.
        }
      }

      client.close();
      _aiModelDownloading = false;
      _aiModelDownloadStalled = false;
      _aiModelDownloadTaskId = null;
      _aiModelDownloadTargetPath = null;
      await _clearPersistedActiveDownload();
      notifyListeners();
    }
  }

  Future<bool> setAppLockEnabled(bool enabled) async {
    if (enabled && _settings.appPinHash.isEmpty) {
      return false;
    }

    _settings = _settings.copyWith(appLockEnabled: enabled);
    notifyListeners();
    await _save();
    return true;
  }

  Future<void> setAppPin(String pin) async {
    final normalized = pin.trim();
    if (normalized.length < 4) {
      throw Exception('A senha precisa ter pelo menos 4 digitos.');
    }

    final hash = sha256.convert(utf8.encode(normalized)).toString();
    _settings = _settings.copyWith(
      appPinHash: hash,
      appLockEnabled: true,
    );
    notifyListeners();
    await _save();
  }

  Future<void> clearAppPin() async {
    _settings = _settings.copyWith(
      appPinHash: '',
      appLockEnabled: false,
    );
    notifyListeners();
    await _save();
  }

  bool verifyAppPin(String pin) {
    if (_settings.appPinHash.isEmpty) {
      return false;
    }

    final hash = sha256.convert(utf8.encode(pin.trim())).toString();
    return hash == _settings.appPinHash;
  }

  ThemeMode _themeModeFromString(String value) {
    switch (value) {
      case 'light':
        return ThemeMode.light;
      case 'dark':
        return ThemeMode.dark;
      case 'system':
      default:
        return ThemeMode.system;
    }
  }

  String _themeModeToString(ThemeMode mode) {
    switch (mode) {
      case ThemeMode.light:
        return 'light';
      case ThemeMode.dark:
        return 'dark';
      case ThemeMode.system:
        return 'system';
    }
  }

  Future<void> _save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('themeMode', _themeModeToString(_settings.themeMode));
    await prefs.setInt('seedColor', _settings.seedColor.toARGB32());
    await prefs.setBool('useDynamicColor', _settings.useDynamicColor);
    await prefs.setString('currencyCode', _settings.currencyCode);
    await prefs.setInt('closingDay', _settings.closingDay);
    await prefs.setInt('salaryDay', _settings.salaryDay);
    await prefs.setInt('expenseDay', _settings.expenseDay);
    await prefs.setBool('taskReminders', _settings.taskReminders);
    await prefs.setBool('budgetAlerts', _settings.budgetAlerts);
    await prefs.setBool('onboardingCompleted', _settings.onboardingCompleted);
    await prefs.setBool('aiFeaturesEnabled', _settings.aiFeaturesEnabled);
    await prefs.setString('aiModelPath', _settings.aiModelPath);
    await prefs.setString('aiModelDownloadUrl', _settings.aiModelDownloadUrl);
    await prefs.setString(_prefAiSelectedModelId, _selectedAiModelId);
    await prefs.setBool('appLockEnabled', _settings.appLockEnabled);
    await prefs.setString('appPinHash', _settings.appPinHash);
  }

  String _extractFileNameFromUri(Uri uri) {
    final pathSegments = uri.pathSegments;
    if (pathSegments.isEmpty) {
      return 'modelo_local.litertlm';
    }

    final candidate = pathSegments.last.trim();
    if (candidate.isEmpty) {
      return 'modelo_local.litertlm';
    }

    return candidate;
  }

  String _normalizeAiModelUrl(String? value) {
    const defaultUrl = AppSettings.publicGemma3nUrl;
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) {
      return defaultUrl;
    }

    final lower = trimmed.toLowerCase();
    final usesDeprecatedPreview =
        lower.contains('gemma-3n-e2b-it-litert-preview') ||
            lower.contains('task.litertlm');
    if (usesDeprecatedPreview) {
      return defaultUrl;
    }

    return trimmed;
  }

  bool _isAllowedHuggingFaceHost(Uri uri) {
    final host = uri.host.toLowerCase();
    return host == 'huggingface.co' || host.endsWith('.huggingface.co');
  }

  String _headerValue(Map<String, String> headers, String key) {
    final target = key.toLowerCase();
    for (final entry in headers.entries) {
      if (entry.key.toLowerCase() == target) {
        return entry.value;
      }
    }

    return '';
  }

  Future<int> _fetchContentLength(Uri uri) async {
    final client = http.Client();
    try {
      final response =
          await client.head(uri).timeout(const Duration(seconds: 12));
      final header = _headerValue(response.headers, 'content-length');
      final value = int.tryParse(header);
      return value != null && value > 0 ? value : 0;
    } catch (_) {
      return 0;
    } finally {
      client.close();
    }
  }

  void _setDownloadSessionStart({
    required int totalBytes,
    DownloadTaskStatus initialStatus = DownloadTaskStatus.running,
  }) {
    _aiModelDownloading = true;
    _aiModelTaskStatus = initialStatus;
    _aiModelDownloadProgress = 0;
    _aiModelDownloadError = null;
    _aiModelDownloadTotalBytes = totalBytes > 0 ? totalBytes : 0;
    _aiModelDownloadedBytes = 0;
    _aiModelDownloadBytesPerSecond = 0;
    _aiModelDownloadStalled = false;
    _lastDownloadProgressAt = DateTime.now();
    _lastDownloadSampleAt = DateTime.now();
    _lastDownloadSampleBytes = 0;
  }

  void _applyLiveProgressFromPercent(int progressPercent) {
    final safePercent = progressPercent.clamp(0, 100).toInt();
    _aiModelDownloadProgress = safePercent / 100;

    if (_aiModelDownloadTotalBytes > 0) {
      final downloaded =
          (_aiModelDownloadTotalBytes * _aiModelDownloadProgress).round();
      _updateDownloadSpeed(downloaded);
      _aiModelDownloadedBytes = downloaded;
    }
  }

  void _updateDownloadSpeed(int downloadedBytes) {
    final now = DateTime.now();
    final lastAt = _lastDownloadSampleAt;
    final lastBytes = _lastDownloadSampleBytes;

    _lastDownloadSampleAt = now;
    _lastDownloadSampleBytes = downloadedBytes;

    if (lastAt == null) {
      return;
    }

    final elapsedMs = now.difference(lastAt).inMilliseconds;
    if (elapsedMs <= 0) {
      return;
    }

    final deltaBytes = downloadedBytes - lastBytes;
    if (deltaBytes < 0) {
      return;
    }

    if (deltaBytes > 0) {
      _lastDownloadProgressAt = now;
      _aiModelDownloadStalled = false;
    }

    final instantSpeed = deltaBytes / (elapsedMs / 1000);
    if (_aiModelDownloadBytesPerSecond <= 0) {
      _aiModelDownloadBytesPerSecond = instantSpeed;
      return;
    }

    _aiModelDownloadBytesPerSecond =
        (_aiModelDownloadBytesPerSecond * 0.7) + (instantSpeed * 0.3);
  }

  String _formatSpeed(double bytesPerSecond) {
    if (bytesPerSecond <= 0) {
      return '--';
    }
    return '${_formatBytes(bytesPerSecond)}/s';
  }

  String _formatTransferred(int downloaded, int total) {
    if (total > 0) {
      return '${_formatBytes(downloaded)} / ${_formatBytes(total)}';
    }
    return '${_formatBytes(downloaded)} baixados';
  }

  Duration? _estimateRemaining() {
    if (_aiModelDownloadTotalBytes <= 0 ||
        _aiModelDownloadedBytes >= _aiModelDownloadTotalBytes) {
      return null;
    }

    if (_aiModelDownloadBytesPerSecond <= 0) {
      return null;
    }

    final remainingBytes = _aiModelDownloadTotalBytes - _aiModelDownloadedBytes;
    final seconds = (remainingBytes / _aiModelDownloadBytesPerSecond).ceil();
    return Duration(seconds: seconds < 0 ? 0 : seconds);
  }

  String _formatEta(Duration? duration) {
    if (duration == null) {
      return '--';
    }

    if (duration.inSeconds <= 0) {
      return 'quase concluido';
    }

    if (duration.inHours >= 1) {
      final hours = duration.inHours;
      final minutes = duration.inMinutes.remainder(60);
      return '${hours}h ${minutes}m';
    }

    if (duration.inMinutes >= 1) {
      final minutes = duration.inMinutes;
      final seconds = duration.inSeconds.remainder(60);
      return '${minutes}m ${seconds}s';
    }

    return '${duration.inSeconds}s';
  }

  String _statusLabel(DownloadTaskStatus status) {
    switch (status) {
      case DownloadTaskStatus.enqueued:
        return 'na fila';
      case DownloadTaskStatus.running:
        return 'baixando';
      case DownloadTaskStatus.complete:
        return 'concluido';
      case DownloadTaskStatus.failed:
        return 'falhou';
      case DownloadTaskStatus.canceled:
        return 'cancelado';
      case DownloadTaskStatus.paused:
        return 'pausado';
      case DownloadTaskStatus.undefined:
        return 'aguardando';
    }
  }

  void _startBackgroundProgressPolling() {
    if (!supportsBackgroundModelDownload) {
      return;
    }

    _backgroundProgressPollTimer?.cancel();
    _backgroundProgressPollTimer =
        Timer.periodic(const Duration(seconds: 1), (_) {
      unawaited(_pollBackgroundProgress());
    });
  }

  void _stopBackgroundProgressPolling() {
    _backgroundProgressPollTimer?.cancel();
    _backgroundProgressPollTimer = null;
  }

  Future<void> _pollBackgroundProgress() async {
    if (!supportsBackgroundModelDownload ||
        !_aiModelDownloading ||
        _aiModelTaskStatus == DownloadTaskStatus.paused) {
      return;
    }

    final path = _aiModelDownloadTargetPath;
    if (path == null || path.trim().isEmpty) {
      _refreshStallState();
      return;
    }

    try {
      final file = File(path);
      if (!await file.exists()) {
        _refreshStallState();
        return;
      }

      final bytes = await file.length();
      var changed = false;

      if (bytes >= 0 && bytes != _aiModelDownloadedBytes) {
        _aiModelDownloadedBytes = bytes;
        if (_aiModelDownloadTotalBytes > 0) {
          _aiModelDownloadProgress =
              (bytes / _aiModelDownloadTotalBytes).clamp(0.0, 1.0);
        }

        _updateDownloadSpeed(bytes);
        changed = true;
      }

      if (_refreshStallState()) {
        changed = true;
      }

      if (changed) {
        notifyListeners();
      }
    } catch (_) {
      if (_refreshStallState()) {
        notifyListeners();
      }
    }
  }

  bool _refreshStallState() {
    if (!_aiModelDownloading ||
        _aiModelTaskStatus == DownloadTaskStatus.paused) {
      final wasStalled = _aiModelDownloadStalled;
      _aiModelDownloadStalled = false;
      return wasStalled;
    }

    final progressAt = _lastDownloadProgressAt;
    if (progressAt == null) {
      return false;
    }

    final stalled =
        DateTime.now().difference(progressAt) >= _downloadStallThreshold;
    if (stalled == _aiModelDownloadStalled) {
      return false;
    }

    _aiModelDownloadStalled = stalled;
    return true;
  }

  String _formatBytes(num bytes) {
    const units = <String>['B', 'KB', 'MB', 'GB'];
    var value = bytes.toDouble();
    var unitIndex = 0;

    while (value >= 1024 && unitIndex < units.length - 1) {
      value /= 1024;
      unitIndex++;
    }

    final decimals = value >= 100 || unitIndex == 0 ? 0 : 1;
    return '${value.toStringAsFixed(decimals)} ${units[unitIndex]}';
  }

  void _bindDownloadPort() {
    if (!supportsBackgroundModelDownload) {
      return;
    }

    final registered = IsolateNameServer.registerPortWithName(
      _downloadPort.sendPort,
      _downloadPortName,
    );
    if (!registered) {
      IsolateNameServer.removePortNameMapping(_downloadPortName);
      IsolateNameServer.registerPortWithName(
        _downloadPort.sendPort,
        _downloadPortName,
      );
    }

    _downloadPort.listen(_onDownloadIsolateMessage);
    FlutterDownloader.registerCallback(SettingsProvider.downloadCallback);
  }

  Future<void> _onDownloadIsolateMessage(dynamic raw) async {
    if (raw is! List || raw.length < 3) {
      return;
    }

    final taskId = raw[0] as String?;
    final statusValue = raw[1] as int?;
    final progress = raw[2] as int?;

    if (taskId == null || statusValue == null || progress == null) {
      return;
    }

    if (_aiModelDownloadTaskId != null && _aiModelDownloadTaskId != taskId) {
      return;
    }

    final status = _statusFromValue(statusValue);
    _aiModelTaskStatus = status;
    _applyLiveProgressFromPercent(progress);

    if (status == DownloadTaskStatus.running ||
        status == DownloadTaskStatus.enqueued) {
      _aiModelDownloading = true;
      _aiModelDownloadError = null;
      _startBackgroundProgressPolling();
      notifyListeners();
      return;
    }

    if (status == DownloadTaskStatus.paused) {
      _aiModelDownloading = false;
      _aiModelDownloadBytesPerSecond = 0;
      _aiModelDownloadStalled = false;
      _stopBackgroundProgressPolling();
      notifyListeners();
      return;
    }

    if (status == DownloadTaskStatus.complete) {
      _aiModelDownloading = false;
      _aiModelDownloadStalled = false;
      _aiModelDownloadBytesPerSecond = 0;
      _aiModelDownloadProgress = 1;
      if (_aiModelDownloadTotalBytes > 0) {
        _aiModelDownloadedBytes = _aiModelDownloadTotalBytes;
      }

      final completedPath = await _resolveCompletedDownloadPath(taskId);
      if (completedPath != null && completedPath.trim().isNotEmpty) {
        await setAiModelPath(completedPath);
      }

      _aiModelDownloadTaskId = null;
      _aiModelDownloadTargetPath = null;
      _aiModelDownloadError = null;
      _stopBackgroundProgressPolling();
      await _clearPersistedActiveDownload();
      notifyListeners();
      return;
    }

    if (status == DownloadTaskStatus.failed ||
        status == DownloadTaskStatus.canceled) {
      _aiModelDownloading = false;
      _aiModelDownloadStalled = false;
      _aiModelDownloadBytesPerSecond = 0;
      _aiModelDownloadError = status == DownloadTaskStatus.failed
          ? 'Falha no download do modelo. Tente novamente.'
          : 'Download cancelado.';
      _aiModelDownloadTaskId = null;
      _aiModelDownloadTargetPath = null;
      _stopBackgroundProgressPolling();
      await _clearPersistedActiveDownload();
      notifyListeners();
    }
  }

  Future<void> _recoverBackgroundDownloadState() async {
    final taskId = _aiModelDownloadTaskId;
    if (taskId == null || taskId.trim().isEmpty) {
      return;
    }

    try {
      final tasks = await FlutterDownloader.loadTasks();
      if (tasks == null || tasks.isEmpty) {
        _aiModelDownloading = false;
        _aiModelTaskStatus = DownloadTaskStatus.undefined;
        _aiModelDownloadTaskId = null;
        _aiModelDownloadTargetPath = null;
        _stopBackgroundProgressPolling();
        await _clearPersistedActiveDownload();
        return;
      }

      DownloadTask? matched;
      for (final item in tasks) {
        if (item.taskId == taskId) {
          matched = item;
          break;
        }
      }

      if (matched == null) {
        _aiModelDownloading = false;
        _aiModelTaskStatus = DownloadTaskStatus.undefined;
        _aiModelDownloadTaskId = null;
        _aiModelDownloadTargetPath = null;
        _stopBackgroundProgressPolling();
        await _clearPersistedActiveDownload();
        return;
      }

      _applyLiveProgressFromPercent(matched.progress);
      _aiModelTaskStatus = matched.status;

      if (matched.status == DownloadTaskStatus.running ||
          matched.status == DownloadTaskStatus.enqueued) {
        _aiModelDownloading = true;
        _startBackgroundProgressPolling();
        return;
      }

      if (matched.status == DownloadTaskStatus.paused) {
        _aiModelDownloading = false;
        _aiModelDownloadBytesPerSecond = 0;
        _aiModelDownloadStalled = false;
        _stopBackgroundProgressPolling();
        return;
      }

      if (matched.status == DownloadTaskStatus.complete) {
        _aiModelDownloading = false;
        _aiModelDownloadStalled = false;
        _aiModelDownloadBytesPerSecond = 0;
        _aiModelDownloadProgress = 1;
        final path =
            await _resolveCompletedDownloadPath(taskId, fallbackTask: matched);
        if (path != null && path.trim().isNotEmpty) {
          await setAiModelPath(path);
        }
        _aiModelDownloadTaskId = null;
        _aiModelDownloadTargetPath = null;
        _stopBackgroundProgressPolling();
        await _clearPersistedActiveDownload();
        return;
      }

      if (matched.status == DownloadTaskStatus.failed ||
          matched.status == DownloadTaskStatus.canceled) {
        _aiModelDownloading = false;
        _aiModelDownloadStalled = false;
        _aiModelDownloadBytesPerSecond = 0;
        _aiModelDownloadError = matched.status == DownloadTaskStatus.failed
            ? 'Falha no download do modelo. Tente novamente.'
            : 'Download cancelado.';
        _aiModelDownloadTaskId = null;
        _aiModelDownloadTargetPath = null;
        _stopBackgroundProgressPolling();
        await _clearPersistedActiveDownload();
      }
    } catch (_) {
      // If task recovery fails, user can start a new download manually.
    }
  }

  Future<String?> _resolveCompletedDownloadPath(
    String taskId, {
    DownloadTask? fallbackTask,
  }) async {
    final targetPath = _aiModelDownloadTargetPath;
    if (targetPath != null && targetPath.trim().isNotEmpty) {
      final file = File(targetPath);
      if (await file.exists()) {
        return file.path;
      }
    }

    DownloadTask? task = fallbackTask;
    if (task == null) {
      final tasks = await FlutterDownloader.loadTasks();
      if (tasks != null) {
        for (final item in tasks) {
          if (item.taskId == taskId) {
            task = item;
            break;
          }
        }
      }
    }

    if (task == null) {
      return null;
    }

    final fileName = task.filename;
    if (fileName == null || fileName.trim().isEmpty) {
      return null;
    }

    final filePath = p.join(task.savedDir, fileName);
    final file = File(filePath);
    if (await file.exists()) {
      return file.path;
    }

    return null;
  }

  Future<void> _persistActiveDownload({
    required String taskId,
    required String targetPath,
    required int totalBytes,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefAiDownloadTaskId, taskId);
    await prefs.setString(_prefAiDownloadTargetPath, targetPath);
    await prefs.setInt(_prefAiDownloadTotalBytes, totalBytes);
  }

  Future<void> _clearPersistedActiveDownload() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_prefAiDownloadTaskId);
    await prefs.remove(_prefAiDownloadTargetPath);
    await prefs.remove(_prefAiDownloadTotalBytes);
  }

  DownloadTaskStatus _statusFromValue(int value) {
    try {
      return DownloadTaskStatus.fromInt(value);
    } catch (_) {
      return DownloadTaskStatus.undefined;
    }
  }

  @pragma('vm:entry-point')
  static void downloadCallback(String id, int status, int progress) {
    final sendPort = IsolateNameServer.lookupPortByName(_downloadPortName);
    sendPort?.send(<dynamic>[id, status, progress]);
  }

  @override
  void dispose() {
    _stopBackgroundProgressPolling();
    IsolateNameServer.removePortNameMapping(_downloadPortName);
    _downloadPort.close();
    super.dispose();
  }
}

class _DownloadPreflightResult {
  const _DownloadPreflightResult({
    required this.allowed,
    this.totalBytes = 0,
    this.message,
  });

  final bool allowed;
  final int totalBytes;
  final String? message;
}
