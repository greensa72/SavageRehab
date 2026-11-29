/// A tiny key-value store abstraction so the app can persist state in both
/// Dreamflow's web preview and on-device builds.
abstract class LocalStore {
  Future<void> init();

  String? getString(String key);
  Future<void> setString(String key, String value);

  bool? getBool(String key);
  Future<void> setBool(String key, bool value);
}

LocalStore createLocalStore() => throw UnimplementedError('No LocalStore implementation found for this platform.');
