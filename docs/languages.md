# The languages of the cards

A card is only as good as its results, so a language is added when its code can be run. This page says how each one is run, what went wrong first, and what is new in the packages the cards are about. "Measured" means: run here. Everything else is from the page or the NEWS file that is named.

| Subject | Where it runs | How | Time |
|---|---|---|---|
| Tidyverse, ggplot2, Tidymodels | here and on `ubuntu-24.04` | the R of `cards/r-lock.txt` (R 4.6.2, 205 packages, exact files from conda-forge), installed by `cards/r.sh` | 10 s to install, all 14 packs in 35 s |
| SQL | the same | DuckDB 2.0.1 inside that R (`DBI`, one thread) | under 5 s |
| DAX | `windows-latest` only | the engine inside Power BI Desktop, `.github/workflows/dax.yml` | about 5 min, nearly all of it to install; a query takes 0.01 to 0.05 s |
| Power Query M | `windows-latest`, only tried on 2026-12-24 | NuGet `Microsoft.PowerQuery.SdkTools` 2.160.2 (142 MB), `PQTest.exe run-test -q card.query.pq -p` | 2.3 to 3.7 s a query, job 31 s |

## What went wrong first

- **DAX**: `msmdsrv.exe` (the engine) does not start alone, `offgem.dll` cannot be loaded. Starting `C:\Program Files\Microsoft Power BI Desktop\bin\PBIDesktop.exe` starts it in about 6 s. Its port is in the file `*port.txt` (UTF-16) under `%LOCALAPPDATA%\Microsoft\Power BI Desktop\AnalysisServicesWorkspaces`. Load `Microsoft.PowerBI.AdomdClient.dll` from the same `bin` folder, connect to `localhost:<port>`, and send a `createOrReplace` command (JSON, compatibility level 1600, no `compatibilityMode`) with tables made by `DATATABLE(...)`, then a `refresh` of type `full`. After that `EVALUATE ...` works. The files of a run cannot be fetched from a cloud session (their host is blocked), so the results come back as text in the log.
- **ggplot2**: a text is measured with the fonts of the machine, so pictures differ from one to the next. `svglite` with the two Ubuntu fonts that come with the R environment gives the same file on every machine; `tests/cards_test.sh` compares every byte, also on GitHub. A picture of 328 by 190 with texts of 15 px is about 3 KB after `cards/svg.R`; it is stored once in the pack.
- **tidymodels**: a value is often no table, and `summary()` of it is long. The app says what it is in words, and `look` in a card shows what is inside.
- **SQL**: without `ORDER BY` the rows come in any order, and with several threads it changed from run to run. One thread, and a card names the columns to sort by.
- **M**: no connector and no extension file is needed. The query makes its own table with `#table(type table [...], {...})`; the result is in `Output` of the JSON that PQTest prints.

## What is new, and what surprised (for the next cards)

**dplyr 1.2, tidyr 1.3, purrr 1.2** (NEWS): `filter_out()`, `when_any()` and `when_all()`, `replace_when()`, `recode_values()`, `replace_values()`, `case_when(.unmatched = "error")`; `.by` and `reframe()` are stable; more than one row in `summarise()` is an error. `map_chr()` no longer turns numbers into text; `in_parallel()`.

**DuckDB 2.0** (measured): the default frame is the whole partition without `ORDER BY` and `RANGE … CURRENT ROW` with it, ties included. `EXCLUDE` needs a frame that is written out. `first_value(x ORDER BY y) OVER w`, `lag(x IGNORE NULLS)`, `count(DISTINCT x) OVER (ORDER BY t)`, `FILTER`, `WINDOW w` with `OVER (w ORDER BY …)` (a second `ORDER BY` is refused), `RANGE 2 PRECEDING` on a date. `fill(x) OVER (ORDER BY t)` draws a straight line between two values and goes on after the last one. `NULL` ranks last. `QUALIFY` may use a name from `SELECT`. The result has an order only after a final `ORDER BY`.

