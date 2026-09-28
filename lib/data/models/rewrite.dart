import 'json_utils.dart';

class RewriteEntry {
  const RewriteEntry({
    this.domain = '',
    this.answer = '',
    this.enabled = true,
  });

  final String domain;
  final String answer;
  final bool enabled;

  RewriteEntry copyWith({String? domain, String? answer, bool? enabled}) {
    return RewriteEntry(
      domain: domain ?? this.domain,
      answer: answer ?? this.answer,
      enabled: enabled ?? this.enabled,
    );
  }

  factory RewriteEntry.fromJson(Map<String, dynamic> json) {
    return RewriteEntry(
      domain: asString(json['domain']),
      answer: asString(json['answer']),
      enabled: asBool(json['enabled'], true),
    );
  }

  Map<String, dynamic> toJson() => {
        'domain': domain,
        'answer': answer,
        'enabled': enabled,
      };
}

class RewriteUpdateRequest {
  const RewriteUpdateRequest({required this.target, required this.update});

  final RewriteEntry target;
  final RewriteEntry update;

  Map<String, dynamic> toJson() => {
        'target': target.toJson(),
        'update': update.toJson(),
      };
}

class RewriteSettings {
  const RewriteSettings({this.enabled = true});

  final bool enabled;

  factory RewriteSettings.fromJson(Map<String, dynamic> json) {
    return RewriteSettings(enabled: asBool(json['enabled'], true));
  }

  Map<String, dynamic> toJson() => {'enabled': enabled};
}
