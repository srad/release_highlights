import 'package:shared_preferences/shared_preferences.dart';

/// Remembers the last version whose highlights the user has seen.
///
/// Implement this to keep the value in your own settings or database.
abstract interface class SeenVersionStore {
  /// Returns the stored version, or null if there is none yet.
  Future<String?> read();

  /// Stores [version].
  Future<void> write(String version);
}

/// Keeps the version in the platform's preferences. This is the default.
class PreferencesSeenVersionStore implements SeenVersionStore {
  /// Creates a store that uses [key].
  const PreferencesSeenVersionStore({
    this.key = 'release_highlights.last_seen_version',
  });

  /// The preferences key.
  final String key;

  @override
  Future<String?> read() => SharedPreferencesAsync().getString(key);

  @override
  Future<void> write(String version) =>
      SharedPreferencesAsync().setString(key, version);
}

/// Keeps the version in memory, for tests and demos.
class MemorySeenVersionStore implements SeenVersionStore {
  /// Creates a store that starts with [version].
  MemorySeenVersionStore([this.version]);

  /// The stored version.
  String? version;

  @override
  Future<String?> read() async => version;

  @override
  Future<void> write(String version) async => this.version = version;
}
