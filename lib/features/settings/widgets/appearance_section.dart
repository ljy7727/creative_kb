import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/platform/device_channel.dart';
import '../../../shared/appearance/app_palette.dart';
import '../../../shared/appearance/photo_library.dart';
import '../../../shared/appearance/scene_view.dart';
import '../../../shared/theme.dart';
import '../providers/appearance_provider.dart';
import 'settings_section.dart';

/// 外观：背景图片、动态主题、桌面图标。选好立即生效。
class AppearanceSection extends StatelessWidget {
  const AppearanceSection({super.key});

  @override
  Widget build(BuildContext context) => const Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: AppTheme.sectionGap,
    children: [_PhotoCard(), _ThemeCard(), _IconCard()],
  );
}

class _SwitchRow extends StatelessWidget {
  const _SwitchRow({
    super.key,
    required this.title,
    required this.note,
    required this.value,
    required this.onChanged,
  });

  final String title;
  final String note;
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) => SwitchListTile(
    contentPadding: EdgeInsets.zero,
    title: Text(title),
    subtitle: Text(note),
    value: value,
    onChanged: onChanged,
  );
}

class _PhotoCard extends ConsumerStatefulWidget {
  const _PhotoCard();

  @override
  ConsumerState<_PhotoCard> createState() => _PhotoCardState();
}

class _PhotoCardState extends ConsumerState<_PhotoCard> {
  bool _adding = false;

