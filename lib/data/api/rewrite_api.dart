import '../models/json_utils.dart';
import '../models/rewrite.dart';
import 'api_base.dart';

class RewriteApi extends ApiBase {
  RewriteApi(super.dio);

  Future<List<RewriteEntry>> list() async {
    final list = await getJsonList('/control/rewrite/list');
    return list
        .map((element) => RewriteEntry.fromJson(asMap(element)))
        .toList(growable: false);
  }

  Future<void> add(RewriteEntry entry) async {
    await post('/control/rewrite/add', data: entry.toJson());
  }

  Future<void> delete(RewriteEntry entry) async {
    await post('/control/rewrite/delete', data: entry.toJson());
  }

  Future<void> update(RewriteUpdateRequest request) async {
    await put('/control/rewrite/update', data: request.toJson());
  }

  Future<RewriteSettings> settings() async {
    final json = await getJson('/control/rewrite/settings');
    return RewriteSettings.fromJson(json);
  }

  Future<void> updateSettings(RewriteSettings settings) async {
    await put('/control/rewrite/settings/update', data: settings.toJson());
  }
}
