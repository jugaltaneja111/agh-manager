import '../models/clients.dart';
import '../models/json_utils.dart';
import 'api_base.dart';

class ClientsApi extends ApiBase {
  ClientsApi(super.dio);

  Future<ClientsResponse> list() async {
    final json = await getJson('/control/clients');
    return ClientsResponse.fromJson(json);
  }

  Future<void> add(Client client) async {
    await post('/control/clients/add', data: client.toJson());
  }

  Future<void> update(ClientUpdateRequest request) async {
    await post('/control/clients/update', data: request.toJson());
  }

  Future<void> delete(String name) async {
    await post(
      '/control/clients/delete',
      data: ClientDeleteRequest(name).toJson(),
    );
  }

  Future<List<ClientSearchEntry>> search(List<String> ids) async {
    final list = await postJsonList(
      '/control/clients/search',
      data: ClientSearchRequest(ids).toJson(),
    );
    final result = <ClientSearchEntry>[];
    for (final element in list) {
      final map = asMap(element);
      map.forEach((key, value) {
        result.add(
          ClientSearchEntry(id: key, client: Client.fromJson(asMap(value))),
        );
      });
    }
    return result;
  }

  Future<AccessList> accessList() async {
    final json = await getJson('/control/access/list');
    return AccessList.fromJson(json);
  }

  Future<void> setAccess(AccessList access) async {
    await post('/control/access/set', data: access.toJson());
  }
}
