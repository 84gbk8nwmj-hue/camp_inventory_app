import 'dart:convert';
import 'dart:io';

import 'package:archive/archive_io.dart';
import 'package:file_picker/file_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../db/app_database.dart';
import '../models/category.dart';
import '../models/gear.dart';
import '../models/gear_usage.dart';
import '../models/packing_set.dart';
import 'image_storage_service.dart';

enum ImportMode { replace, merge }

class ImportResult {
  final int categoriesAdded;
  final int gearAdded;
  final int gearUpdated;
  final int setsAdded;
  final int imagesImported;
  final int templateItemsMatched;
  final int templateItemsSkipped;
  final List<String> skippedGearNames;

  const ImportResult({
    this.categoriesAdded = 0,
    this.gearAdded = 0,
    this.gearUpdated = 0,
    this.setsAdded = 0,
    this.imagesImported = 0,
    this.templateItemsMatched = 0,
    this.templateItemsSkipped = 0,
    this.skippedGearNames = const [],
  });

  ImportResult copyWith({int? imagesImported}) {
    return ImportResult(
      categoriesAdded: categoriesAdded,
      gearAdded: gearAdded,
      gearUpdated: gearUpdated,
      setsAdded: setsAdded,
      imagesImported: imagesImported ?? this.imagesImported,
      templateItemsMatched: templateItemsMatched,
      templateItemsSkipped: templateItemsSkipped,
      skippedGearNames: skippedGearNames,
    );
  }

  String get summary {
    if (templateItemsMatched > 0 || templateItemsSkipped > 0) {
      return 'セットに ${templateItemsMatched} 点を追加'
          '${templateItemsSkipped > 0 ? '（${templateItemsSkipped} 点は在庫に未登録）' : ''}';
    }
    final imagePart = imagesImported > 0 ? '、画像 $imagesImported 枚' : '';
    return 'カテゴリ +$categoriesAdded、'
        'ギア +$gearAdded / 更新 $gearUpdated、'
        'セット +$setsAdded$imagePart';
  }
}



class DataTransferService {
  final AppDatabase _db;
  final ImageStorageService _images;

  DataTransferService({AppDatabase? db, ImageStorageService? images})
    : _db = db ?? AppDatabase.instance,
      _images = images ?? ImageStorageService();

  static const backupJsonName = 'backup.json';

  Future<
    ({
      List<Gear> gear,
      List<GearCategory> categories,
      List<PackingSet> packingSets,
      Map<int, List<PackingSetItem>> packingItemsBySet,
      List<GearUsageEvent> gearUsageEvents,
      List<GearUsageItem> gearUsageItems,
    })
  >
  _loadBackupDataFromDatabase() async {
    final gear = await _db.getAllGear();
    final categories = await _db.getCategories();
    final packingSets = await _db.getPackingSets();
    final packingItemsBySet = <int, List<PackingSetItem>>{};

    final packingSetsWithPlacements = <PackingSet>[];

    for (final set in packingSets) {
      final id = set.id;

      if (id != null) {
        final placements = await _db.getPlacements(id);

        packingSetsWithPlacements.add(
          set.copyWith(
            placements: placements,
          ),
        );

        packingItemsBySet[id] = await _db.getPackingSetItems(id);
      } else {
        packingSetsWithPlacements.add(set);
      }
    }

    final gearUsageEvents = await _db.getAllGearUsageEvents();
    final gearUsageItems = await _db.getAllGearUsageItems();

    return (
      gear: gear,
      categories: categories,
      packingSets: packingSetsWithPlacements,
      packingItemsBySet: packingItemsBySet,
      gearUsageEvents: gearUsageEvents,
      gearUsageItems: gearUsageItems,
    );
  }

