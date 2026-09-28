import 'json_utils.dart';

class VersionInfo {
  const VersionInfo({
    required this.disabled,
    this.newVersion,
    this.announcement,
    this.announcementUrl,
    this.canAutoupdate = false,
  });

  final bool disabled;
  final String? newVersion;
  final String? announcement;
  final String? announcementUrl;
  final bool canAutoupdate;

  bool get hasUpdate =>
      newVersion != null && newVersion!.isNotEmpty && !disabled;

  factory VersionInfo.fromJson(Map<String, dynamic> json) {
    return VersionInfo(
      disabled: asBool(json['disabled']),
      newVersion: asStringOrNull(json['new_version']),
      announcement: asStringOrNull(json['announcement']),
      announcementUrl: asStringOrNull(json['announcement_url']),
      canAutoupdate: asBool(json['can_autoupdate']),
    );
  }

  static const VersionInfo none = VersionInfo(disabled: true);
}
