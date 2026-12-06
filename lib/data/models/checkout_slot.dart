class CheckoutSlot {
  final String batch;
  final String title;
  final String cutoffWindow;
  final String deliverySchedule;
  final bool isOpen;
  final String? statusMessage;

  const CheckoutSlot({
    required this.batch,
    required this.title,
    required this.cutoffWindow,
    required this.deliverySchedule,
    required this.isOpen,
    this.statusMessage,
  });

  bool get isLunch => batch == 'Pagi/Siang';
  bool get isDinner => batch == 'Sore/Malam';

  String get displayLabel => '$title ($batch)';

  CheckoutSlot copyWith({
    String? batch,
    String? title,
    String? cutoffWindow,
    String? deliverySchedule,
    bool? isOpen,
    String? statusMessage,
  }) {
    return CheckoutSlot(
      batch: batch ?? this.batch,
      title: title ?? this.title,
      cutoffWindow: cutoffWindow ?? this.cutoffWindow,
      deliverySchedule: deliverySchedule ?? this.deliverySchedule,
      isOpen: isOpen ?? this.isOpen,
      statusMessage: statusMessage ?? this.statusMessage,
    );
  }

  static String normalizeBatch(String? raw) {
    final lower = (raw ?? '').trim().toLowerCase();
    if (lower.contains('sore') ||
        lower.contains('malam') ||
        lower.contains('dinner')) {
      return 'Sore/Malam';
    }
    return 'Pagi/Siang';
  }

  static CheckoutSlot fromMap(
    Map<String, dynamic> map, {
    String? fallbackBatch,
  }) {
    final rawBatch =
        map['delivery_batch'] ??
        map['batch'] ??
        map['id'] ??
        map['key'] ??
        fallbackBatch;
    final batch = normalizeBatch(rawBatch?.toString());
    final isDinner = batch == 'Sore/Malam';

    final defaultTitle = isDinner ? 'Makan Malam' : 'Makan Siang';
    final defaultCutoff = isDinner ? '13:00–18:30 WIB' : '00:00–12:00 WIB';
    final defaultSchedule =
        isDinner ? '18:00 - 19:30 WIB' : '11:30 - 13:00 WIB';

    final title = (map['label'] ?? map['title'] ?? map['name'] ?? defaultTitle)
        .toString()
        .trim();

    String cutoff =
        (map['cutoff_window'] ??
                map['checkout_window'] ??
                map['window'] ??
                map['cutoff'] ??
                map['cutoff_label'] ??
                '')
            .toString()
            .trim();
    if (cutoff.isEmpty) {
      final start = (map['start_time'] ?? map['open_time'] ?? '')
          .toString()
          .trim();
      final end = (map['end_time'] ?? map['close_time'] ?? map['cutoff_time'] ?? '')
          .toString()
          .trim();
      if (start.isNotEmpty && end.isNotEmpty) {
        cutoff = '$start–$end WIB';
      } else {
        cutoff = defaultCutoff;
      }
    }

    final schedule =
        (map['delivery_schedule'] ?? map['schedule'] ?? defaultSchedule)
            .toString()
            .trim();

    final rawOpen =
        map['is_open'] ??
        map['isOpen'] ??
        map['open'] ??
        map['is_available'] ??
        map['available'] ??
        map['enabled'];
    bool isOpen;
    if (rawOpen is bool) {
      isOpen = rawOpen;
    } else if (rawOpen is num) {
      isOpen = rawOpen != 0;
    } else if (rawOpen != null) {
      final s = rawOpen.toString().toLowerCase();
      isOpen = s == 'true' || s == '1' || s == 'open' || s == 'buka';
    } else if (map['status'] != null) {
      final s = map['status'].toString().toLowerCase();
      isOpen = s == 'open' || s == 'buka' || s == 'active' || s == 'available';
    } else {
      isOpen = false;
    }

    final statusMsg = (map['message'] ?? map['reason'] ?? map['status_label'])
        ?.toString()
        .trim();

    return CheckoutSlot(
      batch: batch,
      title: title.isEmpty ? defaultTitle : title,
      cutoffWindow: cutoff,
      deliverySchedule: schedule.isEmpty ? defaultSchedule : schedule,
      isOpen: isOpen,
      statusMessage: (statusMsg != null && statusMsg.isNotEmpty)
          ? statusMsg
          : null,
    );
  }
}

class CheckoutSlotsResponse {
  final List<CheckoutSlot> slots;
  final bool fromBackend;
  final String? currentTimeWib;
  final String? message;

  const CheckoutSlotsResponse({
    required this.slots,
    required this.fromBackend,
    this.currentTimeWib,
    this.message,
  });

  bool get hasOpenSlot => slots.any((s) => s.isOpen);

  CheckoutSlot? findByBatch(String batch) {
    final normalized = CheckoutSlot.normalizeBatch(batch);
    for (final slot in slots) {
      if (slot.batch == normalized) return slot;
    }
    return null;
  }

