# The card format

One card is one file, `cards/<pack>/<id>.json`. `Rscript cards/run.R cards/<pack> app/assets/packs/<pack>.json` runs it and writes what the app shows. **Results are never typed by hand**: the right answer, the wrong choices and every table come from running the code.

| Field | What |
|---|---|
| `id` | Permanent: progress is kept under it. Never reuse or renumber one. The same as the file's name, like `tv-011`. |
| `topic`, `title` | The function or idea; a few words that do not give the answer away |
| `setup` | R lines that make the tables, small and invented (never real or work data); one table may cover several lines |
| `code` | The code to read: one pipeline that gives a table, one step a line, `\|>` at the line's end |
| `ask` | One question with one short answer |
| `answer` | R code that takes the answer from the result, which is called `out`: `nrow(out)`, `out$total[1]` |
| `why` | Why the answer is right, one or two sentences |
| `notes` | Optional: the number of a line -> one sentence on the table after it |
| `wrong` | At least two. Each is `code` that a real misunderstanding would give, and `why`: what the reader mixed up |
| `whatif` | At least one: `label`, `code` that gives a table, `say` |

Refused by `run.R`: code that fails or warns, two equal choices, a line over 34 characters, a table over 10 rows, 5 columns or 40 characters, the same code as another card in the pack.
