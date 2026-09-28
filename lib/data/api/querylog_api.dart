import '../models/querylog.dart';
import 'api_base.dart';

class QueryLogApi extends ApiBase {
  QueryLogApi(super.dio);

  Future<QueryLog> query({
    DateTime? olderThan,
    int? offset,
    int? limit,
    String? search,
    List<String>? reasons,
  }) async {
    final query = <String, dynamic>{};
    if (olderThan != null) {
      query['older_than'] = olderThan.toUtc().toIso8601String();
    }
    if (offset != null) {
      query['offset'] = offset;
    }
    if (limit != null) {
      query['limit'] = limit;
    }
    if (search != null && search.trim().isNotEmpty) {
      query['search'] = search.trim();
    }
    if (reasons != null && reasons.isNotEmpty) {
      query['reason'] = reasons;
    }
    final json = await getJson('/control/querylog', query: query);
    return QueryLog.fromJson(json);
  }

  Future<void> clear() async {
    await post('/control/querylog_clear');
  }

  Future<QueryLogSettings> config() async {
    final json = await getJson('/control/querylog/config');
    return QueryLogSettings.fromJson(json);
  }

  Future<void> updateConfig(QueryLogSettings settings) async {
    await put('/control/querylog/config/update', data: settings.toJson());
  }
}
