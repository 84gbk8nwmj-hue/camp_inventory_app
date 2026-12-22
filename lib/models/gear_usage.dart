import 'dart:math';

/// RFC 4122 準拠の UUID v4 を Random.secure() で生成する
String generateUuidV4() {
  final rng = Random.secure();
  final bytes = List<int>.generate(16, (_) => rng.nextInt(256));
  bytes[6] = (bytes[6] & 0x0f) | 0x40;
  bytes[8] = (bytes[8] & 0x3f) | 0x80;

  String hex(int b) => b.toRadixString(16).padLeft(2, '0');
  final h = bytes.map(hex).join();
  return '${h.substring(0, 8)}-'
      '${h.substring(8, 12)}-'
      '${h.substring(12, 16)}-'
      '${h.substring(16, 20)}-'
      '${h.substring(20, 32)}';
}

class GearUsageEvent {
  final int? id;
  final String eventUuid;
  final DateTime usedAt;
  final String? purpose;
  final String? location;
  final String? note;
  final int? packingSetId;
  final DateTime createdAt;

  const GearUsageEvent({
    this.id,
    required this.eventUuid,
    required this.usedAt,
    this.purpose,
    this.location,
    this.note,
    this.packingSetId,
    required this.createdAt,
  });

  GearUsageEvent copyWith({
    int? id,
    String? eventUuid,
    DateTime? usedAt,
    String? purpose,
    String? location,
    String? note,
    int? packingSetId,
    DateTime? createdAt,
    bool clearPurpose = false,
    bool clearLocation = false,
    bool clearNote = false,
    bool clearPackingSetId = false,
  }) {
    return GearUsageEvent(
      id: id ?? this.id,
      eventUuid: eventUuid ?? this.eventUuid,
      usedAt: usedAt ?? this.usedAt,
      purpose: clearPurpose ? null : (purpose ?? this.purpose),
      location: clearLocation ? null : (location ?? this.location),
      note: clearNote ? null : (note ?? this.note),
      packingSetId:
          clearPackingSetId ? null : (packingSetId ?? this.packingSetId),
      createdAt: createdAt ?? this.createdAt,
    );
  }

  static String formatDateOnly(DateTime date) {
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'event_uuid': eventUuid,
      'used_at': formatDateOnly(usedAt),
      'purpose': purpose,
      'location': location,
      'note': note,
      'packing_set_id': packingSetId,
      'created_at': createdAt.toIso8601String(),
    };
  }

  factory GearUsageEvent.fromMap(Map<String, dynamic> map) {
    return GearUsageEvent(
      id: map['id'] as int?,
      eventUuid: map['event_uuid'] as String,
      usedAt: DateTime.parse(map['used_at'] as String),
      purpose: map['purpose'] as String?,
      location: map['location'] as String?,
      note: map['note'] as String?,
      packingSetId: map['packing_set_id'] as int?,
      createdAt: DateTime.parse(map['created_at'] as String),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'eventUuid': eventUuid,
      'usedAt': formatDateOnly(usedAt),
      'purpose': purpose,
      'location': location,
      'note': note,
      'packingSetId': packingSetId,
      'createdAt': createdAt.toIso8601String(),
    };
  }
}

class GearUsageItem {
  final int eventId;
  final int gearId;

  const GearUsageItem({
    required this.eventId,
    required this.gearId,
  });

  Map<String, dynamic> toMap() {
    return {
      'event_id': eventId,
      'gear_id': gearId,
    };
  }

  factory GearUsageItem.fromMap(Map<String, dynamic> map) {
    return GearUsageItem(
      eventId: map['event_id'] as int,
      gearId: map['gear_id'] as int,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'eventId': eventId,
      'gearId': gearId,
    };
  }
}
