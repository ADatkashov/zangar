import 'package:url_launcher/url_launcher.dart';

/// Opens the dialer for the specialist's own profile number.
Future<void> dialSpecialist(String? phone) async {
  if (phone == null || phone.isEmpty) return;
  try {
    await launchUrl(Uri(scheme: 'tel', path: phone.replaceAll(' ', '')));
  } catch (_) {
    // no dialer on this device: the number stays visible on the card
  }
}
