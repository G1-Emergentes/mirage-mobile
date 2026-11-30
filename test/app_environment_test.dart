import 'package:flutter_test/flutter_test.dart';
import 'package:miragemobile/avatar/infrastructure/dio_avatar_repository.dart';
import 'package:miragemobile/closet/infrastructure/dio_closet_repository.dart';
import 'package:miragemobile/shared/config/app_environment.dart';

void main() {
  test('without defines the app uses the deployed services', () {
    expect(AppEnvironment.local().apiBaseUrl, AppEnvironment.gatewayUrl);
    expect(serviceUrl('', 8081), '${AppEnvironment.gatewayUrl}/api/v1');
    expect(serviceUrl(AppEnvironment.socialUrl, 8083), AppEnvironment.socialUrl);
    expect(DioAvatarRepository.new, returnsNormally);
  });
}
