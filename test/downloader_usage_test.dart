import 'dart:io';

import 'package:mihomo_tui/src/service/downloader.dart';
import 'package:test/test.dart';

void main() {
  late HttpServer server;
  late String baseUrl;
  late int statusCode;
  late String? userInfo;

  setUpAll(() async {
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    baseUrl = 'http://127.0.0.1:${server.port}/sub';
    server.listen((request) async {
      try {
        request.response.statusCode = statusCode;
        if (userInfo != null) {
          request.response.headers.set(
            'subscription-userinfo',
            userInfo!,
          );
        }
        request.response.write('mode: rule\nrules: []\n');
        await request.response.close();
      } catch (_) {
        // The client cancels the body after reading headers.
      }
    });
  });

  tearDownAll(() async {
    await server.close(force: true);
  });

  setUp(() {
    statusCode = 200;
    userInfo = 'upload=1024; download=2048; total=1048576; expire=1893456000';
  });

  test('fetches and parses the subscription usage header', () async {
    final info = await Downloader(proxy: '').fetchUsage(baseUrl);

    expect(info.upload, 1024);
    expect(info.download, 2048);
    expect(info.used, 3072);
    expect(info.total, 1048576);
    expect(info.remaining, 1048576 - 3072);
  });

  test('fails when the provider does not report usage', () async {
    userInfo = null;

    await expectLater(
      Downloader(proxy: '').fetchUsage(baseUrl),
      throwsA(isA<DownloadException>()),
    );
  });

  test('fails on a non-success response', () async {
    statusCode = 500;

    await expectLater(
      Downloader(proxy: '').fetchUsage(baseUrl),
      throwsA(isA<DownloadException>()),
    );
  });
}
