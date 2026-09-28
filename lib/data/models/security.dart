import 'json_utils.dart';

class SafeSearchConfig {
  const SafeSearchConfig({
    this.enabled = false,
    this.bing = false,
    this.duckduckgo = false,
    this.ecosia = false,
    this.google = false,
    this.pixabay = false,
    this.yandex = false,
    this.youtube = false,
  });

  final bool enabled;
  final bool bing;
  final bool duckduckgo;
  final bool ecosia;
  final bool google;
  final bool pixabay;
  final bool yandex;
  final bool youtube;

  static const List<String> engines = [
    'google',
    'bing',
    'duckduckgo',
    'ecosia',
    'pixabay',
    'yandex',
    'youtube',
  ];

  static String engineLabel(String engine) {
    switch (engine) {
      case 'google':
        return 'Google';
      case 'bing':
        return 'Bing';
      case 'duckduckgo':
        return 'DuckDuckGo';
      case 'ecosia':
        return 'Ecosia';
      case 'pixabay':
        return 'Pixabay';
      case 'yandex':
        return 'Yandex';
      case 'youtube':
        return 'YouTube';
      default:
        return engine;
    }
  }

  bool engineEnabled(String engine) {
    switch (engine) {
      case 'google':
        return google;
      case 'bing':
        return bing;
      case 'duckduckgo':
        return duckduckgo;
      case 'ecosia':
        return ecosia;
      case 'pixabay':
        return pixabay;
      case 'yandex':
        return yandex;
      case 'youtube':
        return youtube;
      default:
        return false;
    }
  }

  SafeSearchConfig copyWith({
    bool? enabled,
    bool? bing,
    bool? duckduckgo,
    bool? ecosia,
    bool? google,
    bool? pixabay,
    bool? yandex,
    bool? youtube,
  }) {
    return SafeSearchConfig(
      enabled: enabled ?? this.enabled,
      bing: bing ?? this.bing,
      duckduckgo: duckduckgo ?? this.duckduckgo,
      ecosia: ecosia ?? this.ecosia,
      google: google ?? this.google,
      pixabay: pixabay ?? this.pixabay,
      yandex: yandex ?? this.yandex,
      youtube: youtube ?? this.youtube,
    );
  }

  SafeSearchConfig withEngine(String engine, bool value) {
    switch (engine) {
      case 'google':
        return copyWith(google: value);
      case 'bing':
        return copyWith(bing: value);
      case 'duckduckgo':
        return copyWith(duckduckgo: value);
      case 'ecosia':
        return copyWith(ecosia: value);
      case 'pixabay':
        return copyWith(pixabay: value);
      case 'yandex':
        return copyWith(yandex: value);
      case 'youtube':
        return copyWith(youtube: value);
      default:
        return this;
    }
  }

  factory SafeSearchConfig.fromJson(Map<String, dynamic> json) {
    return SafeSearchConfig(
      enabled: asBool(json['enabled']),
      bing: asBool(json['bing']),
      duckduckgo: asBool(json['duckduckgo']),
      ecosia: asBool(json['ecosia']),
      google: asBool(json['google']),
      pixabay: asBool(json['pixabay']),
      yandex: asBool(json['yandex']),
      youtube: asBool(json['youtube']),
    );
  }

  Map<String, dynamic> toJson() => {
        'enabled': enabled,
        'bing': bing,
        'duckduckgo': duckduckgo,
        'ecosia': ecosia,
        'google': google,
        'pixabay': pixabay,
        'yandex': yandex,
        'youtube': youtube,
      };
}

class ModuleStatus {
  const ModuleStatus({this.enabled = false});

  final bool enabled;

  factory ModuleStatus.fromJson(Map<String, dynamic> json) {
    return ModuleStatus(enabled: asBool(json['enabled']));
  }
}

class ParentalStatus {
  const ParentalStatus({this.enabled = false, this.sensitivity = 13});

  final bool enabled;
  final int sensitivity;

  static const int minSensitivity = 3;
  static const int maxSensitivity = 50;

  factory ParentalStatus.fromJson(Map<String, dynamic> json) {
    return ParentalStatus(
      enabled: asBool(json['enabled']),
      sensitivity: asInt(json['sensitivity'], 13),
    );
  }
}

class DayRange {
  const DayRange({this.start = 0, this.end = 0});

  final double start;
  final double end;

  bool get isEmpty => start >= end;

  factory DayRange.fromJson(Map<String, dynamic> json) {
    return DayRange(
      start: asDouble(json['start']),
      end: asDouble(json['end']),
    );
  }

  Map<String, dynamic> toJson() => {'start': start, 'end': end};
}

class Schedule {
  const Schedule({
    this.timeZone = 'Local',
    this.sun,
    this.mon,
    this.tue,
    this.wed,
    this.thu,
    this.fri,
    this.sat,
  });

  final String timeZone;
  final DayRange? sun;
  final DayRange? mon;
  final DayRange? tue;
  final DayRange? wed;
  final DayRange? thu;
  final DayRange? fri;
  final DayRange? sat;

  static const List<String> dayKeys = [
    'sun',
    'mon',
    'tue',
    'wed',
    'thu',
    'fri',
    'sat',
  ];

  static const List<String> dayLabels = [
    'Sunday',
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
  ];

  static String dayLabel(String key) {
    final index = dayKeys.indexOf(key);
    return index < 0 ? key : dayLabels[index];
  }

  bool get hasAnyRange => dayKeys.any((key) => rangeFor(key)?.isEmpty == false);

