import '../models/profile.dart';
import 'api_base.dart';

class ProfileApi extends ApiBase {
  ProfileApi(super.dio);

  Future<ProfileInfo> info() async {
    final json = await getJson('/control/profile');
    return ProfileInfo.fromJson(json);
  }

  Future<void> update(ProfileUpdateRequest request) async {
    await put('/control/profile/update', data: request.toJson());
  }

  Future<void> login(LoginRequest request) async {
    await post('/control/login', data: request.toJson());
  }
}
