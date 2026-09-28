import '../models/security.dart';
import 'api_base.dart';

class SecurityApi extends ApiBase {
  SecurityApi(super.dio);

  Future<ModuleStatus> safeBrowsingStatus() async {
    final json = await getJson('/control/safebrowsing/status');
    return ModuleStatus.fromJson(json);
  }

  Future<void> setSafeBrowsingEnabled(bool enabled) async {
    await post(
      enabled ? '/control/safebrowsing/enable' : '/control/safebrowsing/disable',
    );
  }

  Future<ParentalStatus> parentalStatus() async {
    final json = await getJson('/control/parental/status');
    return ParentalStatus.fromJson(json);
  }

  Future<void> setParentalEnabled(bool enabled, {int? sensitivity}) async {
    if (enabled) {
      await post(
        '/control/parental/enable',
        data: sensitivity == null ? null : {'sensitivity': sensitivity},
      );
    } else {
      await post('/control/parental/disable');
    }
  }

  Future<SafeSearchConfig> safeSearchStatus() async {
    final json = await getJson('/control/safesearch/status');
    return SafeSearchConfig.fromJson(json);
  }

  Future<void> updateSafeSearch(SafeSearchConfig config) async {
    await put('/control/safesearch/settings', data: config.toJson());
  }

  Future<BlockedServicesAll> blockedServicesAll() async {
    final json = await getJson('/control/blocked_services/all');
    return BlockedServicesAll.fromJson(json);
  }

  Future<BlockedServicesSchedule> blockedServices() async {
    final json = await getJson('/control/blocked_services/get');
    return BlockedServicesSchedule.fromJson(json);
  }

  Future<void> updateBlockedServices(BlockedServicesSchedule schedule) async {
    await put('/control/blocked_services/update', data: schedule.toJson());
  }
}
