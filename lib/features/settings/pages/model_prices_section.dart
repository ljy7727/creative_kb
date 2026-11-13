import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/tasks/cost_estimator.dart';
import '../providers/settings_providers.dart';

final _pricesProvider = FutureProvider<List<ModelPrice>>((ref) async {
  final db = ref.watch(settingsDbProvider);
  if (db == null) return const [];
  return CostEstimator(db).load();
});

class ModelPricesSection extends ConsumerWidget {
  const ModelPricesSection({super.key});

  Future<void> _edit(
    BuildContext context,
    WidgetRef ref,
    ModelPrice? price,
  ) async {
    final db = ref.read(settingsDbProvider);
    if (db == null) return;
    final result = await showDialog<ModelPrice>(
      context: context,
      builder: (_) => _ModelPriceDialog(price: price),
    );
    if (!context.mounted) return;
    if (result == null) return;
    try {
      final estimator = CostEstimator(db);
      final prices = await estimator.load();
      await estimator.save([
        for (final item in prices)
          if (item.model != result.model) item,
        result,
      ]);
      if (context.mounted) ref.invalidate(_pricesProvider);
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('单价保存失败，请重试')));
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('模型单价', style: theme.textTheme.titleMedium),
            const SizedBox(height: 4),
            Text(
              '覆盖内置参考价格，仅影响后续记账；未配置的模型沿用内置价格或显示「—」。',
              style: theme.textTheme.bodySmall,
            ),
            ref
                .watch(_pricesProvider)
                .when(
                  loading: () => const LinearProgressIndicator(),
                  error: (_, _) => TextButton(
                    onPressed: () => ref.invalidate(_pricesProvider),
                    child: const Text('读取失败，重试'),
                  ),
                  data: (prices) => Column(
                    children: [
                      for (final price in prices)
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(
                            price.model,
                            overflow: TextOverflow.ellipsis,
                          ),
                          subtitle: Text(
                            '输入 ${price.inputPerMillion} / 输出 ${price.outputPerMillion} 元',
                          ),
                          onTap: () => _edit(context, ref, price),
                          trailing: IconButton(
                            tooltip: '恢复默认单价',
                            icon: const Icon(Icons.restore),
                            onPressed: () async {
                              try {
                                final estimator = CostEstimator(
                                  ref.read(settingsDbProvider)!,
                                );
                                final current = await estimator.load();
                                await estimator.save(
                                  current
                                      .where(
                                        (item) => item.model != price.model,
                                      )
                                      .toList(),
                                );
                                if (context.mounted) {
                                  ref.invalidate(_pricesProvider);
                                }
                              } catch (_) {
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text('恢复默认单价失败，请重试'),
                                    ),
                                  );
                                }
                              }
                            },
                          ),
                        ),
                    ],
                  ),
                ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: () => _edit(context, ref, null),
              icon: const Icon(Icons.add),
              label: const Text('添加模型单价'),
            ),
          ],
        ),
      ),
    );
  }
}

class _ModelPriceDialog extends StatefulWidget {
  const _ModelPriceDialog({this.price});
  final ModelPrice? price;

  @override
  State<_ModelPriceDialog> createState() => _ModelPriceDialogState();
}

class _ModelPriceDialogState extends State<_ModelPriceDialog> {
  late final model = TextEditingController(text: widget.price?.model);
  late final input = TextEditingController(
    text: widget.price?.inputPerMillion.toString(),
  );
  late final output = TextEditingController(
    text: widget.price?.outputPerMillion.toString(),
  );
  final form = GlobalKey<FormState>();

  @override
  void dispose() {
    model.dispose();
    input.dispose();
    output.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.price == null ? '添加模型单价' : '修改模型单价'),
    content: SizedBox(
      width: 420,
      child: SingleChildScrollView(
        child: Form(
          key: form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: model,
                readOnly: widget.price != null,
                decoration: const InputDecoration(labelText: '模型 ID（精确匹配）'),
                validator: (value) =>
                    (value?.trim().isEmpty ?? true) ? '请填写模型 ID' : null,
              ),
              for (final entry in [
                (input, '输入单价（元 / 百万 token）'),
                (output, '输出单价（元 / 百万 token）'),
              ]) ...[
                const SizedBox(height: 12),
                TextFormField(
                  controller: entry.$1,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: InputDecoration(labelText: entry.$2),
                  validator: (value) {
                    final number = double.tryParse(value?.trim() ?? '');
                    return number == null || !number.isFinite || number < 0
                        ? '请输入大于或等于 0 的有限数字'
                        : null;
                  },
                ),
              ],
            ],
          ),
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('取消'),
      ),
      FilledButton(
        onPressed: () {
          if (!form.currentState!.validate()) return;
          Navigator.pop(
            context,
            ModelPrice(
              model: model.text.trim(),
              inputPerMillion: double.parse(input.text.trim()),
              outputPerMillion: double.parse(output.text.trim()),
            ),
          );
        },
        child: const Text('保存'),
      ),
    ],
  );
}
