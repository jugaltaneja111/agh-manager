import '../models/tls.dart';
import 'api_base.dart';

class TlsApi extends ApiBase {
  TlsApi(super.dio);

  Future<TlsConfig> status() async {
    final json = await getJson('/control/tls/status');
    return TlsConfig.fromJson(json);
  }

  Future<TlsConfig> configure(TlsConfig config) async {
    final json = await postJson(
      '/control/tls/configure',
      data: config.toJson(),
    );
    return TlsConfig.fromJson(json);
  }

  Future<TlsConfig> validate(TlsConfig config) async {
    final json = await postJson('/control/tls/validate', data: config.toJson());
    return TlsConfig.fromJson(json);
  }

  Future<List<int>> downloadMobileConfig({
    required bool dnsOverHttps,
    required String host,
    String? clientId,
  }) {
    final query = <String, dynamic>{'host': host};
    if (clientId != null && clientId.trim().isNotEmpty) {
      query['client_id'] = clientId.trim();
    }
    final path = dnsOverHttps
        ? '/control/apple/doh.mobileconfig'
        : '/control/apple/dot.mobileconfig';
    return getBytes(path, query: query);
  }
}
