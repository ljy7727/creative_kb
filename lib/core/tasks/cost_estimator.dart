import 'dart:convert';

import '../db/database.dart';
import '../seed/price_table.dart';

class ModelPrice {
  const ModelPrice({
    required this.model,
    required this.inputPerMillion,
    required this.outputPerMillion,
  });

  final String model;
  final double inputPerMillion;
  final double outputPerMillion;

  Map<String, Object> toJson() => {
    'model': model,
    'input': inputPerMillion,
    'output': outputPerMillion,
  };
}

/// Custom prices use exact model IDs and apply only to future usage records.
class CostEstimator {
  CostEstimator(this.db);

  static const settingKey = 'usage.model_prices';
  final AppDatabase db;

  Future<List<ModelPrice>> load() async {
    final raw = await db.appSettingsDao.get(settingKey);
    if (raw == null) return const [];
    try {
      final data = jsonDecode(raw);
      if (data is! List) return const [];
      final prices = <ModelPrice>[];
      for (final row in data) {
        if (row is! Map ||
            row['model'] is! String ||
            row['input'] is! num ||
            row['output'] is! num) {
          continue;
        }
        final input = (row['input'] as num).toDouble();
        final output = (row['output'] as num).toDouble();
        final model = (row['model'] as String).trim();
        if (model.isEmpty ||
            !input.isFinite ||
            !output.isFinite ||
            input < 0 ||
            output < 0) {
          continue;
        }
        prices.add(
          ModelPrice(
            model: model,
            inputPerMillion: input,
            outputPerMillion: output,
          ),
        );
      }
      return prices;
    } on FormatException {
      return const [];
    }
  }

  Future<void> save(List<ModelPrice> prices) async {
    final seen = <String>{};
    for (final price in prices) {
      if (price.model.trim().isEmpty ||
          !seen.add(price.model.trim()) ||
          !price.inputPerMillion.isFinite ||
          !price.outputPerMillion.isFinite ||
          price.inputPerMillion < 0 ||
          price.outputPerMillion < 0) {
        throw const FormatException('模型名须唯一，单价须为非负的有限数字');
      }
    }
    await db.appSettingsDao.set(
      settingKey,
      jsonEncode([
        for (final price in prices)
          {...price.toJson(), 'model': price.model.trim()},
      ]),
    );
  }

  Future<double?> estimate({
    required String modelId,
    required int inputTokens,
    required int outputTokens,
  }) async {
    for (final price in await load()) {
      if (price.model == modelId) {
        return (inputTokens * price.inputPerMillion +
                outputTokens * price.outputPerMillion) /
            1000000;
      }
    }
    return PriceTable.estimateCost(
      modelId: modelId,
      inputTokens: inputTokens,
      outputTokens: outputTokens,
    );
  }
}
