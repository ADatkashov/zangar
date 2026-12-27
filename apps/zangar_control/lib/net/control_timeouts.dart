/// HTTP client deadlines of the Control app, named by what they wait for.
abstract final class ControlTimeouts {
  /// Restoring or ending the BFF web session.
  static const session = Duration(seconds: 15);

  /// Paged reads and light writes.
  static const standard = Duration(seconds: 20);

  /// Money reads and dispute decisions.
  static const money = Duration(seconds: 30);

  /// Outlasts the BFF's 90 s upstream deadline, so a cold-starting backend still answers.
  static const coldStart = Duration(seconds: 100);
}
