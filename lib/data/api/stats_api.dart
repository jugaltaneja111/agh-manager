import '../models/stats.dart';
import 'api_base.dart';

class StatsApi extends ApiBase {
  StatsApi(super.dio);

  Future<Stats> stats({Duration? recent}) async {
    final query = <String, dynamic>{};
    if (recent != null && recent > Duration.zero) {
      query['recent'] = recent.inMilliseconds;
    }
    final json = await getJson('/control/stats', query: query);
    return Stats.fromJson(json);
  }

  Future<void> reset() async {
    await post('/control/stats_reset');
  }

  Future<StatsSettings> config() async {
    final json = await getJson('/control/stats/config');
    return StatsSettings.fromJson(json);
  }

  Future<void> updateConfig(StatsSettings settings) async {
    await put('/control/stats/config/update', data: settings.toJson());
  }
}
