import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;

import 'readable_veil.dart';

/// 存在应用里的一张背景图。明暗和遮罩浓度写在文件名里，随备份一起走。
class BackgroundPhoto {
  const BackgroundPhoto({
    required this.file,
    required this.dark,
    required this.veil,
  });

  final File file;
  final bool dark;
  final double veil;

  String get name => p.basename(file.path);

  static final _pattern = RegExp(r'^\d+_([dl])(\d{2})\.[a-z0-9]+$');

  /// 文件名不是本应用生成的格式时返回 null。
  static BackgroundPhoto? parse(File file) {
    final match = _pattern.firstMatch(p.basename(file.path));
    if (match == null) return null;
    return BackgroundPhoto(
      file: file,
      dark: match[1] == 'd',
      veil: int.parse(match[2]!) / 100,
    );
  }
}

/// 背景图库：选中的图片整份复制进数据目录，相册里删掉原图也不受影响。
class PhotoLibrary {
  const PhotoLibrary(this.directory);

  final Directory directory;

  static const folder = 'backgrounds';

  /// 新加的在前。
  List<BackgroundPhoto> list() {
    if (!directory.existsSync()) return const [];
    return [
      for (final entity in directory.listSync())
        if (entity is File) ?BackgroundPhoto.parse(entity),
    ]..sort((a, b) => b.name.compareTo(a.name));
  }

  BackgroundPhoto? find(String? name) {
    // 名称来自数据库，导入的备份可能含路径，只认图库目录里的文件。
    if (name == null || p.basename(name) != name) return null;
    final file = File(p.join(directory.path, name));
    return file.existsSync() ? BackgroundPhoto.parse(file) : null;
  }

  /// 保存一张图片；打不开的格式抛异常，不留下残缺文件。
  Future<BackgroundPhoto> add(Uint8List bytes, String originalName) async {
    final tone = await PictureTone.read(bytes);
    await directory.create(recursive: true);
    final raw = p.extension(originalName).replaceFirst('.', '').toLowerCase();
    final ext = RegExp(r'^[a-z0-9]{2,5}$').hasMatch(raw) ? raw : 'jpg';
    final veil = (tone.veil * 100).round().clamp(10, 99);
    var stamp = DateTime.now().microsecondsSinceEpoch;
    File target() => File(
      p.join(directory.path, '${stamp}_${tone.dark ? 'd' : 'l'}$veil.$ext'),
    );
    while (target().existsSync()) {
      stamp++;
    }
    final file = target();
    final part = File('${file.path}.part');
    await part.writeAsBytes(bytes, flush: true);
    await part.rename(file.path);
    return BackgroundPhoto.parse(file)!;
  }

  Future<void> delete(BackgroundPhoto photo) async {
    if (photo.file.existsSync()) await photo.file.delete();
  }
}