  Future<void> _add() async {
    if (_adding) return;
    setState(() => _adding = true);
    var failed = 0;
    var saved = 0;
    try {
      final files = await FilePicker.pickFiles(type: FileType.image);
      final controller = ref.read(appearanceProvider.notifier);
      for (final file in files) {
        try {
          await controller.addPhoto(await file.xFile.readAsBytes(), file.name);
          saved++;
        } catch (_) {
          failed++;
        }
      }
    } catch (_) {
      failed++;
    }
    if (!mounted) return;
    setState(() => _adding = false);
    final enabled = ref.read(appearanceProvider).photoEnabled;
    final message = [
      if (saved > 0) enabled ? '图片已存进软件并换上。' : '图片已存进软件，打开开关就会生效。',
      if (failed > 0) '有 $failed 张没能保存，请换一张试试。',
    ].join();
    if (message.isEmpty) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _delete(BackgroundPhoto photo) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('删除这张图片？'),
        content: const Text('只删除保存在藏墨阁里的这一份，相册里的原图不受影响。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('删除'),
          ),
        ],
      ),
    );
    if (yes == true) {
      await ref.read(appearanceProvider.notifier).deletePhoto(photo);
    }
  }

  @override
  Widget build(BuildContext context) {
    final look = ref.watch(appearanceProvider);
    final theme = Theme.of(context);
    return SettingsSection(
      title: '背景图片',
      subtitle: '图片会存进藏墨阁，相册里删掉原图也能继续用。',
      children: [
        _SwitchRow(
          key: const ValueKey('photo-switch'),
          title: '使用背景图片',
          note: look.photos.isEmpty
              ? '先添加一张图片'
              : look.photoEnabled
              ? '正在显示选中的图片'
              : '已关闭，显示下面选的主题；图片都还在，点一张也能直接用',
          value: look.activePhoto != null,
          onChanged: look.photos.isEmpty
              ? null
              : ref.read(appearanceProvider.notifier).setPhotoEnabled,
        ),
        const SizedBox(height: AppTheme.controlGap),
        SizedBox(
          height: 150,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              _PhotoFrame(
                onTap: _adding ? null : _add,
                child: Column(
                  key: const ValueKey('photo-add'),
                  mainAxisAlignment: MainAxisAlignment.center,
                  spacing: AppTheme.controlGap,
                  children: [
                    if (_adding)
                      const SizedBox.square(
                        dimension: 22,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    else
                      Icon(
                        Icons.add_photo_alternate_outlined,
                        color: theme.colorScheme.primary,
                      ),
                    Text(
                      _adding ? '正在保存' : '添加图片',
                      style: theme.textTheme.labelMedium,
                    ),
                  ],
                ),
              ),
              for (final photo in look.photos)
                _PhotoFrame(
                  key: ValueKey(photo.name),
                  chosen: look.activePhoto?.name == photo.name,
                  label: '背景图片',
                  onTap: () =>
                      ref.read(appearanceProvider.notifier).usePhoto(photo),
                  onDelete: () => _delete(photo),
                  child: Image.file(
                    photo.file,
                    fit: BoxFit.cover,
                    cacheWidth: 300,
                    errorBuilder: (_, _, _) =>
                        const Icon(Icons.broken_image_outlined),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _PhotoFrame extends StatelessWidget {
  const _PhotoFrame({
    super.key,
    required this.child,
    required this.onTap,
    this.onDelete,
    this.chosen = false,
    this.label,
  });

  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onDelete;
  final bool chosen;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(right: AppTheme.panelGap),
      child: SizedBox(
        width: 88,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Semantics(
              button: true,
              selected: chosen,
              label: label,
              child: Material(
                color: scheme.surfaceContainer,
                shape: _outline(scheme, chosen),
                clipBehavior: Clip.antiAlias,
                child: InkWell(onTap: onTap, child: child),
              ),
            ),
            if (chosen) const Positioned(left: 6, top: 6, child: _ChosenMark()),
            if (onDelete != null)
              Positioned(
                right: 0,
                top: 0,
                child: IconButton(
                  tooltip: '删除图片',
                  onPressed: onDelete,
                  icon: const DecoratedBox(
                    decoration: BoxDecoration(
                      color: Colors.black54,
                      shape: BoxShape.circle,
                    ),
                    child: Padding(
                      padding: EdgeInsets.all(AppTheme.smallGap),
                      child: Icon(Icons.close, size: 14, color: Colors.white),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

ShapeBorder _outline(ColorScheme scheme, bool chosen) => RoundedRectangleBorder(
  borderRadius: AppTheme.panelCorners,
  side: BorderSide(
    color: chosen ? scheme.primary : scheme.outlineVariant,
    width: chosen ? 3 : 1,
  ),
);

class _ChosenMark extends StatelessWidget {
  const _ChosenMark();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(color: scheme.primary, shape: BoxShape.circle),
      child: Padding(
        padding: const EdgeInsets.all(3),
        child: Icon(Icons.check, size: 14, color: scheme.onPrimary),
      ),
    );
  }
}

class _ThemeCard extends ConsumerStatefulWidget {
  const _ThemeCard();

  @override
  ConsumerState<_ThemeCard> createState() => _ThemeCardState();
}

class _ThemeCardState extends ConsumerState<_ThemeCard> {
  String? _group;

  Future<void> _use(AppPalette palette) async {
    final hadPhoto = ref.read(appearanceProvider).activePhoto != null;
    final messenger = ScaffoldMessenger.of(context);
    await ref.read(appearanceProvider.notifier).useTheme(palette.id);
    if (hadPhoto) {
      messenger.showSnackBar(
        SnackBar(content: Text('已换成「${palette.name}」，背景图片先关掉了，图片还在。')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final look = ref.watch(appearanceProvider);
    final group = _group ?? look.palette.group;
    final controller = ref.read(appearanceProvider.notifier);
    return SettingsSection(
      title: '主题',
      subtitle: look.activePhoto != null
          ? '正在显示背景图片。点一套主题就会换成主题画面，图片保留。'
          : !look.motion
          ? '画面定住不动，更省电。'
          : look.powerSaving
          ? '手机正在省电，画面先定住。'
          : '画面会动，只在打开应用时播放。',
      children: [
        SizedBox(
          width: double.infinity,
          child: SegmentedButton<bool>(
            key: const ValueKey('motion-selector'),
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: true, label: Text('动态主题')),
              ButtonSegment(value: false, label: Text('静态主题')),
            ],
            selected: {look.motion},
            onSelectionChanged: (value) => controller.setMotion(value.first),
          ),
        ),
        const SizedBox(height: AppTheme.panelGap),
        LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _Grid(
                  columns: width / scale >= 280 ? 4 : 2,
                  gap: AppTheme.controlGap,
                  children: [
                    for (final name in AppPalette.groups)
                      _GroupTab(
                        name: name,
                        chosen: name == group,
                        onTap: () => setState(() => _group = name),
                      ),
                  ],
                ),
                const SizedBox(height: AppTheme.sectionGap),
                _Grid(
                  columns: (width / 150).floor().clamp(2, 5),
                  gap: AppTheme.panelGap,
                  children: [
                    for (final palette in AppPalette.all)
                      if (palette.group == group)
                        _ThemeTile(
                          key: ValueKey('theme-${palette.id}'),
                          palette: palette,
                          chosen:
                              look.activePhoto == null &&
                              palette.id == look.themeId,
                          onTap: () => _use(palette),
                        ),
                  ],
                ),
              ],
            );
          },
        ),
      ],
    );
  }
}

/// 等宽格子，行列对齐。
class _Grid extends StatelessWidget {
  const _Grid({
    required this.columns,
    required this.gap,
    required this.children,
  });

  final int columns;
  final double gap;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Column(
    spacing: gap,
    children: [
      for (var start = 0; start < children.length; start += columns)
        Row(
          spacing: gap,
          children: [
            for (var i = start; i < start + columns; i++)
              Expanded(
                child: i < children.length ? children[i] : const SizedBox(),
              ),
          ],
        ),
    ],
  );
}

class _GroupTab extends StatelessWidget {
  const _GroupTab({
    required this.name,
    required this.chosen,
    required this.onTap,
  });

  final String name;
  final bool chosen;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Semantics(
      button: true,
      selected: chosen,
      child: Material(
        color: chosen ? scheme.primary : scheme.surfaceContainer,
        borderRadius: AppTheme.controlCorners,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: AppTheme.touchTarget),
            alignment: Alignment.center,
            child: Text(
              name,
              maxLines: 1,
              softWrap: false,
              style: theme.textTheme.labelMedium?.copyWith(
                color: chosen ? scheme.onPrimary : scheme.onSurface,
                fontWeight: chosen ? FontWeight.w600 : null,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 主题格子：真实画面加该主题自己的文字颜色。
class _ThemeTile extends StatelessWidget {
  const _ThemeTile({
    super.key,
    required this.palette,
    required this.chosen,
    required this.onTap,
  });

  final AppPalette palette;
  final bool chosen;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final system = palette.id == AppPalette.classicSystem.id;
    return Semantics(
      button: true,
      selected: chosen,
      child: Material(
        color: palette.card,
        shape: _outline(theme.colorScheme, chosen),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                height: palette.scene ? 132 : 64,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (palette.scene)
                      SceneStill(id: palette.id, focus: -0.08)
                    else
                      Row(
                        children: [
                          for (final color in [
                            palette.page,
                            palette.accent,
                            if (system) AppPalette.classicDark.page,
                          ])
                            Expanded(
                              child: ColoredBox(
                                color: color,
                                child: const SizedBox.expand(),
                              ),
                            ),
                        ],
                      ),
                    if (chosen)
                      const Positioned(right: 8, top: 8, child: _ChosenMark()),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      palette.name,
                      maxLines: 1,
                      style: theme.textTheme.titleSmall?.copyWith(
                        color: palette.accent,
                      ),
                    ),
                    Text(
                      palette.note,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: palette.muted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 桌面图标，只有安卓能换。
class _IconCard extends ConsumerStatefulWidget {
  const _IconCard();

  @override
  ConsumerState<_IconCard> createState() => _IconCardState();
}

class _IconCardState extends ConsumerState<_IconCard> {
  LauncherIcon? _current;

  @override
  void initState() {
    super.initState();
    _read();
  }

  Future<void> _read() async {
    final channel = ref.read(deviceChannelProvider);
    if (!channel.supportsIcons) return;
    try {
      final icon = await channel.currentIcon();
      if (mounted) setState(() => _current = icon);
    } on PlatformException catch (_) {
      // 读不到就不标出当前图标，仍可点选。
    }
  }

  Future<void> _use(LauncherIcon icon) async {
    if (icon == _current) return;
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(deviceChannelProvider).useIcon(icon);
      if (!mounted) return;
      setState(() => _current = icon);
      messenger.showSnackBar(
        SnackBar(content: Text('桌面图标已换成「${icon.label}」，手机桌面可能要等几秒才更新。')),
      );
    } on PlatformException catch (_) {
      messenger.showSnackBar(const SnackBar(content: Text('图标没换成，请再试一次。')));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!ref.watch(deviceChannelProvider).supportsIcons) {
      return const SizedBox.shrink();
    }
    final theme = Theme.of(context);
    return SettingsSection(
      title: '桌面图标',
      subtitle: '换图标后，手动放在桌面上的旧图标可能会消失，从应用列表里重新拖一次就好。',
      children: [
        _Grid(
          columns: 4,
          gap: AppTheme.panelGap,
          children: [
            for (final icon in LauncherIcon.values)
              Semantics(
                button: true,
                selected: icon == _current,
                child: InkWell(
                  key: ValueKey('icon-${icon.id}'),
                  borderRadius: AppTheme.panelCorners,
                  onTap: () => _use(icon),
                  child: Column(
                    spacing: 6,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(3),
                        decoration: ShapeDecoration(
                          shape: RoundedRectangleBorder(
                            borderRadius: AppTheme.appleCorners,
                            side: BorderSide(
                              width: 3,
                              color: icon == _current
                                  ? theme.colorScheme.primary
                                  : Colors.transparent,
                            ),
                          ),
                        ),
                        child: Image.asset(
                          icon.asset,
                          width: 56,
                          height: 56,
                          filterQuality: FilterQuality.medium,
                          excludeFromSemantics: true,
                        ),
                      ),
                      Text(
                        icon.label,
                        maxLines: 1,
                        softWrap: false,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: icon == _current
                              ? theme.colorScheme.primary
                              : null,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}
