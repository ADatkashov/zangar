/// One `{field, op, value}` condition of the whitelist rule language shared by segments and automations. [value] is an
/// integer, or a list of codes for `in`.
typedef RuleCondition = ({String field, String op, Object value});

Map<String, Object?> ruleBody(List<RuleCondition> conditions) => {
  'all': [
    for (final c in conditions) {'field': c.field, 'op': c.op, 'value': c.value},
  ],
};

List<RuleCondition> ruleConditions(Object? rule) => [
  for (final c in (((rule as Map<String, dynamic>?)?['all'] as List<dynamic>?) ?? const []).cast<Map<String, dynamic>>())
    (field: c['field'] as String, op: c['op'] as String, value: c['value'] as Object),
];

/// The server allows at most this many conditions.
const maxConditions = 8;

/// Fields a rule may name, per marketing audience or per automation subject (the server's whitelist).
List<String> ruleFields(String subject) => switch (subject) {
  'partner' => const ['active_services', 'active_specialists', 'completed_orders'],
  'specialist' => const ['partner_active_services', 'partner_completed_orders'],
  'PRO' => const ['orders_completed', 'days_since_last_order', 'city', 'direction', 'status'],
  'BUSINESS' => const ['orders_completed', 'days_since_last_order', 'city', 'direction', 'role', 'active_offers'],
  _ => const ['orders_completed', 'days_since_last_order', 'city', 'direction'],
};

const listFields = {'city', 'direction', 'status', 'role'};

List<String> ruleOps(String field) =>
    listFields.contains(field) ? const ['in'] : (field == 'days_since_last_order' ? const ['gte', 'lte'] : const ['eq', 'gte', 'lte']);

const statusValues = ['active', 'inactive', 'restricted'];
const roleValues = ['OWNER', 'MANAGER', 'STAFF', 'VIEWER'];

/// Largest accepted number of a numeric field.
int ruleMax(String field) => switch (field) {
  'days_since_last_order' => 3650,
  'orders_completed' || 'active_offers' => 10000,
  _ => 100000,
};
