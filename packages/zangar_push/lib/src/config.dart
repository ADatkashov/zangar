/// Firebase options of the DEV project, passed as `--dart-define=ZANGAR_FIREBASE_*` by CI (extracted from the
/// `FIREBASE_*_GOOGLE_SERVICES_JSON` secrets). These are client identifiers, not secrets, but they are never committed.
/// An unconfigured build keeps push disabled and the apps keep polling: nothing is faked.
class PushConfig {
  const PushConfig({required this.apiKey, required this.appId, required this.projectId, required this.senderId});

  const PushConfig.fromEnvironment()
      : apiKey = const String.fromEnvironment('ZANGAR_FIREBASE_API_KEY'),
        appId = const String.fromEnvironment('ZANGAR_FIREBASE_APP_ID'),
        projectId = const String.fromEnvironment('ZANGAR_FIREBASE_PROJECT_ID'),
        senderId = const String.fromEnvironment('ZANGAR_FIREBASE_SENDER_ID');

  final String apiKey;
  final String appId;
  final String projectId;
  final String senderId;

  bool get isConfigured => apiKey.isNotEmpty && appId.isNotEmpty && projectId.isNotEmpty && senderId.isNotEmpty;
}
