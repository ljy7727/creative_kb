// 备忘录图片存储：删除只作用于图片目录内，防止导入的路径删到别处。
import 'dart:io';

import 'package:creative_kb/features/memos/services/memo_image_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void main() {
  test('目录外的路径不删除，目录内的照常删除', () async {
    final root = await Directory.systemTemp.createTemp('creative_kb_memo');
    addTearDown(() => root.delete(recursive: true));
    final store = MemoImageStore(baseDirResolver: () async => root);
    final outside = File(p.join(root.path, 'important.db'))
      ..writeAsStringSync('x');
    final inside = File(p.join(root.path, 'memos', 'a.jpg'))
      ..createSync(recursive: true);

    await store.delete(outside.path);
    await store.delete(p.join(root.path, 'memos', '..', 'important.db'));
    await store.delete(inside.path);

    expect(outside.existsSync(), isTrue);
    expect(inside.existsSync(), isFalse);
  });
}
