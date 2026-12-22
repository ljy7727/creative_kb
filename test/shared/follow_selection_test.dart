import 'package:creative_kb/shared/workspace_frame.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('筛选后右侧详情跟随列表', () {
    int? follow(int? selected, List<int> visible) =>
        followSelection(selected, all: const [1, 2, 3], visible: visible);

    expect(follow(null, [2, 3]), 2, reason: '没有选择时取第一条');
    expect(follow(3, [2, 3]), 3, reason: '仍可见则不变');
    expect(follow(1, [2, 3]), 2, reason: '被筛掉则换成第一条');
    expect(follow(1, []), 1, reason: '没有结果时保留');
    expect(follow(9, [2, 3]), 9, reason: '刚新建、列表未刷新时保留');
  });
}
