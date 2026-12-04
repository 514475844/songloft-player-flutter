import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:songloft_flutter/features/library/data/songs_api.dart';
import 'package:songloft_flutter/shared/models/song.dart';

void main() {
  test('批量自动识别为每轮探测留出请求时间', () async {
    const defaultTimeout = Duration(seconds: 15);
    final dio = Dio(BaseOptions(receiveTimeout: defaultTimeout));
    final requests = <RequestOptions>[];
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (request, handler) {
          requests.add(request);
          handler.resolve(
            Response(requestOptions: request, data: {'updated': 10}),
          );
        },
      ),
    );
    final api = SongsApi(dio);
    final ids = List.generate(10, (index) => index + 1);

    expect(
      await api.batchUpdateRadioMode(ids, radioMode: RadioMode.automatic),
      10,
    );
    await api.batchUpdateRadioMode(ids, radioMode: RadioMode.flv);

    expect(requests.first.receiveTimeout, const Duration(seconds: 20));
    expect(requests.last.receiveTimeout, defaultTimeout);
  });
}
