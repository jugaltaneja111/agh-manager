import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'providers.dart';

final dashboardHoursProvider = Provider<int>(
  (ref) => ref.watch(settingsProvider).dashboardHours,
);

final statusProvider = serverData(
  (ref, api) => api.global.status(),
);

final dnsConfigProvider = serverData(
  (ref, api) => api.global.dnsInfo(),
);

final statsProvider = serverData(
  (ref, api) => api.stats.stats(
    recent: Duration(hours: ref.watch(dashboardHoursProvider)),
  ),
);

final statsSettingsProvider = serverData(
  (ref, api) => api.stats.config(),
);

final versionCheckProvider = serverData(
  (ref, api) => api.global.checkVersion(),
);

final filteringStatusProvider = serverData(
  (ref, api) => api.filtering.status(),
);

final queryLogSettingsProvider = serverData(
  (ref, api) => api.queryLog.config(),
);

final clientsProvider = serverData(
  (ref, api) => api.clients.list(),
);

final accessListProvider = serverData(
  (ref, api) => api.clients.accessList(),
);

final rewriteListProvider = serverData(
  (ref, api) => api.rewrite.list(),
);

final rewriteSettingsProvider = serverData(
  (ref, api) => api.rewrite.settings(),
);

final safeBrowsingStatusProvider = serverData(
  (ref, api) => api.security.safeBrowsingStatus(),
);

final parentalStatusProvider = serverData(
  (ref, api) => api.security.parentalStatus(),
);

final safeSearchStatusProvider = serverData(
  (ref, api) => api.security.safeSearchStatus(),
);

final blockedServicesAllProvider = serverData(
  (ref, api) => api.security.blockedServicesAll(),
);

final blockedServicesProvider = serverData(
  (ref, api) => api.security.blockedServices(),
);

final dhcpStatusProvider = serverData(
  (ref, api) => api.dhcp.status(),
);

final dhcpInterfacesProvider = serverData(
  (ref, api) => api.dhcp.interfaces(),
);

final tlsStatusProvider = serverData(
  (ref, api) => api.tls.status(),
);

final profileInfoProvider = serverData(
  (ref, api) => api.profile.info(),
);

void refreshAllServerData(WidgetRef ref) {
  ref.invalidate(statusProvider);
  ref.invalidate(dnsConfigProvider);
  ref.invalidate(statsProvider);
  ref.invalidate(statsSettingsProvider);
  ref.invalidate(versionCheckProvider);
  ref.invalidate(filteringStatusProvider);
  ref.invalidate(queryLogSettingsProvider);
  ref.invalidate(clientsProvider);
  ref.invalidate(accessListProvider);
  ref.invalidate(rewriteListProvider);
  ref.invalidate(rewriteSettingsProvider);
  ref.invalidate(safeBrowsingStatusProvider);
  ref.invalidate(parentalStatusProvider);
  ref.invalidate(safeSearchStatusProvider);
  ref.invalidate(blockedServicesAllProvider);
  ref.invalidate(blockedServicesProvider);
  ref.invalidate(dhcpStatusProvider);
  ref.invalidate(dhcpInterfacesProvider);
  ref.invalidate(tlsStatusProvider);
  ref.invalidate(profileInfoProvider);
}
