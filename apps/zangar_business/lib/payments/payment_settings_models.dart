part of 'payment_models.dart';

class PaymentMethodSetting {
  const PaymentMethodSetting({required this.kind, required this.enabled, this.instructions});
  final String kind;
  final bool enabled;
  final String? instructions;

  Map<String, Object?> toJson() => {
    'kind': kind,
    'enabled': enabled,
    'instructions': (instructions == null || instructions!.trim().isEmpty) ? null : instructions!.trim(),
  };
}

class PaymentCollector {
  const PaymentCollector({required this.specialistId, required this.name, required this.linked, required this.canConfirm});
  final String specialistId;
  final String name;
  final bool linked;
  final bool canConfirm;
}

class PaymentSettings {
  const PaymentSettings({
    required this.mode,
    required this.commissionBps,
    required this.canEdit,
    required this.methods,
    required this.collectors,
  });

  factory PaymentSettings.fromJson(Map<String, dynamic> j) => PaymentSettings(
    mode: (j['mode'] as String?) ?? 'direct',
    commissionBps: _int(j['commissionBps']),
    canEdit: j['canEdit'] == true,
    methods: [
      for (final m in _maps(j['methods']))
        PaymentMethodSetting(kind: m['kind'] as String, enabled: m['enabled'] == true, instructions: m['instructions'] as String?),
    ],
    collectors: [
      for (final c in _maps(j['collectors']))
        PaymentCollector(
          specialistId: c['specialistId'] as String,
          name: (c['name'] as String?) ?? '',
          linked: c['linked'] == true,
          canConfirm: c['canConfirm'] == true,
        ),
    ],
  );

  final String mode;
  final int commissionBps;
  final bool canEdit;
  final List<PaymentMethodSetting> methods;
  final List<PaymentCollector> collectors;
}
