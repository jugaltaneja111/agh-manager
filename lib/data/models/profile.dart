import 'json_utils.dart';

class ProfileInfo {
  const ProfileInfo({
    this.name = '',
    this.language = 'en',
    this.theme = 'auto',
  });

  final String name;
  final String language;
  final String theme;

  factory ProfileInfo.fromJson(Map<String, dynamic> json) {
    return ProfileInfo(
      name: asString(json['name']),
      language: asString(json['language'], 'en'),
      theme: asString(json['theme'], 'auto'),
    );
  }
}

class ProfileUpdateRequest {
  const ProfileUpdateRequest({
    required this.name,
    required this.language,
    required this.theme,
    this.oldPassword,
    this.newPassword,
  });

  final String name;
  final String language;
  final String theme;
  final String? oldPassword;
  final String? newPassword;

  Map<String, dynamic> toJson() => pruneNulls({
        'name': name,
        'language': language,
        'theme': theme,
        'old_password': oldPassword,
        'new_password': newPassword,
      });
}

class LoginRequest {
  const LoginRequest({required this.name, required this.password});

  final String name;
  final String password;

  Map<String, dynamic> toJson() => {'name': name, 'password': password};
}

class AppLanguages {
  const AppLanguages._();

  static const Map<String, String> labels = {
    'ar': 'Arabic',
    'be': 'Belarusian',
    'bg': 'Bulgarian',
    'cs': 'Czech',
    'da': 'Danish',
    'de': 'German',
    'en': 'English',
    'es': 'Spanish',
    'fa': 'Persian',
    'fi': 'Finnish',
    'fr': 'French',
    'hr': 'Croatian',
    'hu': 'Hungarian',
    'id': 'Indonesian',
    'it': 'Italian',
    'ja': 'Japanese',
    'ko': 'Korean',
    'nl': 'Dutch',
    'no': 'Norwegian',
    'pl': 'Polish',
    'pt-br': 'Portuguese (Brazil)',
    'pt-pt': 'Portuguese (Portugal)',
    'ro': 'Romanian',
    'ru': 'Russian',
    'si-lk': 'Sinhala (Sri Lanka)',
    'sk': 'Slovak',
    'sl': 'Slovenian',
    'sr-cs': 'Serbian',
    'sv': 'Swedish',
    'th': 'Thai',
    'tr': 'Turkish',
    'uk': 'Ukrainian',
    'vi': 'Vietnamese',
    'zh-cn': 'Chinese (Simplified)',
    'zh-hk': 'Chinese (Hong Kong)',
    'zh-tw': 'Chinese (Traditional)',
  };

  static List<String> get codes => labels.keys.toList(growable: false);

  static String label(String code) => labels[code] ?? code;
}

class ProfileThemes {
  const ProfileThemes._();

  static const List<String> values = ['auto', 'light', 'dark'];

  static String label(String value) {
    switch (value) {
      case 'light':
        return 'Light';
      case 'dark':
        return 'Dark';
      default:
        return 'Auto';
    }
  }
}
