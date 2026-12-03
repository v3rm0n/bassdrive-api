import 'dart:convert';
import 'package:collection/collection.dart';
import 'package:http/http.dart' as http;
import 'package:html/parser.dart' show parse;

const days = [
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday'
];

final archiveBaseUri = Uri.http('archives.bassdrivearchive.com', '/');
final _scheduleUri = Uri.https('www.bassdrive.com', '/');

Future<String> generateJSON({http.Client? client}) async {
  final snapshot = await _scrape(client);
  return const JsonEncoder.withIndent('  ').convert(snapshot.json);
}

Future<Map<String, String>> generateSiteFiles({http.Client? client}) async {
  final snapshot = await _scrape(client);
  const schedulePath = 'v2/schedule.json';
  final files = {
    'api.json': const JsonEncoder.withIndent('  ').convert(snapshot.json),
    schedulePath: jsonEncode(snapshot.json['schedule']),
  };
  final archiveLinks = <String, String>{};
  for (final MapEntry(key: day, value: archive) in snapshot.archive.entries) {
    final path = 'v2/archive/${day.toLowerCase()}.json';
    archiveLinks[day] = '/$path';
    files[path] = jsonEncode(archive);
  }
  files['v2/api.json'] = jsonEncode({
    ...snapshot.json,
    'archive': archiveLinks,
    'schedule': '/$schedulePath',
  });
  return files;
}

Future<({Map<String, Object> json, Map<String, Map<String, Object>> archive})>
    _scrape(http.Client? client) async {
  final requestClient = client ?? http.Client();
  final archiveJson = <String, Map<String, Object>>{};
  final json = <String, Object>{
    'live': 'https://bassdrive.radioca.st/stream',
    'archive': archiveJson,
    'updated': DateTime.timestamp().toIso8601String(),
  };
  try {
    json['schedule'] = await _getSchedule(requestClient);
    await Future.wait(days.mapIndexed((index, day) async {
      final showsJson = <Map<String, Object>>[];
      archiveJson[day] = {'shows': showsJson};
      final showUri = archiveBaseUri.resolve('${index + 1} - $day/');
      final shows = await getList(requestClient, showUri);
      await Future.wait(shows.map((show) async {
        if (show.endsWith('.mp3')) {
          return;
        }
        final episodes = await getList(requestClient, showUri.resolve(show));
        if (episodes.isNotEmpty) {
          final jsonShow = <String, Object>{};
          final episodesJson = [];
          jsonShow['episodes'] = episodesJson;
          final showName = show.substring(0, show.length - 1);
          jsonShow['name'] = Uri.decodeComponent(showName);
          await Future.wait(episodes.map((episode) async {
            final episodeName = episode.replaceFirst('.mp3', '');
            if (episodeName.startsWith('..')) {
              return;
            }
            final episodeJson = {};
            episodeJson['name'] = Uri.decodeComponent(episodeName);
            episodeJson['show'] = Uri.decodeComponent(showName);
            episodeJson['url'] = Uri.decodeFull(
                showUri.resolve(show).resolve(episode).toString());
            episodeJson['encodedUrl'] =
                showUri.resolve(show).resolve(episode).toString();
            episodesJson.add(episodeJson);
          }));
          if (episodesJson.isNotEmpty) {
            showsJson.add(jsonShow);
          }
        }
      }));
    }));
  } finally {
    if (client == null) requestClient.close();
  }
  return (json: json, archive: archiveJson);
}

Future<List<Map<String, String?>>> _getSchedule(http.Client client) async {
  final response =
      await client.get(_scheduleUri).timeout(const Duration(seconds: 15));
  if (response.statusCode != 200) {
    throw http.ClientException(
        'Bassdrive schedule returned HTTP ${response.statusCode}',
        _scheduleUri);
  }

  final document = parse(response.bodyBytes);
  final rows = document.querySelectorAll('#tabs ul.schedule > li');
  if (rows.isEmpty) {
    throw const FormatException('Bassdrive schedule contains no shows');
  }

  return rows.map((row) {
    final title = row.querySelector('.title');
    final location = title?.querySelector('.location');
    final locationName = location?.text.trim();
    location?.remove();
    final name = title?.text.trim();
    final href = row.querySelector('a')?.attributes['href']?.trim();
    final times = row.querySelectorAll('local-time[datetime]');
    if (name == null || name.isEmpty || times.length != 2) {
      throw const FormatException('Invalid Bassdrive schedule entry');
    }

    final start = DateTime.tryParse(times.first.attributes['datetime']!);
    final end = DateTime.tryParse(times.last.attributes['datetime']!);
    if (start == null ||
        end == null ||
        !start.isUtc ||
        !end.isUtc ||
        !end.isAfter(start)) {
      throw FormatException('Invalid Bassdrive schedule times for $name');
    }

    return {
      'name': name,
      'location': locationName == '' ? null : locationName,
      'url': href == null || href.isEmpty
          ? null
          : _scheduleUri.resolve(href).toString(),
      'start': start.toIso8601String(),
      'end': end.toIso8601String(),
    };
  }).toList();
}

Future<Iterable<String>> getList(http.Client client, Uri uri) async {
  final response = await client.get(uri);
  final document = parse(response.body);
  final links = document.querySelectorAll('tr td a');
  return links
      .whereNot((link) => link.innerHtml == 'Parent Directory')
      .map((link) => link.attributes['href']!);
}