  Map<String, dynamic> _buildBackupPayload({
    required List<Gear> gear,
    required List<GearCategory> categories,
    required List<PackingSet> packingSets,
    required Map<int, List<PackingSetItem>> packingItemsBySet,
    List<GearUsageEvent> gearUsageEvents = const [],
    List<GearUsageItem> gearUsageItems = const [],
  }) {
    return {
      'app': 'camp_inventory_app',
      'type': 'full_backup',
      'version': 2,
      'exportedAt': DateTime.now().toIso8601String(),
      'categories': categories.map((c) => c.toJson()).toList(),
      'gear': gear.map((g) => g.toJson()).toList(),
      'packingSets': packingSets.map((s) => s.toJson()).toList(),
      'packingItems': packingItemsBySet.entries
          .map(
            (e) => {
              'setId': e.key,
              'items': e.value.map((i) => i.toMap()).toList(),
            },
          )
          .toList(),
      'gearUsageEvents': gearUsageEvents.map((e) => e.toJson()).toList(),
      'gearUsageItems': gearUsageItems.map((i) => i.toJson()).toList(),
    };
  }

  Future<void> shareBackupJsonFromDatabase() async {
    final data = await _loadBackupDataFromDatabase();
    await shareBackupJson(
      gear: data.gear,
      categories: data.categories,
      packingSets: data.packingSets,
      packingItemsBySet: data.packingItemsBySet,
      gearUsageEvents: data.gearUsageEvents,
      gearUsageItems: data.gearUsageItems,
    );
  }

  Future<void> shareBackupJson({
    required List<Gear> gear,
    required List<GearCategory> categories,
    required List<PackingSet> packingSets,
    required Map<int, List<PackingSetItem>> packingItemsBySet,
    List<GearUsageEvent> gearUsageEvents = const [],
    List<GearUsageItem> gearUsageItems = const [],
  }) async {
    final payload = _buildBackupPayload(
      gear: gear,
      categories: categories,
      packingSets: packingSets,
      packingItemsBySet: packingItemsBySet,
      gearUsageEvents: gearUsageEvents,
      gearUsageItems: gearUsageItems,
    );
    await _shareJsonFile(payload, 'camp_gear_backup');
  }

  /// JSON + gear_images/ を ZIP にまとめて共有
  Future<void> shareBackupZipFromDatabase({
    void Function()? onBeforeShare,
  }) async {
    final data = await _loadBackupDataFromDatabase();
    await shareBackupZip(
      gear: data.gear,
      categories: data.categories,
      packingSets: data.packingSets,
      packingItemsBySet: data.packingItemsBySet,
      gearUsageEvents: data.gearUsageEvents,
      gearUsageItems: data.gearUsageItems,
      onBeforeShare: onBeforeShare,
    );
  }

