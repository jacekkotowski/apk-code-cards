# Running other languages for real

Cards are only as good as their results, so a language can be added when its code can be run. All four below ran on GitHub's free machines on 2026-12-24 (a trial, not part of the app yet).

| Language | Machine | How | Time |
|---|---|---|---|
| DuckDB SQL | `ubuntu-24.04` | `pip install duckdb` (2.0.1), `duckdb.sql("...")` | seconds |
| tidymodels | `ubuntu-24.04` | apt `r-base-core r-recommended r-cran-dplyr r-cran-tidyr r-cran-stringr`, then `install.packages()` for parsnip 1.7.0, recipes 1.4.0, rsample, yardstick 1.5.0, workflows 1.3.0 | 39 s to install, job 78 s |
| Power Query M | `windows-latest` | NuGet `Microsoft.PowerQuery.SdkTools` 2.160.2 (142 MB), `PQTest.exe run-test -q card.query.pq -p` | 2.3 to 3.7 s a query, job 31 s |
| DAX | `windows-latest` | `choco install powerbi`, the engine inside Power BI Desktop | 5 min to install, then 0.01 to 0.05 s a query |

## What went wrong first

- **tidymodels**: without apt's `r-recommended`, Matrix and MASS are missing. Ready-made packages come from `https://packagemanager.posit.co/cran/__linux__/noble/latest`, but only when R's `HTTPUserAgent` option names the R version and system; otherwise everything is compiled.
- **M**: no connector and no extension file is needed. The query makes its own table with `#table(type table [...], {...})`; the result is in `Output` of the JSON that PQTest prints.
- **DAX**: `msmdsrv.exe` (the engine) does not start alone, `offgem.dll` cannot be loaded. Starting `C:\Program Files\Microsoft Power BI Desktop\bin\PBIDesktop.exe` starts it in about 6 s. Its port is in the file `*port.txt` (UTF-16) under `%LOCALAPPDATA%\Microsoft\Power BI Desktop\AnalysisServicesWorkspaces`. Load `Microsoft.PowerBI.AdomdClient.dll` from the same `bin` folder, connect to `localhost:<port>`, and send a `createOrReplace` command (JSON, compatibility level 1600, no `compatibilityMode`) with tables made by `DATATABLE(...)`, then a `refresh` of type `full`. After that `EVALUATE ...` works.

## Same idea, other result (measured)

- A row whose city is missing: dplyr's `filter(city != "Rome")` drops it, M's `Table.SelectRows(t, each [city] <> "Rome")` keeps it.
- An average over a missing value: R gives `NA`, DAX's `AVERAGE` leaves it out.
- `NA + 1` is `NA` in R; `BLANK() + 1` is 1 in DAX.
