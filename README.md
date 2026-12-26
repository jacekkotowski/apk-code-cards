# Code Cards

An Android app for learning to read code, and then to write it. You see a question, a small table and a short piece of code, guess the result, and then explore what really happens, line by line, and what each wrong answer's code would do. A card that was read right comes back as "Write it": you see the goal's table and build the code by tapping its lines, and every tap is answered with the table it gives. Five cards a set; every card can be looked up later by a word in its code. It works offline; the internet is used only to download new cards.

You choose what you study today, and the cards of the others stay away:

| Subject | Cards | About |
|---|---|---|
| Tidyverse | 163 | dplyr, tidyr, joins, window functions, moving windows (slider), text and patterns (stringr), factors (forcats), lists, files and many models (purrr), dates, gaps and sessions (lubridate), your own functions (`{{ }}`, `...`) |
| SQL | 45 | window functions in DuckDB: running totals, ranks and gaps; frames, shares and ties; joins that lose or double rows, `NULL`, `PIVOT`, `ASOF`, recursion |
| DAX | 24 | `CALCULATE`; two fact tables of different level, such as sales by day and a budget by month |
| ggplot2 | 28 | what is worked out before anything is drawn; what is new since 3.5 and 4.0; what a picture does to the numbers |
| Tidymodels | 168 | a study path in 17 numbered stages: splits, recipes, gaps, bins and curves, too many categories, embed, dates and time (timetk), tuning, the last model, workflow sets, faster searches (racing, annealing, Bayes) and tricks that save time, rare classes, evaluation (numbers, classes), DALEX, clusters (tidyclust) |
| Statistics | 15 | what the numbers of a model say: coefficients, odds, p-values, intervals |
| plotly | 19 | traces, colours and order; axes, labels and `ggplotly()` |
| leaflet | 23 | maps: zoom, backgrounds and layers; points, colours, legends, clusters. The land is a plain drawing, not real tiles |
| Power Query | 25 | M: `null`, types and errors; order, groups and joins (needs app 0.6) |

They are about what surprises somebody who already uses these languages. Every result shown, including the wrong choices and every wrong line, comes from running the code: in R, in DuckDB, and in the engines of Power BI and Power Query. How: [docs/languages.md](docs/languages.md).

## How it works

- `cards/<pack>/`: the cards, one JSON file each ([format](cards/FORMAT.md)). `cards/run.R` runs them, with an engine for each language (`cards/engines.R`); `bash cards/feed.sh` puts the packs in `feed/`. DAX and Power Query run only on Windows: `.github/workflows/dax.yml` and `m.yml` do it, `bash cards/dax.sh` fetches the results.
- `feed/`: the packs an installed app downloads from the main branch, checked by SHA-256 (`feed/index.json`). The packs in `app/assets/packs/` are the ones inside the app.
- `app/`: the app. A WebView page (`index.html`, `app.js`, `logic.js`) and a small Java bridge for the progress file, backup and sharing.
- Progress is kept under each card's permanent id, so new cards and versions never erase it.

## Build and test

`bash tests/run.sh` needs node, playwright, Java 21 and the R of `cards/r-lock.txt` (`PATH=$(bash cards/r.sh ~/r):$PATH`; other versions give other messages). `bash build.sh` needs `ANDROID_SDK_ROOT` (platform 36, build-tools 36.0.0) and a `signing.env` with `KS_FILE` and `KS_PASS`. No Gradle, no third-party libraries in the app.

## Copilot

`.github/workflows/cards.yml` lets GitHub Copilot write tidyverse cards. The owner opens an issue titled `Cards: <idea>`, by hand or from the app's New idea screen; Copilot writes five cards, R runs them, and cards that pass go to a branch for reading and merging. Refused cards go back to Copilot once with the reasons; a card refused twice is left out, and the issue gets the reasons. Closing and reopening the issue starts a new try.

It needs one secret, `COPILOT_TOKEN`: a fine-grained personal access token with the permission "Copilot Requests". Without it the workflow stops and says so. First real run: 2026-12-23, five cards written, two refused by R.
