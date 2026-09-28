import '../models/dhcp.dart';
import '../models/json_utils.dart';
import 'api_base.dart';

class DhcpApi extends ApiBase {
  DhcpApi(super.dio);

  Future<DhcpStatus> status() async {
    final json = await getJson('/control/dhcp/status');
    return DhcpStatus.fromJson(json);
  }

  Future<List<DhcpInterface>> interfaces() async {
    final json = await getJson('/control/dhcp/interfaces');
    final result = <DhcpInterface>[];
    json.forEach((key, value) {
      final map = asMap(value);
      map['name'] = key;
      result.add(DhcpInterface.fromJson(map));
    });
    return result;
  }

  Future<void> setConfig(DhcpConfig config) async {
    await post('/control/dhcp/set_config', data: config.toJson());
  }

  Future<void> addStaticLease(DhcpStaticLease lease) async {
    await post('/control/dhcp/add_static_lease', data: lease.toJson());
  }

  Future<void> removeStaticLease(DhcpStaticLease lease) async {
    await post('/control/dhcp/remove_static_lease', data: lease.toJson());
  }

  Future<void> updateStaticLease(DhcpStaticLease lease) async {
    await post('/control/dhcp/update_static_lease', data: lease.toJson());
  }

  Future<void> reset() async {
    await post('/control/dhcp/reset');
  }

  Future<void> resetLeases() async {
    await post('/control/dhcp/reset_leases');
  }

  Future<DhcpSearchResult> findActiveDhcp(String interfaceName) async {
    final json = await postJson(
      '/control/dhcp/find_active_dhcp',
      data: DhcpFindActiveRequest(interfaceName).toJson(),
    );
    return DhcpSearchResult.fromJson(json);
  }
}
