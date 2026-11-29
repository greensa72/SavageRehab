import 'package:shared_preferences/shared_preferences.dart';

export 'local_store_stub.dart';

import 'local_store_stub.dart';

class SharedPreferencesLocalStore implements LocalStore {
  SharedPreferences? _prefs;

  @override
  Future<void> init() async {
    _prefs ??= await SharedPreferences.getInstance();
  }

  SharedPreferences get _required => _prefs!;

  @override
  String? getString(String key) => _prefs?.getString(key);

  @override
  Future<void> setString(String key, String value) async {
    await init();
    await _required.setString(key, value);
  }

  @override
  bool? getBool(String key) => _prefs?.getBool(key);

  @override
  Future<void> setBool(String key, bool value) async {
    await init();
    await _required.setBool(key, value);
  }
}

LocalStore createLocalStore() => SharedPreferencesLocalStore();
