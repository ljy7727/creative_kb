import 'package:drift/drift.dart';

import '../db/database.dart';
import 'model_catalog.dart';
import 'providers.dart';

typedef ChatModelChoice = ({ProviderRow provider, ModelRow model});

/// Explicit tags take precedence; untagged legacy/fetched models use the
/// catalog heuristic so an embedding model cannot briefly enable chat actions.
bool isChatModel(ModelRow model) {
  if (!model.isActive) return false;
  final info = modelInfoFromRow(model);
  final tags = info.tags.isEmpty ? ModelTagger.tag(model.modelId) : info.tags;
  return !tags.contains(ModelTags.embedding);
}

class ChatModelAvailability {
  ChatModelAvailability(this.db);

  final AppDatabase db;

  JoinedSelectStatement<HasResultSet, dynamic> _query() =>
      db.select(db.models).join([
          innerJoin(
            db.providers,
            db.providers.id.equalsExp(db.models.providerId),
          ),
        ])
        ..where(db.providers.presetCode.equals(DeepSeekProvider.code))
        ..orderBy([
          OrderingTerm.asc(db.providers.id),
          OrderingTerm.asc(db.models.id),
        ]);

  List<ChatModelChoice> _choices(List<TypedResult> rows) => [
    for (final row in rows)
      if ((row.readTable(db.providers).keyRef ?? '').trim().isNotEmpty &&
          isChatModel(row.readTable(db.models)))
        (
          provider: row.readTable(db.providers),
          model: row.readTable(db.models),
        ),
  ];

  Future<List<ChatModelChoice>> get() async => _choices(await _query().get());

  /// The join observes both tables, including model insertions and tag edits.
  Stream<List<ChatModelChoice>> watch() => _query().watch().map(_choices);
}
