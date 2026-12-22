import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/gear.dart';
import '../models/gear_usage.dart';
import '../providers/database_providers.dart';
import '../providers/gear_usage_provider.dart';
import '../utils/weight_format.dart';

class GearDetailScreen extends ConsumerStatefulWidget {
  final Gear gear;
  const GearDetailScreen({super.key, required this.gear});

  @override
  ConsumerState<GearDetailScreen> createState() => _GearDetailScreenState();
}

class _GearDetailScreenState extends ConsumerState<GearDetailScreen> {
  @override
  void initState() {
    super.initState();
    final gearId = widget.gear.id;
    if (gearId != null) {
      Future.microtask(
        () => ref.read(gearUsageProvider.notifier).loadForGear(gearId),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final gear = widget.gear;
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(gear.name),
      ),
      body: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        children: [
          // --- ヒーローイメージ ---
          _DetailHeroImage(gear: gear),
          if (gear.imageFile != null) const SizedBox(height: 14),

          // --- 装備ヘッダブロック（メーカー / ギア名 / カテゴリ） ---
          _EquipmentHeader(gear: gear),
          const SizedBox(height: 12),

          // --- 重量スペックパネル ---
          _WeightDashboard(gear: gear),

          // --- メモセクション ---
          if (gear.note?.isNotEmpty ?? false) ...[
            const SizedBox(height: 12),
            _SpecPanel(
              icon: Icons.notes,
              title: 'MEMO / メモ',
              child: Text(
                gear.note!,
                style: textTheme.bodyMedium?.copyWith(height: 1.5),
              ),
            ),
          ],

          if (gear.purchaseDate != null ||
              gear.purchasePrice != null ||
              (gear.purchaseStore?.isNotEmpty ?? false)) ...[
            const SizedBox(height: 12),
            _PurchaseInfoCard(gear: gear),
          ],

          if (gear.id != null) ...[
            const SizedBox(height: 12),
            _UsageSection(gear: gear),
          ],

          // 下部の余白（ジェスチャー干渉防止用）
          const SizedBox(height: 28),
        ],
      ),
    );
  }
}

class _DetailHeroImage extends ConsumerWidget {
  final Gear gear;
  const _DetailHeroImage({required this.gear});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final file = ref.read(imageStorageProvider).resolveFile(gear.imageFile);
    if (file == null) return const SizedBox.shrink();

    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: colorScheme.outlineVariant.withValues(alpha: 0.7),
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(7),
        child: AspectRatio(
          aspectRatio: 1.0,
          child: Image.file(
            file,
            fit: BoxFit.cover,
            width: double.infinity,
            height: double.infinity,
          ),
        ),
      ),
    );
  }
}

class _EquipmentHeader extends StatelessWidget {
  final Gear gear;
  const _EquipmentHeader({required this.gear});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final hasManufacturer = gear.manufacturer?.isNotEmpty ?? false;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colorScheme.surface,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  hasManufacturer ? gear.manufacturer!.toUpperCase() : 'NO BRAND',
                  style: textTheme.labelSmall?.copyWith(
                    color: colorScheme.primary,
                    letterSpacing: 1.2,
                    fontWeight: FontWeight.w700,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(
                    color: colorScheme.outlineVariant.withValues(alpha: 0.8),
                  ),
                ),
                child: Text(
                  gear.categoryName,
                  style: textTheme.labelSmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            gear.name,
            style: textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w800,
              height: 1.25,
            ),
          ),
        ],
      ),
    );
  }
}

class _SpecPanel extends StatelessWidget {
  final IconData icon;
  final String title;
  final Widget child;
  final Widget? trailing;

  const _SpecPanel({
    required this.icon,
    required this.title,
    required this.child,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colorScheme.surface,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 17, color: colorScheme.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: textTheme.labelMedium?.copyWith(
                    color: colorScheme.primary,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.8,
                  ),
                ),
              ),
              if (trailing != null) trailing!,
            ],
          ),
          const SizedBox(height: 10),
          child,
        ],
      ),
    );
  }
}

class _WeightDashboard extends StatelessWidget {
  final Gear gear;
  const _WeightDashboard({required this.gear});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    final hasWeight = gear.weight != null;
    final totalWeight = gear.weight != null ? gear.weight! * gear.quantity : 0.0;

