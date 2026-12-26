# Fixtures

Offline copies of what the hooks ask go.dev for, which `tests/releases_test.lua` answers the plugin's HTTP requests with. Taken on 2026-11-04 except for the unstable section, trimmed to a few releases and platforms. The markup and the checksums are go.dev's own.

| File | From | Holds |
| --- | --- | --- |
| `dl.json` | `https://go.dev/dl/?mode=json` | the two current releases, `go1.27.3` and `go1.26.10` |
| `dl.html` | `https://go.dev/dl/` | the Linux amd64 archive of `go1.28rc1` from the unstable section (2026-12-26), then `div#archive` with `go1.27.2`, `go1.24.0` and `go1.20` |

Each of the older releases keeps its source archive and the archives and installers for the Linux, Windows and macOS platforms the tests use.

To add a release, copy its `div.toggle` out of the page, keep the markup as it is (the plugin reads version IDs on `div.toggle` and the cells of `table.downloadtable`), and cut the rows down. To refresh the files, take the two addresses again and check that the digests the tests name still match.
