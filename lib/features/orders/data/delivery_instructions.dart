import 'dart:convert';

/// Structured delivery instructions saved against an order.
///
/// Kept additive: older orders have no `delivery_instructions` column value
/// and simply decode to the empty instance.
class DeliveryInstructions {
  const DeliveryInstructions({
    this.recordAudio = false,
    this.audioUrl,
    this.audioDurationMs,
    this.leaveAtDoor = false,
    this.leaveWithGuard = false,
    this.dontRingBell = false,
    this.bewareOfDog = false,
    this.avoidCalling = false,
    this.callOnArrival = false,
    this.customInstruction,
    this.updatedAt,
  });

  final bool recordAudio;
  final String? audioUrl;
  final int? audioDurationMs;
  final bool leaveAtDoor;
  final bool leaveWithGuard;
  final bool dontRingBell;
  final bool bewareOfDog;
  final bool avoidCalling;
  final bool callOnArrival;
  final String? customInstruction;
  final String? updatedAt;

  bool get hasCustom => (customInstruction?.trim().isNotEmpty ?? false);

  bool get hasAny =>
      recordAudio ||
      leaveAtDoor ||
      leaveWithGuard ||
      dontRingBell ||
      bewareOfDog ||
      avoidCalling ||
      callOnArrival ||
      hasCustom;

  String get durationLabel {
    final seconds = (audioDurationMs ?? 0) ~/ 1000;
    final m = seconds ~/ 60, s = seconds % 60;
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  String get summary {
    final parts = <String>[
      if (recordAudio) 'Voice instruction',
      if (leaveAtDoor) 'Leave at Door',
      if (leaveWithGuard) 'Leave with Guard',
      if (dontRingBell) "Don't Ring Bell",
      if (bewareOfDog) 'Beware of Dog',
      if (avoidCalling) 'Avoid Calling',
      if (callOnArrival) 'Call on Arrival',
      if (hasCustom) customInstruction!.trim(),
    ];
    return parts.join(', ');
  }

  DeliveryInstructions copyWith({
    bool? recordAudio,
    String? audioUrl,
    int? audioDurationMs,
    bool? leaveAtDoor,
    bool? leaveWithGuard,
    bool? dontRingBell,
    bool? bewareOfDog,
    bool? avoidCalling,
    bool? callOnArrival,
    String? customInstruction,
    String? updatedAt,
  }) {
    return DeliveryInstructions(
      recordAudio: recordAudio ?? this.recordAudio,
      audioUrl: audioUrl ?? this.audioUrl,
      audioDurationMs: audioDurationMs ?? this.audioDurationMs,
      leaveAtDoor: leaveAtDoor ?? this.leaveAtDoor,
      leaveWithGuard: leaveWithGuard ?? this.leaveWithGuard,
      dontRingBell: dontRingBell ?? this.dontRingBell,
      bewareOfDog: bewareOfDog ?? this.bewareOfDog,
      avoidCalling: avoidCalling ?? this.avoidCalling,
      callOnArrival: callOnArrival ?? this.callOnArrival,
      customInstruction: customInstruction ?? this.customInstruction,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() => {
    'record_audio': recordAudio,
    'audio_url': audioUrl,
    'audio_duration_ms': audioDurationMs,
    'leave_at_door': leaveAtDoor,
    'leave_with_guard': leaveWithGuard,
    'dont_ring_bell': dontRingBell,
    'beware_of_dog': bewareOfDog,
    'avoid_calling': avoidCalling,
    'call_on_arrival': callOnArrival,
    'custom_instruction': hasCustom ? customInstruction!.trim() : null,
    'updated_at': updatedAt ?? DateTime.now().toUtc().toIso8601String(),
  };

  String toPayload() => jsonEncode(toJson());

  factory DeliveryInstructions.fromJson(Object? value) {
    if (value is DeliveryInstructions) return value;
    final Map<String, dynamic>? m = value is String
        ? _decode(value)
        : (value is Map ? Map<String, dynamic>.from(value) : null);
    if (m == null) return const DeliveryInstructions();
    bool flag(String key) => m[key] is bool ? m[key] as bool : false;
    final rawDuration = m['audio_duration_ms'];
    return DeliveryInstructions(
      recordAudio: flag('record_audio'),
      audioUrl: m['audio_url'] as String?,
      audioDurationMs: rawDuration is num
          ? rawDuration.toInt()
          : int.tryParse(rawDuration?.toString() ?? ''),
      leaveAtDoor: flag('leave_at_door'),
      leaveWithGuard: flag('leave_with_guard'),
      dontRingBell: flag('dont_ring_bell'),
      bewareOfDog: flag('beware_of_dog'),
      avoidCalling: flag('avoid_calling'),
      callOnArrival: flag('call_on_arrival'),
      customInstruction: m['custom_instruction'] as String?,
      updatedAt: m['updated_at'] as String?,
    );
  }

  static Map<String, dynamic>? _decode(String raw) {
    try {
      final decoded = jsonDecode(raw);
      return decoded is Map ? Map<String, dynamic>.from(decoded) : null;
    } catch (_) {
      return null;
    }
  }
}
