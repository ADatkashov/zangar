/// Most rows the backend returns for an unpaged list. A client count that reaches its cap is only a lower
/// bound and is shown as `≥N`.
abstract final class ServerCaps {
  static const orders = 200;
  static const disputes = 200;
  static const support = 200;
  static const reviews = 200;
  static const clients = 500;
  static const partners = 500;
}
