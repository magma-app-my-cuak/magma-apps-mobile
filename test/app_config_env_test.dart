import 'package:find_my_cuak/core/config/app_config.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() {
    AppConfig.setEnvForTesting(const {});
  });

  group('AppConfig .env loader', () {
    test('parseDotEnv parses comments, quotes, export, and BOM', () {
      final parsed = AppConfig.parseDotEnv(
        '\uFEFF# CARTO MAP\r\n'
        'CARTO_API_KEY=demo_carto_key_123\r\n'
        'export BACKEND_API_URL="http://10.0.2.2:8080"\r\n'
        "MAGMA_PROXY_BASE_URL='http://10.0.2.2:3000/api/magma'\r\n"
        'DEMO_MOBILE_TOKEN=tok_abc # inline comment\r\n',
      );

      expect(parsed['CARTO_API_KEY'], 'demo_carto_key_123');
      expect(parsed['BACKEND_API_URL'], 'http://10.0.2.2:8080');
      expect(parsed['MAGMA_PROXY_BASE_URL'], 'http://10.0.2.2:3000/api/magma');
      expect(parsed['DEMO_MOBILE_TOKEN'], 'tok_abc');
    });

    test('cartoPositronTileUrl appends ?key= when CARTO_API_KEY is set', () {
      AppConfig.setEnvForTesting(const {});
      expect(
        AppConfig.cartoPositronTileUrl,
        'https://{s}.basemaps.cartocdn.com/light_all/{z}/{x}/{y}.png',
      );

      AppConfig.setEnvForTesting(const {'CARTO_API_KEY': 'test_key_abc'});
      expect(AppConfig.cartoApiKey, 'test_key_abc');
      expect(
        AppConfig.cartoPositronTileUrl,
        'https://{s}.basemaps.cartocdn.com/light_all/{z}/{x}/{y}.png?key=test_key_abc',
      );
    });

    test('loadEnv loads bundled .env asset cleanly and ignores missing asset', () async {
      await AppConfig.loadEnv(assetPath: '.env.does_not_exist');
      expect(AppConfig.cartoApiKey, isEmpty);

      await AppConfig.loadEnv();
      if (AppConfig.cartoApiKey.isNotEmpty) {
        expect(AppConfig.cartoPositronTileUrl, contains('?key='));
      }
    });
  });
}
