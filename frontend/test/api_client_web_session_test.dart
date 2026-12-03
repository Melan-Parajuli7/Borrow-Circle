import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:borrowcircle/core/constants/app_constants.dart';
import 'package:borrowcircle/core/network/api_client.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'refreshes a web session without readable refresh-token storage',
    () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final paths = <String>[];
      var profileRequests = 0;
      final client = MockClient((request) async {
        paths.add(request.url.path);
        if (request.url.path.endsWith(AppConstants.meEndpoint)) {
          profileRequests++;
          if (profileRequests == 1) {
            return http.Response('{"message":"Unauthorized"}', 401);
          }
          return http.Response(
            '{"user":{"id":7,"full_name":"Admin","email":"admin@example.com","role":"admin"}}',
            200,
          );
        }
        if (request.url.path.endsWith(AppConstants.refreshEndpoint)) {
          return http.Response('{"success":true}', 200);
        }
        return http.Response('Not found', 404);
      });

      final api = ApiClient(client, prefs, isWeb: true);
      final result = await api.get(AppConstants.meEndpoint);

      expect(result['user']['role'], 'admin');
      expect(paths, [
        '/api${AppConstants.meEndpoint}',
        '/api${AppConstants.refreshEndpoint}',
        '/api${AppConstants.meEndpoint}',
      ]);
      expect(prefs.getString(AppConstants.refreshTokenKey), isNull);
    },
  );
}
