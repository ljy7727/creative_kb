import 'package:creative_kb/core/db/database.dart';
import 'package:creative_kb/core/tasks/cost_estimator.dart';
import 'package:creative_kb/core/tasks/usage_ledger.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase db;
  late CostEstimator estimator;

  setUp(() {
    db = AppDatabase.inMemory();
    estimator = CostEstimator(db);
  });
  tearDown(() => db.close());

  test(
    'custom prices persist, match exact IDs and fall back to defaults',
    () async {
      await estimator.save(const [
        ModelPrice(
          model: ' custom-model ',
          inputPerMillion: 5,
          outputPerMillion: 20,
        ),
        ModelPrice(
          model: 'deepseek-chat',
          inputPerMillion: 0,
          outputPerMillion: 0,
        ),
      ]);
      expect((await CostEstimator(db).load()).first.model, 'custom-model');
      expect(
        await estimator.estimate(
          modelId: 'custom-model',
          inputTokens: 100000,
          outputTokens: 100000,
        ),
        2.5,
      );
      expect(
        await estimator.estimate(
          modelId: 'custom-model-v2',
          inputTokens: 100,
          outputTokens: 100,
        ),
        isNull,
      );
      expect(
        await estimator.estimate(
          modelId: 'deepseek-chat',
          inputTokens: 100,
          outputTokens: 200,
        ),
        0,
      );
      await estimator.save([]);
      expect(
        await estimator.estimate(
          modelId: 'deepseek-chat',
          inputTokens: 100,
          outputTokens: 200,
        ),
        closeTo(0.0018, 1e-9),
      );
    },
  );

  test(
    'invalid and duplicate prices are rejected without overwriting settings',
    () async {
      await estimator.save(const [
        ModelPrice(model: 'm', inputPerMillion: 1, outputPerMillion: 2),
      ]);
      for (final prices in [
        [const ModelPrice(model: '', inputPerMillion: 1, outputPerMillion: 2)],
        [
          const ModelPrice(
            model: 'm',
            inputPerMillion: -1,
            outputPerMillion: 2,
          ),
        ],
        [
          const ModelPrice(
            model: 'm',
            inputPerMillion: double.infinity,
            outputPerMillion: 2,
          ),
        ],
        [
          const ModelPrice(model: 'm', inputPerMillion: 1, outputPerMillion: 2),
          const ModelPrice(
            model: ' m ',
            inputPerMillion: 2,
            outputPerMillion: 3,
          ),
        ],
      ]) {
        await expectLater(estimator.save(prices), throwsFormatException);
      }
      expect((await estimator.load()).single.inputPerMillion, 1);
      await db.appSettingsDao.set(CostEstimator.settingKey, 'broken JSON');
      expect(await estimator.load(), isEmpty);
    },
  );

  test(
    'usage ledger uses new prices without changing historical estimates',
    () async {
      final ledger = UsageLedger(db);
      Future<void> record() => ledger.writeTaskReports(
        module: 'kb',
        taskType: 'ingest',
        status: UsageStatus.ok,
        reports: const [
          UsageReport(
            providerName: 'test',
            model: 'custom',
            inputTokens: 100000,
            outputTokens: 50000,
          ),
        ],
      );
      await record();
      await estimator.save(const [
        ModelPrice(model: 'custom', inputPerMillion: 10, outputPerMillion: 20),
      ]);
      await record();
      final rows = await db.usageLogDao.recent();
      expect(rows, hasLength(2));
      expect(rows.where((row) => row.costEstimate == null), hasLength(1));
      expect(
        rows.singleWhere((row) => row.costEstimate != null).costEstimate,
        2,
      );
    },
  );
}