  CheckoutSlot? get firstOpenSlot {
    for (final slot in slots) {
      if (slot.isOpen) return slot;
    }
    return null;
  }

  static CheckoutSlotsResponse fallbackFromWibNow({
    DateTime? nowUtc,
    bool fromBackend = false,
  }) {
    final wib = (nowUtc ?? DateTime.now().toUtc()).add(
      const Duration(hours: 7),
    );
    final minutes = wib.hour * 60 + wib.minute;

    final lunchOpen = minutes >= 0 && minutes <= 12 * 60;
    final dinnerOpen = minutes >= 13 * 60 && minutes <= 18 * 60 + 30;

    final hh = wib.hour.toString().padLeft(2, '0');
    final mm = wib.minute.toString().padLeft(2, '0');

    return CheckoutSlotsResponse(
      fromBackend: fromBackend,
      currentTimeWib: '$hh:$mm WIB',
      slots: [
        CheckoutSlot(
          batch: 'Pagi/Siang',
          title: 'Makan Siang',
          cutoffWindow: '00:00–12:00 WIB',
          deliverySchedule: '11:30 - 13:00 WIB',
          isOpen: lunchOpen,
          statusMessage: lunchOpen
              ? 'Buka sampai 12:00 WIB'
              : 'Tutup (Buka 00:00–12:00 WIB)',
        ),
        CheckoutSlot(
          batch: 'Sore/Malam',
          title: 'Makan Malam',
          cutoffWindow: '13:00–18:30 WIB',
          deliverySchedule: '18:00 - 19:30 WIB',
          isOpen: dinnerOpen,
          statusMessage: dinnerOpen
              ? 'Buka sampai 18:30 WIB'
              : 'Tutup (Buka 13:00–18:30 WIB)',
        ),
      ],
    );
  }

  static CheckoutSlotsResponse parse(Map<String, dynamic> json) {
    final rawData = json['data'] ?? json;
    final List<CheckoutSlot> parsedSlots = [];
    String? currentTimeWib;
    String? message = json['message']?.toString().trim();

    if (rawData is List) {
      for (final item in rawData) {
        if (item is Map) {
          parsedSlots.add(
            CheckoutSlot.fromMap(Map<String, dynamic>.from(item)),
          );
        }
      }
    } else if (rawData is Map) {
      final dataMap = Map<String, dynamic>.from(rawData);
      currentTimeWib =
          (dataMap['current_time_wib'] ??
                  dataMap['server_time_wib'] ??
                  dataMap['current_wib'])
              ?.toString();
      message ??= dataMap['message']?.toString().trim();

      if (dataMap['slots'] is List) {
        for (final item in dataMap['slots'] as List) {
          if (item is Map) {
            parsedSlots.add(
              CheckoutSlot.fromMap(Map<String, dynamic>.from(item)),
            );
          }
        }
      } else {
        const keyMap = <String, String>{
          'pagi_siang': 'Pagi/Siang',
          'pagi/siang': 'Pagi/Siang',
          'Pagi/Siang': 'Pagi/Siang',
          'lunch': 'Pagi/Siang',
          'makan_siang': 'Pagi/Siang',
          'sore_malam': 'Sore/Malam',
          'sore/malam': 'Sore/Malam',
          'Sore/Malam': 'Sore/Malam',
          'dinner': 'Sore/Malam',
          'makan_malam': 'Sore/Malam',
        };
        for (final entry in dataMap.entries) {
          final mappedBatch = keyMap[entry.key] ?? keyMap[entry.key.toLowerCase()];
          if (mappedBatch != null && entry.value is Map) {
            parsedSlots.add(
              CheckoutSlot.fromMap(
                Map<String, dynamic>.from(entry.value as Map),
                fallbackBatch: mappedBatch,
              ),
            );
          }
        }
      }
    }

    if (parsedSlots.isEmpty) {
      return fallbackFromWibNow(fromBackend: false);
    }

    // Ensure consistent ordering: Pagi/Siang first, then Sore/Malam
    CheckoutSlot? lunch;
    CheckoutSlot? dinner;
    for (final s in parsedSlots) {
      if (s.batch == 'Pagi/Siang') lunch ??= s;
      if (s.batch == 'Sore/Malam') dinner ??= s;
    }
    final fallback = fallbackFromWibNow(fromBackend: true);
    final ordered = <CheckoutSlot>[
      lunch ?? fallback.findByBatch('Pagi/Siang')!.copyWith(isOpen: false),
      dinner ?? fallback.findByBatch('Sore/Malam')!.copyWith(isOpen: false),
    ];

    return CheckoutSlotsResponse(
      slots: ordered,
      fromBackend: true,
      currentTimeWib: currentTimeWib,
      message: (message != null && message.isNotEmpty) ? message : null,
    );
  }
}