  /// JSON + gear_images/ を ZIP にまとめて共有
  Future<void> shareBackupZip({
    required List<Gear> gear,
    required List<GearCategory> categories,
    required List<PackingSet> packingSets,
    required Map<int, List<PackingSetItem>> packingItemsBySet,
    List<GearUsageEvent> gearUsageEvents = const [],
    List<GearUsageItem> gearUsageItems = const [],
    void Function()? onBeforeShare,
  }) async {
    await _images.init();
    final payload = _buildBackupPayload(
      gear: gear,
      categories: categories,
      packingSets: packingSets,
      packingItemsBySet: packingItemsBySet,
      gearUsageEvents: gearUsageEvents,
      gearUsageItems: gearUsageItems,
    );

    final temp = await getTemporaryDirectory();
    final stamp = _timestamp();
    final workDir = Directory(p.join(temp.path, 'camp_export_$stamp'));
    final imagesOut = Directory(
      p.join(workDir.path, ImageStorageService.imagesSubDir),
    );

    try {
      await workDir.create(recursive: true);
      await imagesOut.create(recursive: true);

      await File(
        p.join(workDir.path, backupJsonName),
      ).writeAsString(const JsonEncoder.withIndent('  ').convert(payload));

      for (final g in gear) {
        if (g.imageFile == null || g.imageFile!.isEmpty) continue;
        final source = _images.fileForExport(g.imageFile);
        if (source != null) {
          await source.copy(p.join(imagesOut.path, g.imageFile!));
        }
      }

      for (final set in packingSets) {
        final placements = set.placements;
        if (placements == null) continue;

        for (final placement in placements) {
          if (placement.imageFile == null || placement.imageFile!.isEmpty) {
            continue;
          }

          final source = _images.fileForExport(placement.imageFile);
          if (source != null) {
            await source.copy(
              p.join(imagesOut.path, placement.imageFile!),
            );
          }
        }
      }

      final zipPath = p.join(temp.path, 'camp_gear_backup_$stamp.zip');
      final encoder = ZipFileEncoder();
      encoder.create(zipPath);

      await encoder.addFile(
        File(p.join(workDir.path, backupJsonName)),
        backupJsonName,
      );

      await for (final entity in imagesOut.list()) {
        if (entity is! File) continue;
        await encoder.addFile(
          entity,
          p.posix.join(
            ImageStorageService.imagesSubDir,
            p.basename(entity.path),
          ),
        );
      }
      await encoder.close();

      onBeforeShare?.call();

      await Share.shareXFiles([
        XFile(zipPath, mimeType: 'application/zip'),
      ], subject: 'キャンプギアバックアップ（画像付き）');
    } finally {
      if (await workDir.exists()) {
        await workDir.delete(recursive: true);
      }
    }
  }

  Future<ImportResult?> pickAndImportBackup({required ImportMode mode}) async {
    final json = await _pickJsonFile();
    if (json == null) return null;

    if (json['type'] == 'packing_set_template') {
      throw FormatException('持ち出しセット用テンプレートです。セット画面から読み込んでください。');
    }

    return importBackupJson(json, mode: mode);
  }

  Future<ImportResult?> pickAndImportBackupZip({
    required ImportMode mode,
    void Function()? onZipPicked,
  }) async {
    final zipPath = await _pickZipFile();
    if (zipPath == null) return null;

    onZipPicked?.call();

    final extractDir = await _extractZipToTemp(zipPath);
    try {
      final jsonFile = await _findBackupJson(extractDir);
      if (jsonFile == null) {
        throw FormatException('ZIP内に $backupJsonName が見つかりません。');
      }

      // JSONファイルがあるディレクトリを基準にする
      final baseDir = jsonFile.parent.path;

      final json =
          jsonDecode(await jsonFile.readAsString()) as Map<String, dynamic>;
      if (json['type'] == 'packing_set_template') {
        throw FormatException('持ち出しセット用テンプレートです。セット画面から読み込んでください。');
      }

      if (mode == ImportMode.replace) {
        await _db.clearAllData();
        await _images.clearAllImages();
      }

      final imagesImported = await _images.importFromDirectory(baseDir);
      final result = await importBackupJson(json, mode: mode, skipClear: true);
      return result.copyWith(imagesImported: imagesImported);
    } finally {
      await Directory(extractDir).delete(recursive: true);
    }
  }

