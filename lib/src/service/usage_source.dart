/// Resolves subscription quota sources and cached provider metadata.
library;

import 'package:yaml/yaml.dart';

import '../model/profile.dart';
import '../util/url.dart';
import 'downloader.dart';

class UsageSource {
  const UsageSource({
    required this.label,
    this.url,
    this.cached,
    this.cachedAt,
  });

  final String label;
  final String? url;
  final SubscriptionInfo? cached;
  final DateTime? cachedAt;
}

UsageSource usageSourceFromProfile(Profile profile) {
  final rawUrl = profile.url.trim();
  final url = rawUrl.isEmpty || validateSubscriptionUrl(rawUrl) != null
      ? null
      : normalizeHttpUri(rawUrl)?.toString();
  final hasCached = profile.trafficUpload != null ||
      profile.trafficDownload != null ||
      profile.trafficTotal != null ||
      profile.trafficExpireAt != null;
  return UsageSource(
    label: profile.name,
    url: url,
    cached: hasCached
        ? SubscriptionInfo(
            upload: profile.trafficUpload ?? 0,
            download: profile.trafficDownload ?? 0,
            total: profile.trafficTotal,
            expireAt: profile.trafficExpireAt,
          )
        : null,
    cachedAt: profile.updatedAt,
  );
}

/// Parses the current remote profile from Clash Verge Rev's `profiles.yaml`.
/// This supports VPN X profiles imported as local snapshots without copying
/// the subscription URL out of the source client.
UsageSource? parseClashVergeUsageSource(String content) {
  final dynamic document;
  try {
    document = loadYaml(content);
  } catch (_) {
    return null;
  }
  if (document is! YamlMap) return null;

  final current = document['current'];
  final items = document['items'];
  if (items is! YamlList) return null;

  YamlMap? selected;
  YamlMap? firstRemote;
  for (final item in items) {
    if (item is! YamlMap || item['type'] != 'remote') continue;
    firstRemote ??= item;
    if (current is String && item['uid'] == current) {
      selected = item;
      break;
    }
  }
  selected ??= current == null ? firstRemote : null;
  if (selected == null) return null;

  final rawUrl = selected['url'];
  if (rawUrl is! String || validateSubscriptionUrl(rawUrl) != null) {
    return null;
  }
  final name = selected['name'];
  final label = name is String && name.trim().isNotEmpty
      ? name.trim()
      : 'Clash Verge subscription';

  int? readInt(Object? value) {
    if (value is int) return value;
    if (value is String) return int.tryParse(value);
    return null;
  }

  DateTime? readEpoch(Object? value) {
    final seconds = readInt(value);
    if (seconds == null || seconds <= 0) return null;
    return DateTime.fromMillisecondsSinceEpoch(seconds * 1000);
  }

  final extra = selected['extra'];
  SubscriptionInfo? cached;
  if (extra is YamlMap) {
    cached = SubscriptionInfo(
      upload: readInt(extra['upload']) ?? 0,
      download: readInt(extra['download']) ?? 0,
      total: readInt(extra['total']),
      expireAt: readEpoch(extra['expire']),
    );
    if (!cached.hasAny) cached = null;
  }

  return UsageSource(
    label: label,
    url: normalizeHttpUri(rawUrl)?.toString(),
    cached: cached,
    cachedAt: readEpoch(selected['updated']),
  );
}
