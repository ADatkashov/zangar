import 'package:flutter/widgets.dart';

import 'membership.dart';

/// A business domain. [id] is persisted, so it never changes.
enum WorkspaceDomain {
  homeServices('home_services'),
  beauty('beauty');

  const WorkspaceDomain(this.id);
  final String id;

  static WorkspaceDomain? of(String? id) {
    for (final domain in values) {
      if (domain.id == id) return domain;
    }
    return null;
  }
}

/// One domain of an app: how to learn whether the user belongs to it and what to open.
class WorkspaceModule {
  const WorkspaceModule({required this.domain, required this.probe, required this.builder});

  final WorkspaceDomain domain;
  final MembershipProbe probe;
  final WidgetBuilder builder;
}