  Future<ImportResult> importBackupJson(
    Map<String, dynamic> json, {
    required ImportMode mode,
    bool skipClear = false,
  }) async {
    final version = json['version'] as int? ?? 1;

    if (mode == ImportMode.replace && !skipClear) {
      await _db.clearAllData();
    }

    var categoriesAdded = 0;
    var gearAdded = 0;
    var gearUpdated = 0;
    var setsAdded = 0;

    final categoryIdByName = <String, int>{};
    for (final row in await _db.getCategories()) {
      if (row.id != null) categoryIdByName[row.name] = row.id!;
    }

    Future<int> ensureCategory(String name) async {
      if (categoryIdByName.containsKey(name)) {
        return categoryIdByName[name]!;
      }
      final id = await _db.insertCategory(name);
      categoryIdByName[name] = id;
      categoriesAdded++;
      return id;
    }

    final categoriesJson = json['categories'] as List<dynamic>?;
    if (categoriesJson != null) {
      for (final raw in categoriesJson) {
        final map = raw as Map<String, dynamic>;
        await ensureCategory(map['name'] as String);
      }
    }

    final gearJson = json['gear'] as List<dynamic>? ?? [];
    final exportGearByOldId = <int, String>{};
    for (final raw in gearJson) {
      final map = raw as Map<String, dynamic>;
      final id = map['id'] as int?;
      if (id != null) exportGearByOldId[id] = map['name'] as String;
    }

    final gearIdByName = <String, int>{};
    final oldToNewGearId = <int, int>{};

    for (final g in await _db.getAllGear()) {
      if (g.id != null) gearIdByName[g.name] = g.id!;
    }

    for (final raw in gearJson) {
      final map = raw as Map<String, dynamic>;
      final name = map['name'] as String;

      final catName = version >= 2
          ? (map['categoryName'] as String? ?? 'その他')
          : (map['category'] as String? ?? 'その他');
      final categoryId = await ensureCategory(catName);

      final gear = Gear(
        name: name,
        categoryId: categoryId,
        categoryName: catName,
        quantity: map['quantity'] as int? ?? 1,
        weight: (map['weight'] as num?)?.toDouble(),
        imageFile:
            map['imageFile'] as String? ??
            (map['imagePath'] != null
                ? p.basename(map['imagePath'] as String)
                : null),
        note: map['note'] as String?,
        manufacturer: map['manufacturer'] as String?,
        weightVerified: map['weightVerified'] as bool? ?? false,
        purchaseDate: map['purchaseDate'] is String
            ? DateTime.tryParse(map['purchaseDate'] as String)
            : null,
        purchasePrice: (map['purchasePrice'] as num?)?.toInt(),
        purchaseStore: map['purchaseStore'] as String?,
      );

      if (gearIdByName.containsKey(name)) {
        final existingId = gearIdByName[name]!;

        if (mode == ImportMode.merge) {
          await _db.updateGear(gear.copyWith(id: existingId));
          gearUpdated++;
        }

        final oldId = map['id'] as int?;
        if (oldId != null) {
          oldToNewGearId[oldId] = existingId;
        }
      } else {
        final id = await _db.insertGear(gear);
        gearIdByName[name] = id;
        gearAdded++;

        final oldId = map['id'] as int?;
        if (oldId != null) {
          oldToNewGearId[oldId] = id;
        }
      }
    }

    gearIdByName.clear();
    for (final g in await _db.getAllGear()) {
      if (g.id != null) gearIdByName[g.name] = g.id!;
    }

    // 親子関係を復元
    for (final raw in gearJson) {
      final map = raw as Map<String, dynamic>;

      final oldId = map['id'] as int?;
      final oldParentId = map['parentId'] as int?;

      if (oldId == null || oldParentId == null) continue;

      final newGearId = oldToNewGearId[oldId];
      final newParentId = oldToNewGearId[oldParentId];

      if (newGearId == null || newParentId == null) continue;

      final gear = (await _db.getAllGear()).firstWhere(
        (g) => g.id == newGearId,
      );

      await _db.updateGear(
        gear.copyWith(parentId: newParentId),
      );
    }

    final setsJson = json['packingSets'] as List<dynamic>?;
    final itemsJson = json['packingItems'] as List<dynamic>?;
    final oldToNewSetId = <int, int>{};

    if (setsJson != null && itemsJson != null) {
      final oldToNewPlacementId = <int, int>{};

      for (final raw in setsJson) {
        final map = raw as Map<String, dynamic>;
        final oldId = map['id'] as int;
        var setName = map['name'] as String;
        if (mode == ImportMode.merge) {
          final exists = (await _db.getPackingSets()).any(
            (s) => s.name == setName,
          );
          if (exists) setName = '$setName (インポート)';
        }
        final newSetId = await _db.insertPackingSet(setName);
        oldToNewSetId[oldId] = newSetId;
        setsAdded++;

        // placements の復元
        final placementsJson = map['placements'] as List<dynamic>?;
        if (placementsJson != null) {
          for (final pRaw in placementsJson) {
            final pMap = pRaw as Map<String, dynamic>;
            final oldPlacementId = pMap['id'] as int?;
            final newPlacementId = await _db.insertPlacementDetailed(
              setId: newSetId,
              name: pMap['name'] as String,
              sortOrder: pMap['sortOrder'] as int? ?? 0,
              imageFile: pMap['imageFile'] as String?,
            );
            if (oldPlacementId != null) {
              oldToNewPlacementId[oldPlacementId] = newPlacementId;
            }
          }
        }
      }

      final detailedItems = <Map<String, dynamic>>[];
      for (final raw in itemsJson) {
        final block = raw as Map<String, dynamic>;
        final newSetId = oldToNewSetId[block['setId'] as int];
        if (newSetId == null) continue;

        for (final itemRaw in block['items'] as List<dynamic>) {
          final itemMap = itemRaw as Map<String, dynamic>;
          final oldGearId = itemMap['gear_id'] as int;
          final gearName = exportGearByOldId[oldGearId];
          final newGearId = gearName == null ? null : gearIdByName[gearName];
          if (newGearId == null) continue;

          final oldPlacementId = itemMap['placement_id'] as int?;
          final newPlacementId = oldPlacementId != null
              ? oldToNewPlacementId[oldPlacementId]
              : null;

          detailedItems.add({
            'set_id': newSetId,
            'gear_id': newGearId,
            'placement_id': newPlacementId,
            'is_packed': itemMap['is_packed'] as int? ?? 0,
            'sort_order': itemMap['sort_order'] as int? ?? 0,
          });
        }
      }
      if (detailedItems.isNotEmpty) {
        await _db.importDetailedPackingSetItems(detailedItems);
      }
    } else {
      final packing = json['packing'] as List<dynamic>?;
      if (packing != null && packing.isNotEmpty) {
        final setId = await _db.insertPackingSet('インポートセット');
        setsAdded++;
        final gearIds = <int>[];
        for (final raw in packing) {
          final oldGearId = (raw as Map<String, dynamic>)['gear_id'] as int;
          final gearName = exportGearByOldId[oldGearId];
          final newGearId = gearName == null ? null : gearIdByName[gearName];
          if (newGearId != null) gearIds.add(newGearId);
        }
        if (gearIds.isNotEmpty) {
          await _db.importPackingSetItems(setId, gearIds);
        }
      }
    }

    // 利用履歴（gearUsageEvents / gearUsageItems）の復元
    final usageEventsJson = json['gearUsageEvents'] as List<dynamic>?;
    final usageItemsJson = json['gearUsageItems'] as List<dynamic>?;
    if (usageEventsJson != null) {
      final oldToNewEventId = <int, int>{};

      for (final raw in usageEventsJson) {
        final map = raw as Map<String, dynamic>;
        final oldEventId = map['id'] as int?;
        final eventUuid = map['eventUuid'] as String?;
        if (eventUuid == null || eventUuid.isEmpty) continue;

        final existing = await _db.getGearUsageEventByUuid(eventUuid);
        if (existing != null && existing.id != null) {
          // merge 時は既存イベントを上書きせず、その ID を再利用する
          if (oldEventId != null) {
            oldToNewEventId[oldEventId] = existing.id!;
          }
          continue;
        }

        final usedAt = DateTime.tryParse(map['usedAt'] as String? ?? '');
        if (usedAt == null) continue;
        final createdAt =
            DateTime.tryParse(map['createdAt'] as String? ?? '') ??
            DateTime.now();
        final oldSetId = map['packingSetId'] as int?;
        final newSetId = oldSetId != null ? oldToNewSetId[oldSetId] : null;

        final newEventId = await _db.insertGearUsageEvent(
          GearUsageEvent(
            eventUuid: eventUuid,
            usedAt: usedAt,
            purpose: map['purpose'] as String?,
            location: map['location'] as String?,
            note: map['note'] as String?,
            packingSetId: newSetId,
            createdAt: createdAt,
          ),
        );
        if (oldEventId != null) {
          oldToNewEventId[oldEventId] = newEventId;
        }
      }

      if (usageItemsJson != null) {
        for (final raw in usageItemsJson) {
          final map = raw as Map<String, dynamic>;
          final oldEventId = map['eventId'] as int?;
          final oldGearId = map['gearId'] as int?;
          if (oldEventId == null || oldGearId == null) continue;

          final newEventId = oldToNewEventId[oldEventId];
          final newGearId = oldToNewGearId[oldGearId];
          if (newEventId == null || newGearId == null) continue;

          await _db.insertGearUsageItemIgnore(newEventId, newGearId);
        }
      }
    }

    return ImportResult(
      categoriesAdded: categoriesAdded,
      gearAdded: gearAdded,
      gearUpdated: gearUpdated,
      setsAdded: setsAdded,
    );
  }



