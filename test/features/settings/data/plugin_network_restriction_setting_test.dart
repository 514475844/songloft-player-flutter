import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:songloft_flutter/features/settings/data/settings_api.dart';
import 'package:songloft_flutter/features/settings/presentation/providers/settings_provider.dart';

class _RestrictionAdapter implements HttpClientAdapter {
  bool enabled = false;
  int readStatus = 200;
  int writeStatus = 200;
  final requests = <RequestOptions>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? stream,
    Future<void>? cancel,
  ) async {
    requests.add(options);
    final saving = options.method == 'PUT';
    final status = saving ? writeStatus : readStatus;
    if (saving && status == 200) {
      enabled = (options.data as Map)['enabled'] as bool;
    }
    return ResponseBody.fromString(
      jsonEncode(status == 200 ? {'enabled': enabled} : {'error': 'failed'}),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  late _RestrictionAdapter adapter;
  late ProviderContainer container;

  setUp(() {
    adapter = _RestrictionAdapter();
    final dio = Dio(BaseOptions(baseUrl: 'https://server.test'))
      ..httpClientAdapter = adapter;
    addTearDown(dio.close);
    container = ProviderContainer(
      overrides: [settingsApiProvider.overrideWithValue(SettingsApi(dio: dio))],
    );
    addTearDown(container.dispose);
  });

  test(
    'reads off, persists true and false, and keeps the last saved value on error',
    () async {
      final provider = pluginNetworkRestrictionProvider;
      expect(await container.read(provider.future), (
        enabled: false,
        saving: false,
      ));
      final notifier = container.read(provider.notifier);

      await notifier.setValue(true);
      expect(container.read(provider).value, (enabled: true, saving: false));

      adapter.writeStatus = 500;
      await expectLater(notifier.setValue(false), throwsException);
      expect(container.read(provider).value, (enabled: true, saving: false));

      adapter.writeStatus = 200;
      await notifier.setValue(false);
      expect(container.read(provider).value, (enabled: false, saving: false));
      expect(adapter.requests.map((request) => request.uri.path).toSet(), {
        '/api/v1/settings/plugin-network-restriction',
      });
    },
  );

  test('an older server exposes no plugin restriction setting', () async {
    adapter.readStatus = 404;
    final provider = pluginNetworkRestrictionProvider;
    expect(await container.read(provider.future), isNull);
    await container.read(provider.notifier).setValue(true);
    expect(adapter.requests.single.method, 'GET');
  });
}