    return _SpecPanel(
      icon: Icons.scale_outlined,
      title: 'WEIGHT SPEC / 積載重量',
      trailing: gear.weightVerified
          ? Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: Colors.green.shade700,
                borderRadius: BorderRadius.circular(4),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.verified, size: 13, color: Colors.white),
                  SizedBox(width: 4),
                  Text(
                    'FIX済',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            )
          : null,
      child: Column(
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              hasWeight ? WeightFormat.label(totalWeight) : '重量未入力',
              style: textTheme.displayMedium?.copyWith(
                color: colorScheme.onSurface,
                fontWeight: FontWeight.w900,
                letterSpacing: -0.5,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
          const SizedBox(height: 12),
          const Divider(height: 1),
          const SizedBox(height: 12),
          IntrinsicHeight(
            child: Row(
              children: [
                Expanded(
                  child: _SubInfoItem(
                    label: '数量',
                    value: '${gear.quantity} 個',
                    icon: Icons.shopping_bag_outlined,
                  ),
                ),
                VerticalDivider(
                  width: 1,
                  color: colorScheme.outlineVariant,
                ),
                Expanded(
                  child: _SubInfoItem(
                    label: '1個あたり',
                    value: hasWeight
                        ? WeightFormat.gramsCompact(gear.weight!)
                        : '---',
                    icon: Icons.scale_outlined,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SubInfoItem extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;

  const _SubInfoItem({
    required this.label,
    required this.value,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Column(
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: colorScheme.onSurfaceVariant),
            const SizedBox(width: 4),
            Text(
              label,
              style: textTheme.labelSmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: textTheme.titleMedium?.copyWith(
            color: colorScheme.onSurface,
            fontWeight: FontWeight.w800,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}

class _PurchaseInfoCard extends StatelessWidget {
  final Gear gear;
  const _PurchaseInfoCard({required this.gear});

  String _formatDate(DateTime date) {
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '$y/$m/$d';
  }

  String _formatPrice(int price) {
    final s = price.toString();
    final buf = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) {
        buf.write(',');
      }
      buf.write(s[i]);
    }
    return '¥${buf.toString()}';
  }

  @override
  Widget build(BuildContext context) {
    return _SpecPanel(
      icon: Icons.receipt_long_outlined,
      title: 'PURCHASE / 購入情報',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (gear.purchaseDate != null || gear.purchasePrice != null)
            Row(
              children: [
                if (gear.purchaseDate != null)
                  Expanded(
                    child: _SpecCell(
                      label: '購入日',
                      value: _formatDate(gear.purchaseDate!),
                    ),
                  ),
                if (gear.purchaseDate != null && gear.purchasePrice != null)
                  const SizedBox(width: 12),
                if (gear.purchasePrice != null)
                  Expanded(
                    child: _SpecCell(
                      label: '購入金額',
                      value: _formatPrice(gear.purchasePrice!),
                    ),
                  ),
              ],
            ),
          if ((gear.purchaseDate != null || gear.purchasePrice != null) &&
              (gear.purchaseStore?.isNotEmpty ?? false))
            const SizedBox(height: 10),
          if (gear.purchaseStore?.isNotEmpty ?? false)
            _SpecCell(
              label: '購入先',
              value: gear.purchaseStore!,
            ),
        ],
      ),
    );
  }
}

class _SpecCell extends StatelessWidget {
  final String label;
  final String value;

  const _SpecCell({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: textTheme.labelSmall?.copyWith(
            color: colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: textTheme.bodyLarge?.copyWith(
            fontWeight: FontWeight.w700,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}

class _UsageSection extends ConsumerWidget {
  final Gear gear;
  const _UsageSection({required this.gear});

  String _formatDate(DateTime date) {
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '$y/$m/$d';
  }

  String _formatYen(int price) {
    final s = price.toString();
    final buf = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) {
        buf.write(',');
      }
      buf.write(s[i]);
    }
    return '¥${buf.toString()}';
  }

  Future<void> _openEditor(
    BuildContext context,
    WidgetRef ref, {
    GearUsageEvent? existing,
  }) async {
    final gearId = gear.id;
    if (gearId == null) return;

    final result = await showDialog<_UsageFormResult>(
      context: context,
      builder: (_) => _UsageEventDialog(existing: existing),
    );
    if (result == null) return;

    final notifier = ref.read(gearUsageProvider.notifier);
    if (result.deleted && existing?.id != null) {
      await notifier.removeUsageFromGear(existing!.id!, gearId);
      return;
    }

    if (existing == null) {
      await notifier.addSingleUsage(
        gearId: gearId,
        usedAt: result.usedAt,
        purpose: result.purpose,
        location: result.location,
        note: result.note,
      );
    } else {
      await notifier.updateEvent(
        gearId,
        existing.copyWith(
          usedAt: result.usedAt,
          purpose: result.purpose,
          location: result.location,
          note: result.note,
          clearPurpose: result.purpose == null,
          clearLocation: result.location == null,
          clearNote: result.note == null,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final gearId = gear.id!;
    final usageState = ref.watch(gearUsageProvider);
    final events = usageState.eventsFor(gearId);
    final count = usageState.countFor(gearId);
    final lastUsed = usageState.lastUsedAtFor(gearId);
    final costPerUse = usageState.costPerUseFor(gearId, gear.purchasePrice);

    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return _SpecPanel(
      icon: Icons.history,
      title: 'USAGE LOG / 利用履歴',
      trailing: FilledButton.tonalIcon(
        onPressed: () => _openEditor(context, ref),
        icon: const Icon(Icons.add, size: 18),
        label: const Text('記録する'),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _UsageSummaryItem(
                label: '使用回数',
                value: '$count 回',
              ),
              _UsageSummaryItem(
                label: '最終使用日',
                value: lastUsed != null ? _formatDate(lastUsed) : '---',
              ),
              _UsageSummaryItem(
                label: '1回あたり',
                value: costPerUse != null ? _formatYen(costPerUse) : '---',
              ),
            ],
          ),
            if (events.isEmpty) ...[
              const SizedBox(height: 12),
              Text(
                '利用履歴はまだありません。',
                style: textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ] else ...[
              const SizedBox(height: 12),
              const Divider(height: 1),
              const SizedBox(height: 8),
              for (final e in events)
                InkWell(
                  onTap: () => _openEditor(context, ref, existing: e),
                  borderRadius: BorderRadius.circular(8),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: 8,
                      horizontal: 4,
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _formatDate(e.usedAt),
                          style: textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (e.purpose?.isNotEmpty ?? false)
                                Text(
                                  e.purpose!,
                                  style: textTheme.bodyMedium,
                                ),
                              if (e.location?.isNotEmpty ?? false)
                                Text(
                                  e.location!,
                                  style: textTheme.bodySmall?.copyWith(
                                    color: colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              if (e.note?.isNotEmpty ?? false)
                                Text(
                                  e.note!,
                                  style: textTheme.bodySmall?.copyWith(
                                    color: colorScheme.onSurfaceVariant,
                                  ),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              if ((e.purpose?.isEmpty ?? true) &&
                                  (e.location?.isEmpty ?? true) &&
                                  (e.note?.isEmpty ?? true))
                                Text(
                                  '詳細なし',
                                  style: textTheme.bodySmall?.copyWith(
                                    color: colorScheme.onSurfaceVariant,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        Icon(
                          Icons.chevron_right,
                          size: 18,
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ],
        ),
    );
  }
}

class _UsageSummaryItem extends StatelessWidget {
  final String label;
  final String value;

  const _UsageSummaryItem({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Column(
      children: [
        Text(
          label,
          style: textTheme.labelSmall?.copyWith(
            color: colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }
}

class _UsageFormResult {
  final DateTime usedAt;
  final String? purpose;
  final String? location;
  final String? note;
  final bool deleted;

  const _UsageFormResult({
    required this.usedAt,
    this.purpose,
    this.location,
    this.note,
    this.deleted = false,
  });
}

class _UsageEventDialog extends StatefulWidget {
  final GearUsageEvent? existing;
  const _UsageEventDialog({this.existing});

  @override
  State<_UsageEventDialog> createState() => _UsageEventDialogState();
}

class _UsageEventDialogState extends State<_UsageEventDialog> {
  late DateTime _usedAt;
  final _purposeCtrl = TextEditingController();
  final _locationCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _usedAt = e?.usedAt ?? DateTime.now();
    _purposeCtrl.text = e?.purpose ?? '';
    _locationCtrl.text = e?.location ?? '';
    _noteCtrl.text = e?.note ?? '';
  }

  @override
  void dispose() {
    _purposeCtrl.dispose();
    _locationCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  String _formatDate(DateTime date) {
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '$y/$m/$d';
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.existing != null;
    return AlertDialog(
      title: Text(isEdit ? '利用履歴を編集' : '利用履歴を記録'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            InkWell(
              onTap: () async {
                final now = DateTime.now();
                final picked = await showDatePicker(
                  context: context,
                  initialDate: _usedAt,
                  firstDate: DateTime(1990),
                  lastDate: DateTime(now.year + 1, 12, 31),
                );
                if (picked != null) {
                  setState(() => _usedAt = picked);
                }
              },
              borderRadius: BorderRadius.circular(6),
              child: InputDecorator(
                decoration: const InputDecoration(
                  labelText: '使用日',
                  suffixIcon: Icon(Icons.calendar_today_outlined),
                ),
                child: Text(_formatDate(_usedAt)),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _purposeCtrl,
              decoration: const InputDecoration(
                labelText: '使用目的（任意）',
                hintText: '例: ソロキャンプ、デイキャンプ',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _locationCtrl,
              decoration: const InputDecoration(
                labelText: '使用場所（任意）',
                hintText: '例: ふもとっぱら',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _noteCtrl,
              decoration: const InputDecoration(
                labelText: 'メモ（任意）',
              ),
              maxLines: 2,
            ),
          ],
        ),
      ),
      actions: [
        if (isEdit)
          TextButton(
            onPressed: () {
              Navigator.pop(
                context,
                _UsageFormResult(usedAt: _usedAt, deleted: true),
              );
            },
            style: TextButton.styleFrom(
              foregroundColor: Theme.of(context).colorScheme.error,
            ),
            child: const Text('削除'),
          ),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('キャンセル'),
        ),
        FilledButton(
          onPressed: () {
            final purpose = _purposeCtrl.text.trim();
            final location = _locationCtrl.text.trim();
            final note = _noteCtrl.text.trim();
            Navigator.pop(
              context,
              _UsageFormResult(
                usedAt: _usedAt,
                purpose: purpose.isEmpty ? null : purpose,
                location: location.isEmpty ? null : location,
                note: note.isEmpty ? null : note,
              ),
            );
          },
          child: Text(isEdit ? '更新' : '保存'),
        ),
      ],
    );
  }
}
