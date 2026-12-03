import 'dart:convert';

import 'package:bassdrive_api/bassdrive_api.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:test/test.dart';

void main() {
  test('both versions publish the same schedule and archive', () async {
    var scheduleRequests = 0;
    final client = MockClient((request) async {
      if (request.url.host == 'www.bassdrive.com') {
        scheduleRequests++;
        return http.Response(
            '''
          <meta charset="utf-8">
          <div id="tabs">
            <div id="tabs-0"><ul class="schedule">
              <li><a href="radio/late show">
                <p class="title">Late &amp; Live <span class="location">Montréal</span></p>
                <span class="time">
                  <local-time datetime="2026-07-12T23:30:00-04:00"></local-time>
                  <local-time datetime="2026-07-13T01:00:00-04:00"></local-time>
                </span>
              </a></li>
            </ul></div>
            <div id="tabs-1"><ul class="schedule">
              <li>
                <p class="title">Monday Show</p>
                <local-time datetime="2026-07-13T08:00:00-04:00"></local-time>
                <local-time datetime="2026-07-13T10:00:00-04:00"></local-time>
              </li>
            </ul></div>
          </div>
        ''',
            200,
            headers: {'content-type': 'text/html; charset=utf-8'});
      }

      expect(request.url.host, 'archives.bassdrivearchive.com');
      final path = request.url.pathSegments;
      if (path.first != '1 - Monday') return http.Response('', 200);
      final target =
          path[1] == 'Example Show' ? 'Episode.mp3' : 'Example%20Show/';
      return http.Response(
        '<table><tr><td><a href="$target">$target</a></td></tr></table>',
        200,
      );
    });
    addTearDown(client.close);

    final files = await generateSiteFiles(client: client);
    final json = jsonDecode(files['api.json']!) as Map;
    expect(json['live'], 'https://bassdrive.radioca.st/stream');
    expect(DateTime.parse(json['updated'] as String).isUtc, isTrue);
    expect(json['archive'].keys, orderedEquals(days));
    expect(json['archive']['Monday']['shows'][0]['episodes'][0]['encodedUrl'],
        'http://archives.bassdrivearchive.com/1%20-%20Monday/Example%20Show/Episode.mp3');
    expect(json['schedule'], [
      {
        'name': 'Late & Live',
        'location': 'Montréal',
        'url': 'https://www.bassdrive.com/radio/late%20show',
        'start': '2026-07-13T03:30:00.000Z',
        'end': '2026-07-13T05:00:00.000Z',
      },
      {
        'name': 'Monday Show',
        'location': null,
        'url': null,
        'start': '2026-07-13T12:00:00.000Z',
        'end': '2026-07-13T14:00:00.000Z',
      },
    ]);

    expect(scheduleRequests, 1);
    expect(files.length, days.length + 3);
    final manifest = jsonDecode(files['v2/api.json']!) as Map;
    final links = {
      for (final day in days) day: '/v2/archive/${day.toLowerCase()}.json',
    };
    expect(manifest, {
      ...json,
      'archive': links,
      'schedule': '/v2/schedule.json',
    });
    expect(jsonDecode(files['v2/schedule.json']!), json['schedule']);
    for (final MapEntry(key: day, value: path) in links.entries) {
      expect(jsonDecode(files[path.substring(1)]!), json['archive'][day]);
    }
  });

  test('generate fails if the schedule is missing', () async {
    final client = MockClient((_) async => http.Response('<html></html>', 200));
    addTearDown(client.close);

    await expectLater(generateJSON(client: client), throwsFormatException);
  });
}
