import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../db/app_database.dart';
import '../models/gear_usage.dart';
import 'database_providers.dart';

class GearUsageState {
  final Map<int, List<GearUsageEvent>> eventsByGearId;

  const GearUsageState({
    this.eventsByGearId = const {},
  });

  List<GearUsageEvent> eventsFor(int gearId) =>
      eventsByGearId[gearId] ?? const [];

  int countFor(int gearId) => eventsFor(gearId).length;

  DateTime? lastUsedAtFor(int gearId) {
    final list = eventsFor(gearId);
    if (list.isEmpty) return null;
    return list.first.usedAt;
  }

  int? costPerUseFor(int gearId, int? purchasePrice) {
    if (purchasePrice == null) return null;
    final count = countFor(gearId);
    if (count == 0) return null;
    return (purchasePrice / count).round();
  }

  GearUsageState copyWith({
    Map<int, List<GearUsageEvent>>? eventsByGearId,
  }) {
    return GearUsageState(
      eventsByGearId: eventsByGearId ?? this.eventsByGearId,
    );
  }
}

class GearUsageNotifier extends Notifier<GearUsageState> {
  AppDatabase get _db => ref.read(appDatabaseProvider);

  @override
  GearUsageState build() => const GearUsageState();

  Future<void> loadForGear(int gearId) async {
    final events = await _db.getUsageEventsForGear(gearId);
    state = state.copyWith(
      eventsByGearId: {
        ...state.eventsByGearId,
        gearId: events,
      },
    );
  }

  Future<void> addSingleUsage({
    required int gearId,
    required DateTime usedAt,
    String? purpose,
    String? location,
    String? note,
  }) async {
    await _db.insertSingleGearUsage(
      gearId: gearId,
      usedAt: usedAt,
      purpose: purpose,
      location: location,
      note: note,
    );
    await loadForGear(gearId);
  }

  Future<void> updateEvent(int gearId, GearUsageEvent event) async {
    await _db.updateGearUsageEvent(event);
    await loadForGear(gearId);
  }

  Future<void> removeUsageFromGear(int eventId, int gearId) async {
    await _db.deleteGearUsageItemAndOrphanEvent(eventId, gearId);
    await loadForGear(gearId);
  }

  void clearCache() {
    state = const GearUsageState();
  }
}

final gearUsageProvider =
    NotifierProvider<GearUsageNotifier, GearUsageState>(GearUsageNotifier.new);
