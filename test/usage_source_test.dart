import 'package:mihomo_tui/src/model/profile.dart';
import 'package:mihomo_tui/src/service/usage_source.dart';
import 'package:test/test.dart';

void main() {
  test('builds a usage source from a profile and its cached metadata', () {
    final source = usageSourceFromProfile(
      Profile(
        name: 'provider',
        url: 'https://example.com/sub',
        updatedAt: DateTime(2026, 12, 1, 8, 30),
        trafficUpload: 10,
        trafficDownload: 20,
        trafficTotal: 100,
        trafficExpireAt: DateTime(2027, 2, 7, 19, 53),
      ),
    );

    expect(source.label, 'provider');
    expect(source.url, 'https://example.com/sub');
    expect(source.cached?.used, 30);
    expect(source.cached?.remaining, 70);
    expect(source.cachedAt, DateTime(2026, 12, 1, 8, 30));
  });

  test('parses the current remote profile from Clash Verge data', () {
    final source = parseClashVergeUsageSource('''
current: current-id
items:
  - uid: other
    type: remote
    name: Other
    url: https://example.com/other
  - uid: current-id
    type: remote
    name: Provider
    url: https://example.com/current
    updated: 1795837195
    extra:
      upload: 10
      download: 20
      total: 100
      expire: 1802001189
''');

    expect(source, isNotNull);
    expect(source!.label, 'Provider');
    expect(source.url, 'https://example.com/current');
    expect(source.cached?.used, 30);
    expect(source.cached?.remaining, 70);
    expect(
      source.cachedAt,
      DateTime.fromMillisecondsSinceEpoch(1795837195 * 1000),
    );
  });

  test('does not guess when the current Clash Verge item is not remote', () {
    final source = parseClashVergeUsageSource('''
current: merge-id
items:
  - uid: merge-id
    type: merge
  - uid: remote-id
    type: remote
    name: Provider
    url: https://example.com/current
''');

    expect(source, isNull);
  });
}
