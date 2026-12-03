# Bassdrive API

A Dart scraper that exposes the [Bassdrive archive](http://archives.bassdrivearchive.com), live stream, and broadcast schedule as a JSON API.

## Details

The hourly build scrapes the archive and the [schedule on Bassdrive's homepage](https://www.bassdrive.com/) and publishes a single [`api.json` file](https://bd.maido.io/api.json).

The top-level `schedule` array lists the broadcast slots from the seven days Bassdrive publishes, in site order. Each slot contains `name`, `location`, `url`, `start`, and `end`. The start and end are ISO 8601 timestamps in UTC. The location and show page URL can be `null` if Bassdrive omits them.

If the schedule cannot be fetched or parsed, the build fails and the last successful JSON stays published.
