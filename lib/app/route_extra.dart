import '../data/models/models.dart';

/// Reads a [GoRouter] `extra` that may still be the original object, or the
/// JSON map go_router produces after it serializes route state.
///
/// go_router JSON-encodes `extra` through `toJson()` when it stores route
/// information. A later refresh or restoration decodes that JSON as a
/// `Map`, not as the original model. Casting the map back to the model
/// throws during build, which release builds show as a blank grey screen.
ServerProfile? serverProfileFromExtra(Object? extra) {
  if (extra == null) return null;
  if (extra is ServerProfile) return extra;
  if (extra is Map) {
    return ServerProfile.fromJson(Map<String, dynamic>.from(extra));
  }
  return null;
}

Client? clientFromExtra(Object? extra) {
  if (extra == null) return null;
  if (extra is Client) return extra;
  if (extra is Map) {
    return Client.fromJson(Map<String, dynamic>.from(extra));
  }
  return null;
}
