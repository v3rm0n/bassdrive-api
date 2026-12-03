# Bassdrive API

A Dart scraper that exposes the [Bassdrive archive](http://archives.bassdrivearchive.com), live stream, and broadcast schedule as a JSON API.

## Details

The hourly build scrapes the archive and the [schedule on Bassdrive's homepage](https://www.bassdrive.com/) and publishes two API versions from the same data.

- [`/api.json`](https://bd.maido.io/api.json) includes the complete archive alongside `live`, `updated`, and `schedule`.
- [`/v2/api.json`](https://bd.maido.io/v2/api.json) includes `live`, `updated`, and paths to the schedule and archive files. The `schedule` field links to [`/v2/schedule.json`](https://bd.maido.io/v2/schedule.json), which returns the same array as `schedule` in `/api.json`. The `archive` object maps weekday names such as `Monday` to paths such as `/v2/archive/monday.json`. Each weekday file contains a `shows` array with the same show and episode objects as the corresponding weekday in `/api.json`. Resolve each path against the API origin and fetch it as needed.

The schedule array lists the broadcast slots from the seven days Bassdrive publishes, in site order. Each slot contains `name`, `location`, `url`, `start`, and `end`. The start and end are ISO 8601 timestamps in UTC. The location and show page URL can be `null` if Bassdrive omits them.

If the schedule cannot be fetched or parsed, the build fails and the last successful JSON stays published.

Run `dart run bin/bassdrive_api.dart build` to generate both versions in the `build` directory. Run `dart run` to print the original API JSON to stdout.
