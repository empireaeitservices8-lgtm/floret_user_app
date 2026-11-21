class PickupSlotModel {
  final int id;
  final String date;
  final String timeSlot;
  final int availableSpots;
  final String district;
  final String localBody;
  final int maxPickups;
  final int currentPickups;
  final bool isAvailable;
  final bool isSlotAvailable;

  const PickupSlotModel({
    required this.id,
    required this.date,
    required this.timeSlot,
    required this.availableSpots,
    required this.district,
    required this.localBody,
    this.maxPickups = 0,
    this.currentPickups = 0,
    this.isAvailable = true,
    this.isSlotAvailable = true,
  });

  factory PickupSlotModel.fromJson(Map<String, dynamic> json) {
    final maxP = json['max_pickups'] is int
        ? json['max_pickups'] as int
        : int.tryParse(json['max_pickups']?.toString() ?? '0') ?? 0;
    final currP = json['current_pickups'] is int
        ? json['current_pickups'] as int
        : int.tryParse(json['current_pickups']?.toString() ?? '0') ?? 0;

    int spots = 0;
    if (json['available_spots'] != null) {
      spots = json['available_spots'] is int
          ? json['available_spots'] as int
          : int.tryParse(json['available_spots']?.toString() ?? '0') ?? 0;
    } else if (maxP > 0) {
      spots = (maxP - currP).clamp(0, 999999);
    } else if (json['is_slot_available'] == true ||
        json['is_available'] == true) {
      spots = 10;
    }

    final isAvail =
        json['is_available'] == null || json['is_available'] == true;
    final isSlotAvail =
        json['is_slot_available'] == null || json['is_slot_available'] == true;

    return PickupSlotModel(
      id: json['id'] is int
          ? json['id'] as int
          : int.tryParse(json['id']?.toString() ?? '0') ?? 0,
      date: json['date']?.toString() ?? '',
      timeSlot: json['time_slot']?.toString() ?? '',
      availableSpots: spots,
      district: json['district']?.toString() ?? '',
      localBody: json['local_body']?.toString() ?? '',
      maxPickups: maxP,
      currentPickups: currP,
      isAvailable: isAvail,
      isSlotAvailable: isSlotAvail,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'date': date,
        'time_slot': timeSlot,
        'available_spots': availableSpots,
        'district': district,
        'local_body': localBody,
        'max_pickups': maxPickups,
        'current_pickups': currentPickups,
        'is_available': isAvailable,
        'is_slot_available': isSlotAvailable,
      };

  DateTime? get parsedDate {
    try {
      final parts = date.split('-');
      if (parts.length == 3) {
        return DateTime(
          int.parse(parts[0]),
          int.parse(parts[1]),
          int.parse(parts[2]),
        );
      }
    } catch (_) {}
    return null;
  }
}

class AvailablePickupSlotsResponse {
  final int totalAvailable;
  final List<PickupSlotModel> slots;

  const AvailablePickupSlotsResponse({
    required this.totalAvailable,
    required this.slots,
  });

  factory AvailablePickupSlotsResponse.fromJson(Map<String, dynamic> json) {
    final rawSlots = json['slots'];
    final list = <PickupSlotModel>[];
    if (rawSlots is List) {
      for (final s in rawSlots) {
        if (s is Map<String, dynamic>) {
          list.add(PickupSlotModel.fromJson(s));
        } else if (s is Map) {
          list.add(PickupSlotModel.fromJson(Map<String, dynamic>.from(s)));
        }
      }
    }
    return AvailablePickupSlotsResponse(
      totalAvailable: json['total_available'] is int
          ? json['total_available'] as int
          : int.tryParse(json['total_available']?.toString() ?? '0') ??
              list.length,
      slots: list,
    );
  }
}
