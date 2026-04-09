import 'dart:convert';

import 'package:flutter/services.dart';

import '../../models/ai_model_catalog.dart';

class ModelAllowlistService {
  const ModelAllowlistService();

  static const String defaultAssetPath =
      'assets/ai/model_allowlist_1_0_11.json';

  Future<List<AiModelCatalogItem>> loadFromAsset({
    String assetPath = defaultAssetPath,
  }) async {
    try {
      final raw = await rootBundle.loadString(assetPath);
      final map = jsonDecode(raw) as Map<String, dynamic>;
      final models = map['models'] as List<dynamic>? ?? const [];
      return models
          .whereType<Map>()
          .map((item) =>
              AiModelCatalogItem.fromMap(item.cast<String, dynamic>()))
          .where((item) =>
              item.name.trim().isNotEmpty &&
              item.modelId.trim().isNotEmpty &&
              item.modelFile.trim().isNotEmpty)
          .toList(growable: false);
    } catch (_) {
      return const <AiModelCatalogItem>[];
    }
  }
}