  Future<Map<String, dynamic>?> _pickJsonFile() async {
    final result = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: ['json'],
    );
    if (result == null || result.path == null) return null;
    final content = await File(result.path!).readAsString();
    return jsonDecode(content) as Map<String, dynamic>;
  }

  Future<String?> _pickZipFile() async {
    final result = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: ['zip'],
    );
    if (result == null || result.path == null) {
      return null;
    }
    final path = result.path!;
    return path;
  }

  Future<String> _extractZipToTemp(String zipPath) async {
    final temp = await getTemporaryDirectory();
    final dest = p.join(
      temp.path,
      'camp_import_${DateTime.now().millisecondsSinceEpoch}',
    );
    await Directory(dest).create(recursive: true);

    String extractPath = zipPath;
    String? temporaryZipPath;

    try {
      // File Picker / Google Drive経由では拡張子が失われる場合があるため、
      // .zip がない場合のみ、一時的に .zip を付けたコピーを作成する。
      if (!p.extension(zipPath).toLowerCase().endsWith('.zip')) {
        temporaryZipPath = p.join(
          temp.path,
          'camp_import_${DateTime.now().millisecondsSinceEpoch}.zip',
        );

        await File(zipPath).copy(temporaryZipPath);
        extractPath = temporaryZipPath;
      }

      await extractFileToDisk(extractPath, dest);
      return dest;
    } finally {
      if (temporaryZipPath != null) {
        final temporaryFile = File(temporaryZipPath);
        if (await temporaryFile.exists()) {
          await temporaryFile.delete();
        }
      }
    }
  }

  Future<File?> _findBackupJson(String rootDir) async {
    final dir = Directory(rootDir);
    if (!await dir.exists()) return null;

    await for (final entity in dir.list(recursive: true)) {
      if (entity is File &&
          p.basename(entity.path).toLowerCase() == backupJsonName) {
        return entity;
      }
    }
    return null;
  }

  String _timestamp() {
    return DateTime.now()
        .toIso8601String()
        .replaceAll(':', '-')
        .split('.')
        .first;
  }

  Future<void> _shareJsonFile(
    Map<String, dynamic> payload,
    String baseName,
  ) async {
    final json = const JsonEncoder.withIndent('  ').convert(payload);
    final dir = await getTemporaryDirectory();
    final path = p.join(dir.path, '${baseName}_${_timestamp()}.json');
    await File(path).writeAsString(json);

    await Share.shareXFiles([
      XFile(path, mimeType: 'application/json'),
    ], subject: 'キャンプギアデータ');
  }
}
