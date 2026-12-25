# The card format

One card is one file, `cards/<pack>/<id>.json`. `Rscript cards/run.R cards/<pack> feed/<pack>.json` runs it and writes what the app shows. **Results are never typed by hand**: the right answer, the wrong choices and every table come from running the code. dplyr, tidyr, stringr, forcats, purrr and slider are loaded, in the versions of `cards/r-lock.txt` (`PATH=$(bash cards/r.sh ~/r):$PATH` installs exactly that R in some seconds).

| Field | What |
|---|---|
| `id` | Permanent: progress is kept under it. Never reuse or renumber one. The same as the file's name, like `tv-011`. |
| `topic`, `title` | The function or idea; a short name for what the card teaches, shown after the answer and in Look up |
| `setup` | R lines that make the tables, small and invented (never real or work data); one table may cover several lines. A cell of a list-column is shown as `[10, 20]`, a table in a cell as `<tibble [3 × 2]>` |
| `code` | The code to read: one pipeline that gives a table, one step a line, `\|>` at the line's end |
| `ask` | One question with one short answer |
| `answer` | R code that takes the answer from the result, which is called `out`: `nrow(out)`, `out$total[1]` |
| `why` | Why the answer is right, one or two sentences |
| `notes` | Optional: the number of a line -> one sentence on the table after it |
| `wrong` | At least two. Each is `code` that a real misunderstanding would give, and `why`: what that code does instead. People who did not pick it can read it too, so not "you picked". The app shows its table too, when that fits a phone |
| `whatif` | At least one: `label`, `code` that gives a table, `say` |
| `write` | Optional: the goal for "Write it", see below. A card without it is only read |

Refused by `run.R`: code that fails or warns, a setup that makes something else than tables, two equal choices, a line over 34 characters, a table over 10 rows, 5 columns or 40 characters, rows of data and lines of code over 12 together (they must fit one screen), the same code as another card in the pack.

## Write it

The app shows the goal and its table, and the reader builds the code by tapping its lines among wrong ones. `run.R` runs every line at every place where it can be tapped, so the app can answer each tap with the table it gives. A line is right when the goal can still be reached with as many lines as the goal's code has: another right order is accepted without being named.

| Field of `write` | What |
|---|---|
| `goal` | What the table is, up to 50 characters, read after "Write it:", like `the total of each store` |
| `why` | Why the finished code gives it |
| `code` | Optional: the goal's code, when the card's own does not divide into good lines |
| `lines` | Optional: `[3, 5]` when the lines to tap are arguments inside one call; the code around them is given. Without it they are the steps after the table |
| `early` | The number of a line -> one sentence, shown when the right line that ends there is tapped too early. Needed for every line that can be |
| `wrong` | At least one, each with `code` and `why`: true wherever the line can be tapped, because the app adds what the table lacks ("This gives 3 rows, the goal has 2.") |

Refused by `run.R`: a goal that is the table itself, a wrong line that leads to the goal wherever it is tapped, more than 4 lines to tap, a line over 37 characters in the finished code, the rows of the goal, the lines of its code and the lines to tap over 16 together (they must fit one screen).