**ggplot2 4.0** (2025-09-11, NEWS): `theme(geom = element_geom(ink, paper, accent))`, `from_theme()`, `theme_*(ink, paper, accent)`, `theme(palette.colour.discrete = )`, `scale_*(palette = )`, `labs(dictionary = )`, a label attribute of a column as its label, functions as titles, `facet_wrap(dir = "tl", space = "free_x")`, `layer(layout = )`, `coord_cartesian(reverse = , ratio = )`, `stat_manual()`, `stat_connect()`, `nudge_x` and `nudge_y` as aesthetics, `position_dodge(order, reverse)`, parts of a boxplot or violin with their own style, `geom_errorbar(orientation = "y")` for `geom_errorbarh()`, `theme_sub_*()`, `margin_part()`, `coord_transform()` for `coord_trans()`, `get_`, `set_`, `update_` and `replace_theme()`, `get_layer_data()`, `get_panel_scales()`, violin quantiles from the data, `panel.widths`; since 4.0.3 `geom_boxplot(quantile.type = )`.
**3.5**: `legend.position = "inside"` with `legend.position.inside`, a guide's own `position` and `theme`, `guide_legend()` draws a key only for values that the layer has (`show.legend = TRUE` for the old way), `transform = ` for `trans = `, `I()` ignored by the scales, `coord_radial()`, `coord_flip()` superseded, `guide_axis(minor.ticks = , cap = )`, `guide_axis_stack()`, `guide_axis_logticks()`, `geom_boxplot(outliers = , staplewidth = )`, `facet_*(axes = , axis.labels = )`.
Measured: a fixed colour in a layer cancels `aes(colour)` and with it the grouping. A palette in the theme does not read names. `layout = 2` keeps the layer out of all other panels, its rows are still divided. The old `legend.position = c(0.2, 0.8)` still works in 4.0.5 without a warning.

**tidymodels** (NEWS of recipes 1.4.0, parsnip 1.7.0, yardstick 1.5.0, rsample 1.3.2, workflows 1.3.0, tune 2.1.0): `bake(stop_at = )` (a step's number or id, not with `new_data = NULL`); `rolling_origin()` superseded by `sliding_window()`, `sliding_index()` and `sliding_period()`; `validation_split()` warns, use `initial_validation_split()`; `vfold_cv()` refuses a hidden leave-one-out; `logistic_reg()` refuses more than two levels, `ordinal_reg()` is new; engine `xgboost3`; the option `yardstick.event_first` is an error; new metrics such as `mse()`, `gini_coef()`, `fall_out()`, `miss_rate()`, `markedness()`; `add_tailor()` for what happens after the model; `.config` looks like `pre0_mod3_post4`; `foreach` is no longer supported, `future` or `mirai` are.
Measured: `strata` mixes a class under `pool = 0.1` into the others without a word (0 to 2 of 4 ill people in the test over 8 seeds); `pool = 0.05` keeps it apart (always 1) and warns. `step_naomit()` has `skip = TRUE`. `step_novel()` predicts the first level for a shop never seen, `step_other()` puts it into "other". A workflow with `lm` takes factors without `step_dummy()`. `extract_fit_parsnip() |> predict()` skips the recipe without a word. glm describes the second level, yardstick looks at the first. `initial_time_split()` takes the last quarter of the rows as they stand.

**DAX, CALCULATE** ([learn.microsoft.com](https://learn.microsoft.com/dax/calculate-function-dax)): filters are true/false expressions, tables or modifiers (`REMOVEFILTERS`, `ALL`, `ALLEXCEPT`, `ALLNOBLANKROW`, `KEEPFILTERS`, `USERELATIONSHIP`, `CROSSFILTER`). A true/false filter uses the columns of one table and no measure. A filter on a column that has one already replaces it. Without filters `CALCULATE` turns the row into a filter; a measure does that by itself. Measured: a filter in the same `CALCULATETABLE` as `ALL` is not taken away by it, so to imitate a row of a report its filter has to stand in an outer one. A column sorted by another one is grouped by both, so `ALL` on the name alone leaves the filter on the number ([sqlbi.com](https://www.sqlbi.com/articles/side-effects-in-dax-of-the-sort-by-column-setting/)).

**DAX, two fact tables of different level** ([Microsoft's guidance](https://learn.microsoft.com/power-bi/guidance/relationships-many-to-many)): facts are not joined to each other but through shared tables. A monthly budget stands on the first day of the month, 1 to \* from the dates. Where the budget is by category and the dimension by item: \* to \*, from the dimension to the budget, one direction. Below its own level it is hidden (`ISINSCOPE`, `HASONEVALUE`) or shared out. `TREATAS` when no relationship is possible. A 1 to \* relationship has a blank row on its 1 side for what does not match; a \* to \* one has none ([relationships](https://learn.microsoft.com/power-bi/transform-model/desktop-relationships-understand)).

## Same idea, other result (measured)

- A row whose city is missing: dplyr's `filter(city != "Rome")` drops it, M's `Table.SelectRows(t, each [city] <> "Rome")` keeps it.
- An average over a missing value: R gives `NA`, DAX's `AVERAGE` leaves it out.
- `NA + 1` is `NA` in R; `BLANK() + 1` is 1 in DAX.

## Where the topics come from

The topics with a circle for each card, which fills when the card is known, follow the chapters of the course [GAMs in R](https://github.com/noamross/gams-in-r-course) by Noam Ross, built on Ines Montani's course framework. Only the idea was taken, no code and no text.
