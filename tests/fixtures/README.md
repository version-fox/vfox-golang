# Fixtures

Offline copies of what the hooks ask go.dev for, which `tests/releases_test.lua` answers the plugin's HTTP requests with. The JSON and the archive are from 2026-11-04. The stable and unstable sections of the page are from 2026-12-26, trimmed to one Linux amd64 archive each.

| File | From | Holds |
| --- | --- | --- |
| `dl.json` | `https://go.dev/dl/?mode=json` | the two current releases, `go1.27.3` and `go1.26.10` |
| `dl.html` | `https://go.dev/dl/` | `go1.27.3` in the stable section, `go1.28rc1` in the unstable section, then `div#archive` with `go1.27.2`, `go1.24.0` and `go1.20` |

The page now archives `go1.27.3`. Its block uses the current stable markup (`div.toggleVisible`) here to match `dl.json`. Both answers contain the same archive, so reading stable releases from the page as well as the JSON would list it twice.

Each of the older releases keeps its source archive and the archives and installers for the Linux, Windows and macOS platforms the tests use.

To add a release, copy its `div.toggle` (or `div.toggleVisible` for a current stable release) out of the page, keep the markup as it is and cut the rows down. To refresh the files, take the two addresses again and check that the digests the tests name still match.