  DayRange? rangeFor(String key) {
    switch (key) {
      case 'sun':
        return sun;
      case 'mon':
        return mon;
      case 'tue':
        return tue;
      case 'wed':
        return wed;
      case 'thu':
        return thu;
      case 'fri':
        return fri;
      case 'sat':
        return sat;
      default:
        return null;
    }
  }

  Schedule withRange(String key, DayRange? range) {
    switch (key) {
      case 'sun':
        return Schedule(
          timeZone: timeZone,
          sun: range,
          mon: mon,
          tue: tue,
          wed: wed,
          thu: thu,
          fri: fri,
          sat: sat,
        );
      case 'mon':
        return Schedule(
          timeZone: timeZone,
          sun: sun,
          mon: range,
          tue: tue,
          wed: wed,
          thu: thu,
          fri: fri,
          sat: sat,
        );
      case 'tue':
        return Schedule(
          timeZone: timeZone,
          sun: sun,
          mon: mon,
          tue: range,
          wed: wed,
          thu: thu,
          fri: fri,
          sat: sat,
        );
      case 'wed':
        return Schedule(
          timeZone: timeZone,
          sun: sun,
          mon: mon,
          tue: tue,
          wed: range,
          thu: thu,
          fri: fri,
          sat: sat,
        );
      case 'thu':
        return Schedule(
          timeZone: timeZone,
          sun: sun,
          mon: mon,
          tue: tue,
          wed: wed,
          thu: range,
          fri: fri,
          sat: sat,
        );
      case 'fri':
        return Schedule(
          timeZone: timeZone,
          sun: sun,
          mon: mon,
          tue: tue,
          wed: wed,
          thu: thu,
          fri: range,
          sat: sat,
        );
      case 'sat':
        return Schedule(
          timeZone: timeZone,
          sun: sun,
          mon: mon,
          tue: tue,
          wed: wed,
          thu: thu,
          fri: fri,
          sat: range,
        );
      default:
        return this;
    }
  }

  Schedule withTimeZone(String value) {
    return Schedule(
      timeZone: value,
      sun: sun,
      mon: mon,
      tue: tue,
      wed: wed,
      thu: thu,
      fri: fri,
      sat: sat,
    );
  }

  static const Schedule empty = Schedule();

  factory Schedule.fromJson(Map<String, dynamic> json) {
    DayRange? parse(String key) {
      final value = json[key];
      if (value == null) return null;
      return DayRange.fromJson(asMap(value));
    }

    return Schedule(
      timeZone: asString(json['time_zone'], 'Local'),
      sun: parse('sun'),
      mon: parse('mon'),
      tue: parse('tue'),
      wed: parse('wed'),
      thu: parse('thu'),
      fri: parse('fri'),
      sat: parse('sat'),
    );
  }

  Map<String, dynamic> toJson() => {
        'time_zone': timeZone,
        'sun': (sun ?? const DayRange()).toJson(),
        'mon': (mon ?? const DayRange()).toJson(),
        'tue': (tue ?? const DayRange()).toJson(),
        'wed': (wed ?? const DayRange()).toJson(),
        'thu': (thu ?? const DayRange()).toJson(),
        'fri': (fri ?? const DayRange()).toJson(),
        'sat': (sat ?? const DayRange()).toJson(),
      };
}

class BlockedService {
  const BlockedService({
    this.iconSvg = '',
    this.id = '',
    this.name = '',
    this.rules = const [],
    this.groupId,
  });

  final String iconSvg;
  final String id;
  final String name;
  final List<String> rules;
  final String? groupId;

  factory BlockedService.fromJson(Map<String, dynamic> json) {
    return BlockedService(
      iconSvg: asString(json['icon_svg']),
      id: asString(json['id']),
      name: asString(json['name']),
      rules: asStringList(json['rules']),
      groupId: asStringOrNull(json['group_id']),
    );
  }
}

class ServiceGroup {
  const ServiceGroup({this.id = ''});

  final String id;

  factory ServiceGroup.fromJson(Map<String, dynamic> json) {
    return ServiceGroup(id: asString(json['id']));
  }
}

class BlockedServicesAll {
  const BlockedServicesAll({
    this.blockedServices = const [],
    this.groups = const [],
  });

  final List<BlockedService> blockedServices;
  final List<ServiceGroup> groups;

  factory BlockedServicesAll.fromJson(Map<String, dynamic> json) {
    return BlockedServicesAll(
      blockedServices: asList(json['blocked_services'])
          .map((element) => BlockedService.fromJson(asMap(element)))
          .toList(growable: false),
      groups: asList(json['groups'])
          .map((element) => ServiceGroup.fromJson(asMap(element)))
          .toList(growable: false),
    );
  }
}

class BlockedServicesSchedule {
  const BlockedServicesSchedule({
    this.schedule = Schedule.empty,
    this.ids = const [],
  });

  final Schedule schedule;
  final List<String> ids;

  BlockedServicesSchedule copyWith({Schedule? schedule, List<String>? ids}) {
    return BlockedServicesSchedule(
      schedule: schedule ?? this.schedule,
      ids: ids ?? this.ids,
    );
  }

  factory BlockedServicesSchedule.fromJson(Map<String, dynamic> json) {
    return BlockedServicesSchedule(
      schedule: Schedule.fromJson(asMap(json['schedule'])),
      ids: asStringList(json['ids']),
    );
  }

  Map<String, dynamic> toJson() => {
        'schedule': schedule.toJson(),
        'ids': ids,
      };
}
