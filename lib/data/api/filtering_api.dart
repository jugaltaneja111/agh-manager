import '../models/filtering.dart';
import 'api_base.dart';

class FilteringApi extends ApiBase {
  FilteringApi(super.dio);

  Future<FilterStatus> status() async {
    final json = await getJson('/control/filtering/status');
    return FilterStatus.fromJson(json);
  }

  Future<void> setConfig(FilterConfig config) async {
    await post('/control/filtering/config', data: config.toJson());
  }

  Future<void> addUrl(AddFilterRequest request) async {
    await post('/control/filtering/add_url', data: request.toJson());
  }

  Future<void> removeUrl(RemoveFilterRequest request) async {
    await post('/control/filtering/remove_url', data: request.toJson());
  }

  Future<void> setUrl(FilterSetUrlRequest request) async {
    await post('/control/filtering/set_url', data: request.toJson());
  }

  Future<FilterRefreshResult> refresh({bool whitelist = false}) async {
    final json = await postJson(
      '/control/filtering/refresh',
      data: FilterRefreshRequest(whitelist: whitelist).toJson(),
    );
    return FilterRefreshResult.fromJson(json);
  }

  Future<void> setRules(List<String> rules) async {
    await post(
      '/control/filtering/set_rules',
      data: SetRulesRequest(rules).toJson(),
    );
  }

  Future<FilterCheckHostResponse> checkHost({
    required String name,
    String? client,
    String? qtype,
  }) async {
    final query = <String, dynamic>{'name': name};
    if (client != null && client.trim().isNotEmpty) {
      query['client'] = client.trim();
    }
    if (qtype != null && qtype.trim().isNotEmpty) {
      query['qtype'] = qtype.trim().toUpperCase();
    }
    final json = await getJson('/control/filtering/check_host', query: query);
    return FilterCheckHostResponse.fromJson(json);
  }
}
