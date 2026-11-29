import 'package:web/web.dart' as web;

export 'local_store_stub.dart';

import 'local_store_stub.dart';

class WebLocalStore implements LocalStore {
  web.Storage get _storage => web.window.localStorage;

  @override
  Future<void> init() async {
    // Nothing to init for localStorage.
  }

  @override
  String? getString(String key) => _storage.getItem(key);

  @override
  Future<void> setString(String key, String value) async {
    _storage.setItem(key, value);
  }

  @override
  bool? getBool(String key) {
    final v = _storage.getItem(key);
    if (v == null) return null;
    return v == 'true';
  }

  @override
  Future<void> setBool(String key, bool value) async {
    _storage.setItem(key, value ? 'true' : 'false');
  }
}

LocalStore createLocalStore() => WebLocalStore();
