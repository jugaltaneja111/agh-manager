import '../models/dns.dart';
import '../models/json_utils.dart';
import '../models/status.dart';
import '../models/version.dart';
import 'api_base.dart';

class GlobalApi extends ApiBase {
  GlobalApi(super.dio);

  Future<ServerStatus> status() async {
    final json = await getJson('/control/status');
    return ServerStatus.fromJson(json);
  }

  Future<DnsConfig> dnsInfo() async {
    final json = await getJson('/control/dns_info');
    return DnsConfig.fromJson(json);
  }

  Future<void> setDnsConfig(DnsConfig config) async {
    await post('/control/dns_config', data: config.toJson());
  }

  Future<void> setProtection(SetProtectionRequest request) async {
    await post('/control/protection', data: request.toJson());
  }

  Future<void> clearCache() async {
    await post('/control/cache_clear');
  }

  Future<Map<String, String>> testUpstreamDns(
    UpstreamTestRequest request,
  ) async {
    final json = await postJson(
      '/control/test_upstream_dns',
      data: request.toJson(),
    );
    final result = <String, String>{};
    json.forEach((key, value) {
      result[key] = asString(value);
    });
    return result;
  }

  Future<VersionInfo> checkVersion({bool recheckNow = false}) async {
    final json = await postJson(
      '/control/version.json',
      data: {'recheck_now': recheckNow},
    );
    return VersionInfo.fromJson(json);
  }

  Future<void> beginUpdate() async {
    await post('/control/update');
  }
}
