import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/packing_set.dart';
import '../providers/packing_provider.dart';
import 'packing_checklist_screen.dart';

class PackingSetsScreen extends ConsumerStatefulWidget {
  const PackingSetsScreen({super.key});

  @override
  ConsumerState<PackingSetsScreen> createState() => _PackingSetsScreenState();
}

class _PackingSetsScreenState extends ConsumerState<PackingSetsScreen> {
  Offset? _fabOffset;
  bool _fabDragging = false;
  Offset? _startFabOffset;
  Offset? _startGlobalPosition;
  static const double _fabSize = 56.0;
  static const double _fabMargin = 12.0;

  Offset _clampFabOffset(Offset offset, Size size, EdgeInsets viewPadding) {
    // 左右方向: FABを画面内に収める
    final minX = _fabMargin;
    final maxX = size.width - _fabSize - _fabMargin;

    // 上下方向: SafeAreaとAppBarを考慮し、FABが重ならないようにする
    final minY = viewPadding.top + kToolbarHeight + _fabMargin;
    final maxY = size.height - viewPadding.bottom - _fabSize - _fabMargin;

    return Offset(
      offset.dx.clamp(minX, maxX).toDouble(),
      offset.dy.clamp(minY, maxY).toDouble(),
    );
  }

  Future<void> _createSet(BuildContext context, WidgetRef ref) async {
    final ctrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('持ち出しセットを作成'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: const InputDecoration(hintText: '例: 夏キャンプ'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('キャンセル'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('作成'),
          ),
        ],
      ),
    );
    if (ok == true && ctrl.text.trim().isNotEmpty) {
      final id = await ref.read(packingProvider.notifier).createSet(ctrl.text);
      if (context.mounted) {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => PackingChecklistScreen(setId: id),
          ),
        );
      }
    }
    ctrl.dispose();
  }



  Future<void> _renameSet(
    BuildContext context,
    WidgetRef ref,
    PackingSet set,
  ) async {
    final ctrl = TextEditingController(text: set.name);
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('セット名を変更'),
        content: TextField(controller: ctrl, autofocus: true),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('キャンセル'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('保存'),
          ),
        ],
      ),
    );
    if (ok == true && ctrl.text.trim().isNotEmpty) {
      await ref.read(packingProvider.notifier).renameSet(set.id!, ctrl.text);
    }
    ctrl.dispose();
  }

  Future<void> _duplicateSet(
    BuildContext context,
    WidgetRef ref,
    PackingSet set,
  ) async {
    final ctrl = TextEditingController(text: '${set.name} のコピー');
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('セットを複製'),
        content: TextField(controller: ctrl, autofocus: true),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('キャンセル'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('複製'),
          ),
        ],
      ),
    );
    if (ok == true && ctrl.text.trim().isNotEmpty) {
      await ref
          .read(packingProvider.notifier)
          .duplicateSet(set.id!, ctrl.text);
    }
    ctrl.dispose();
  }

  Future<void> _deleteSet(
    BuildContext context,
    WidgetRef ref,
    PackingSet set,
  ) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('セットを削除'),
        content: Text('「${set.name}」を削除します。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('キャンセル'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('削除'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await ref.read(packingProvider.notifier).deleteSet(set.id!);
    }
  }

  @override
  Widget build(BuildContext context) {
    final packing = ref.watch(packingProvider);
    final notifier = ref.read(packingProvider.notifier);

    return Scaffold(
      appBar: AppBar(
        title: const Text('持ち出しセット'),
        actions: [], // テンプレート読み込みボタンを削除
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final size = constraints.biggest;
          final viewPadding = MediaQuery.of(context).padding;
          final offset = _clampFabOffset(
            _fabOffset ??
                Offset(
                  size.width - _fabSize - _fabMargin,
                  size.height - viewPadding.bottom - _fabSize - _fabMargin,
                ),
            size,
            viewPadding,
          );

          return Stack(
            children: [
              packing.sets.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Text('セットがありません'),
                          const SizedBox(height: 24),
                          // テンプレート読み込みボタンを削除
                        ],
                      ),
                    )
                  : ReorderableListView.builder(
                      buildDefaultDragHandles: false,
                      onReorderItem: (oldIndex, newIndex) {
                        notifier.reorderSets(oldIndex, newIndex);
                      },
                      padding: const EdgeInsets.only(bottom: 80),
                      itemCount: packing.sets.length,
                      itemBuilder: (context, index) {
                        final set = packing.sets[index];
                        final isActive = set.id == packing.activeSetId;
                        return Material(
                          key: ValueKey('set_${set.id}'),
                          color: Theme.of(context).colorScheme.surface,
                          child: FutureBuilder<int>(
                            future: notifier.itemCountForSet(set.id!),
                            builder: (context, snap) {
                              final count = snap.data ?? 0;
                              return ListTile(
                                leading: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    ReorderableDragStartListener(
                                      index: index,
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                            vertical: 8, horizontal: 4),
                                        child: Icon(
                                          Icons.drag_indicator,
                                          color: Theme.of(context)
                                              .colorScheme
                                              .onSurface
                                              .withValues(alpha: 0.5),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 4),
                                    Icon(
                                      isActive
                                          ? Icons.check_circle
                                          : Icons.backpack_outlined,
                                      color: isActive
                                          ? Theme.of(context).colorScheme.primary
                                          : null,
                                    ),
                                  ],
                                ),
                                title: Text(set.name),
                                subtitle: Text('$count 点'),
                                onTap: () async {
                                  await notifier.selectSet(set.id!);
                                  if (context.mounted) {
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) => PackingChecklistScreen(
                                            setId: set.id!),
                                      ),
                                    );
                                  }
                                },
                                trailing: PopupMenuButton<String>(
                                  onSelected: (v) {
                                    switch (v) {
                                      case 'rename':
                                        _renameSet(context, ref, set);
                                      case 'duplicate':
                                        _duplicateSet(context, ref, set);
                                      case 'delete':
                                        _deleteSet(context, ref, set);
                                    }
                                  },
                                  itemBuilder: (_) => const [
                                    PopupMenuItem(
                                        value: 'rename', child: Text('名前変更')),
                                    PopupMenuItem(
                                        value: 'duplicate', child: Text('複製')),
                                    PopupMenuItem(
                                        value: 'delete', child: Text('削除')),
                                  ],
                                ),
                              );
                            },
                          ),
                        );
                      },
                    ),
              Positioned(
                left: offset.dx,
                top: offset.dy,
                child: GestureDetector(
                  onPanStart: (details) {
                    setState(() {
                      _fabDragging = true;
                      _startFabOffset = offset;
                      _startGlobalPosition = details.globalPosition;
                    });
                  },
                  onPanUpdate: (details) {
                    setState(() {
                      if (_startFabOffset == null || _startGlobalPosition == null) return;
                      _fabOffset = _clampFabOffset(
                        _startFabOffset! + (details.globalPosition - _startGlobalPosition!),
                        size,
                        viewPadding,
                      );
                    });
                  },
                  onPanEnd: (_) => setState(() => _fabDragging = false),
                  child: Opacity(
                    opacity: _fabDragging ? 0.9 : 0.68,
                    child: FloatingActionButton(
                      heroTag: 'add_packing_set',
                      shape: const CircleBorder(),
                      backgroundColor: Theme.of(context).colorScheme.primary,
                      foregroundColor: Theme.of(context).colorScheme.onPrimary,
                      onPressed: () => _createSet(context, ref),
                      child: const Icon(Icons.add),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
