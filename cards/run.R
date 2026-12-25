# Runs every card's code for real and writes the pack the app reads.
#   Rscript cards/run.R <folder of cards> <pack.json> [keep]
# A card is refused (exit 1, every reason printed) if its code fails or warns, two choices are the same,
# or it does not fit a phone. With "keep" the good cards are still written when others are refused (exit 1 only if none is good). The card format is described in cards/FORMAT.md.
`%||%` <- function(a, b) if (is.null(a)) b else a
invisible(Sys.setlocale("LC_ALL", "C.UTF-8"))  # the same order of texts and the same signs on every machine
suppressPackageStartupMessages(for (p in c("dplyr", "tidyr", "stringr", "forcats", "purrr", "slider", "jsonlite")) library(p, character.only = TRUE))
MAX_LINE <- 34; MAX_ROWS <- 10; MAX_COLS <- 5; MAX_WIDTH <- 40; MAX_SCREEN <- 12  # the last: rows of data and lines of code on one screen
MAX_GOAL <- 50; MAX_CHOICE <- 4; MAX_WRITE <- 37; MAX_BUILD <- 16  # "Write it": characters of the goal, lines to choose from, characters of a line; the last: rows of the goal, lines of code and lines to choose from on one screen
args <- commandArgs(TRUE); dir <- args[1]; out <- args[2]; keep <- identical(args[3], "keep")
problems <- character()
bad <- function(id, ...) problems <<- unique(c(problems, paste0(id, ": ", gsub("\\s*\n\\s*", " ", paste0(...)))))  # one line for each reason

fmt <- function(x) {
  if (is.numeric(x)) ifelse(is.nan(x), "NaN", ifelse(is.na(x), "NA", format(round(x, 2), trim = TRUE, drop0trailing = TRUE, scientific = FALSE, nsmall = 0)))
  else ifelse(is.na(x), "NA", as.character(x))
}
# One cell. In a list-column the reader has to see the values, so a short one is written out, [10, 20], and a table or a model by its kind, <tibble [3 x 2]>.
cell <- function(col, i) {
  x <- col[[i]]; if (!is.list(col)) return(fmt(x))
  if (is.null(x)) "NULL" else if (is.data.frame(x) || is.object(x) && !is.factor(x) || length(x) > 4) paste0("<", pillar::obj_sum(x), ">") else {
    v <- vapply(seq_along(x), function(j) if (is.list(x)) cell(x, j) else fmt(x[[j]]), ""); n <- names(x); paste0("[", paste0(if (length(n)) paste0(n, ": "), v, collapse = ", "), "]")
  }
}
table_of <- function(d) {
  g <- if (is_grouped_df(d)) group_vars(d) else character()
  d <- ungroup(d)
  list(cols = as.list(names(d)),
       rows = lapply(seq_len(nrow(d)), function(i) as.list(unname(vapply(d, cell, "", i)))),
       num = as.list(unname(vapply(d, is.numeric, NA))), groups = as.list(g))
}
too_big <- function(t) {                          # the reasons why a table does not fit a phone
  w <- sum(vapply(seq_along(t$cols), function(j) max(nchar(c(t$cols[[j]], vapply(t$rows, function(r) r[[j]], "")))), 0))
  c(if (length(t$rows) > MAX_ROWS) paste0(" has ", length(t$rows), " rows, at most ", MAX_ROWS),
    if (length(t$cols) > MAX_COLS) paste0(" has ", length(t$cols), " columns, at most ", MAX_COLS),
    if (w > MAX_WIDTH) paste0(" is too wide for a phone (", w, " characters, at most ", MAX_WIDTH, ")"))
}
fits <- function(id, what, t) for (r in too_big(t)) bad(id, what, r)
# Runs code lines in a fresh copy of the card's data. A warning counts as a failure: the reader would see it too.
run <- function(setup, lines) {
  env <- new.env(parent = globalenv())
  old <- options(warn = 2, dplyr.summarise.inform = FALSE); on.exit(options(old))
  for (e in parse(text = setup)) eval(e, env)      # a table may be written over several lines
  if (is.null(lines)) return(env)
  e <- parse(text = lines)
  if (length(e) != 1) stop("the code must be one expression (one pipeline), not ", length(e))
  eval(e[[1]], env)
}
try_run <- function(id, what, setup, lines) tryCatch(run(setup, lines), error = function(e) { bad(id, what, " failed: ", conditionMessage(e)); NULL })
answer <- function(id, what, value, expr) tryCatch({
  v <- eval(parse(text = expr), list(out = value), globalenv())
  if (length(v) != 1) stop("the answer must be one value, got ", length(v))
  unname(fmt(v))
}, error = function(e) { bad(id, what, ": ", conditionMessage(e)); NULL })
wide <- function(id, what, lines) for (l in lines) if (nchar(l) > MAX_LINE) bad(id, what, " line is ", nchar(l), " characters, at most ", MAX_LINE, ": ", l)

# The lines from..to of the code in pieces, named by the number of the line where each ends. A piece ends with `sep` and is whole R code in itself.
pieces <- function(code, from, to, sep, wrap = identity) {
  out <- list(); a <- from
  for (k in from:to) {
    p <- code[a:k]; p[length(p)] <- sub(paste0("\\s*", sep, "\\s*$"), "", p[length(p)])
    if (k < to && p[length(p)] == code[k] || inherits(try(parse(text = wrap(p)), silent = TRUE), "try-error")) next
    out[[as.character(k)]] <- sub(paste0("^ {", nchar(sub("\\S.*", "", p[1])), "}"), "", p); a <- k + 1
  }
  out
}
steps_of <- function(code) pieces(code, 1, length(code), "\\|>")
# And back: lines of code for some pieces, each with its indent, `sep` after each and `end` after the last.
join <- function(p, indent = "  ", sep = " |>", end = "") unlist(lapply(seq_along(p), function(i) {
  l <- paste0(if (i > 1 || indent != "  ") indent, p[[i]]); l[length(l)] <- paste0(l[length(l)], if (i < length(p)) sep else end); l
}))
# R's reason to stop in a few words: plain English for the ones that are known, else R's own first line.
plain <- function(m) {
  has <- function(pattern) regmatches(m, regexec(pattern, m))[[1]][2]
  if (!is.na(x <- has("object '([^']+)' not found")) || !is.na(x <- has("[Cc]olumn `([^`]+)` (is not found|doesn't exist)"))) return(paste("there is no column", x))
  if (!is.na(x <- has('formal argument "([^"]+)" matched by multiple'))) return(paste(x, "is given twice"))
  if (!is.na(x <- has('Names must be unique[^"]*"([^"]+)"'))) return(paste("two columns would be called", x))
  if (grepl("`...` can't be empty", m, fixed = TRUE)) return("there is no condition")
  if (grepl("Can't convert .* <character> to match type of .* <factor", m)) return("a factor does not take a text that is none of its levels")
  s <- sub("\\.?\\s*$", "", strsplit(m, "\n")[[1]][1]); paste0(tolower(substr(s, 1, 1)), substring(s, 2))
}
# "Write it": the app shows the goal's table and offers the lines of its code among wrong ones. Every line that can be tapped is run here,
# at every place where it can be tapped. A line is right when the goal can still be reached with as many lines as the goal's code has.
# The lines are the steps after the table, or with `lines` = [from, to] the arguments on these lines; then the rest of the code is given.
write_of <- function(id, w, setup, code) {
  what <- "write it"; no <- function(...) { bad(id, what, ": ", ...); NULL }
  if (!nzchar(w$goal %||% "") || !nzchar(w$why %||% "")) return(no("needs a goal and a why"))
  if (nchar(w$goal) > MAX_GOAL) no("the goal is ", nchar(w$goal), " characters, at most ", MAX_GOAL)
  code <- unlist(w$code %||% code); value <- try_run(id, what, setup, code); if (is.null(value)) return(NULL)
  if (!is.data.frame(value)) return(no("the code must give a table"))
  goal <- table_of(value); goal$groups <- list(); fits(id, "the goal's table", goal); steps <- steps_of(code)
  if (is.null(w$lines)) {
    if (length(steps) < 2) return(no("the code needs a step after the table"))
    right <- steps[-1]; from <- as.integer(names(steps)[1]) + 1; to <- length(code); indent <- "  "; sep <- " |>"
  } else {
    from <- w$lines[[1]]; to <- w$lines[[2]]; sep <- ","; indent <- sub("\\S.*", "", code[from])
    right <- if (from > 1 && to < length(code) && from <= to) pieces(code, from, to, sep, function(p) c("f(", p, ")"))
    if (!length(right) || names(right)[length(right)] != to) return(no("the lines ", from, " to ", to, " are not whole arguments"))
  }
  first <- code[seq_len(from - 1)]; last <- code[seq_along(code) > to]; end <- if (to < length(code) && grepl(",\\s*$", code[to])) sep else ""
  begin <- join(steps[as.integer(names(steps)) < from])                       # the steps that are whole before any line is chosen
  wrong <- lapply(w$wrong, function(x) unlist(x$code)); lines <- unname(c(right, wrong)); all <- seq_along(lines); texts <- vapply(lines, paste, "", collapse = " ")
  if (!length(wrong)) return(no("needs at least one wrong line"))
  if (!all(vapply(w$wrong, function(x) nzchar(x$why %||% ""), NA))) no("every wrong line needs a why")
  if (length(e <- setdiff(names(w$early), names(right)))) no("early names line ", paste(e, collapse = ", "), ", where no line to choose ends")
  if (length(lines) > MAX_CHOICE) no("has ", length(lines), " lines to choose from, at most ", MAX_CHOICE)
  tall <- length(goal$rows) + length(code) + length(unlist(lines))
  if (tall > MAX_BUILD) no("the rows of the goal, the lines of code and the lines to choose from are ", tall, " together, at most ", MAX_BUILD, ", so that they fit one screen")
  if (anyDuplicated(texts)) return(no("the same line twice: ", texts[duplicated(texts)][1]))
  code_with <- function(k) if (length(k)) c(first, unlist(lapply(join(lines[k], "", sep, end), function(l) paste0(indent, l))), last) else begin
  same <- function(t) identical(t$cols, goal$cols) && identical(t$rows, goal$rows)
  # What the code with these lines gives: a table, or the reason why R stops, short and in plain words where they are known.
  known <- list()
  gives <- function(k) {
    n <- paste0("k", paste(k, collapse = " ")); if (!is.null(known[[n]])) return(known[[n]])
    known[[n]] <<- tryCatch({ v <- run(setup, code_with(k)); if (is.data.frame(v)) table_of(v) else stop("the result is not a table") }, error = function(e) {
      while (!is.null(e$parent)) e <- e$parent                                # dplyr wraps the reason in its own
      m <- conditionMessage(e); if (grepl("converted from warning", m)) no("the line ", texts[k[length(k)]], " gives a warning: ", m)
      list(stop = plain(m))
    })
    known[[n]]
  }
  if (same(gives(integer()))) return(no("the goal is the table itself, nothing is left to write"))
  ways <- list()
  walk <- function(k) for (i in setdiff(all, k)) { j <- c(k, i); t <- gives(j); if (same(t)) ways <<- c(ways, list(j)) else if (is.null(t$stop) && length(j) < length(right)) walk(j) }
  walk(integer())
  if (!any(vapply(ways, identical, NA, seq_along(right)))) return(no("the lines cannot be tapped in their own order, because the code stops before the last of them"))
  begins <- function(k) any(vapply(ways, function(j) length(k) <= length(j) && identical(j[seq_along(k)], as.integer(k)), NA))
  tries <- list()
  offer <- function(k) for (i in setdiff(all, k)) {
    j <- c(k, i); t <- gives(j); ok <- begins(j); done <- ok && same(t); l <- code_with(j)
    if ((n <- max(nchar(l), if (ok && !done) nchar(join(c(lines[i], ""), "", sep)) + nchar(indent))) > MAX_WRITE) no("the line ", texts[i], " is ", n, " characters in the code, at most ", MAX_WRITE)
    if (is.null(t$stop)) fits(id, paste0(what, ": the table after ", texts[i]), t) else if (nchar(t$stop) > 80) no("the line ", texts[i], " stops with a message that is too long to show: ", t$stop)
    tries <<- c(tries, list(c(list(built = as.list(k - 1L), line = i - 1L, ok = ok, done = done), t)))
    if (ok && !done) offer(j)
  }
  offer(integer())
  whys <- c(lapply(names(right), function(n) w$early[[n]] %||% ""), lapply(w$wrong, `[[`, "why"))
  for (i in all) {
    ok <- vapply(Filter(function(t) t$line == i - 1, tries), `[[`, NA, "ok")
    if (i > length(right) && all(ok)) no("the line ", texts[i], " leads to the goal wherever it is tapped, so it is not wrong")
    if (i <= length(right) && !all(ok) && !nzchar(whys[[i]])) no("the line ", texts[i], " can be tapped too early, so early needs a sentence for line ", names(right)[i])
  }
  list(goal = w$goal, why = w$why, first = as.list(first), last = as.list(last), indent = indent, sep = sep, end = end, steps = length(right), result = goal,
       lines = Map(function(l, y) list(code = as.list(l), why = y), lines, whys, USE.NAMES = FALSE), tries = tries)
}

build <- function(file) {
  c0 <- tryCatch(fromJSON(file, simplifyVector = FALSE), error = function(e) { bad(basename(file), "is not valid JSON"); NULL })
  if (is.null(c0)) return(NULL)
  id <- sub("\\.json$", "", basename(file))
  if (!identical(c0$id, id)) { bad(id, "the id inside the file is not the file's name"); return(NULL) }
  if (!grepl("^[a-z]+-[0-9]{3}$", id)) bad(id, "an id is letters, a dash and three digits")
  need <- c("topic", "title", "setup", "code", "ask", "answer", "why", "wrong", "whatif")
  miss <- need[!need %in% names(c0)]
  if (length(miss)) { bad(id, "missing: ", paste(miss, collapse = ", ")); return(NULL) }
  setup <- unlist(c0$setup); code <- unlist(c0$code)
  wide(id, "code", code)
  env <- try_run(id, "setup", setup, NULL); if (is.null(env)) return(NULL)
  place <- function(n) { p <- regexpr(paste0("\\b", n, "\\b"), paste(code, collapse = "\n")); if (p < 0) Inf else p }
  tables <- ls(env); tables <- tables[order(vapply(tables, place, 0))]   # in the order the code names them: the left table of a join on the left
  other <- Filter(function(n) !is.data.frame(get(n, env)), tables)
  if (length(other)) { bad(id, "the setup makes ", paste(other, collapse = ", "), ", which is no table"); return(NULL) }
  data <- lapply(tables, function(n) c(list(name = n), table_of(get(n, env))))
  for (d in data) fits(id, paste0("table ", d$name), d)
  tall <- sum(vapply(data, function(d) length(d$rows), 0)) + length(code)
  if (tall > MAX_SCREEN) bad(id, "the rows of data and the lines of code are ", tall, " together, at most ", MAX_SCREEN, ", so that both fit one screen")
  value <- try_run(id, "code", setup, code); if (is.null(value)) return(NULL)
  if (!is.data.frame(value)) { bad(id, "the code must give a table"); return(NULL) }
  # The table after every line that ends a step of the pipeline.
  steps <- list(); cut <- steps_of(code)
  for (i in seq_along(cut)) {
    k <- as.integer(names(cut)[i]); t <- table_of(run(setup, join(cut[seq_len(i)]))); fits(id, paste0("the table after line ", k), t)
    steps <- c(steps, list(c(list(line = k, note = c0$notes[[as.character(k)]] %||% ""), t)))
  }
  right <- answer(id, "answer", value, c0$answer)
  wrong <- lapply(seq_along(c0$wrong), function(i) {
    w <- c0$wrong[[i]]; what <- paste("wrong choice", i); wl <- unlist(w$code)
    wide(id, what, wl)
    v <- try_run(id, what, setup, wl); if (is.null(v)) return(NULL)
    if (!nzchar(w$why %||% "")) bad(id, what, " has no why")
    t <- if (is.data.frame(v)) table_of(v)          # shown beside the reason when it fits a phone
    c(list(text = answer(id, what, v, w$answer %||% c0$answer), code = as.list(wl), why = w$why), if (!is.null(t) && !length(too_big(t))) t)
  })
  texts <- c(right, unlist(lapply(wrong, `[[`, "text")))
  if (length(wrong) < 2) bad(id, "needs at least two wrong choices")
  if (anyDuplicated(texts)) bad(id, "two choices are the same: ", paste(texts, collapse = " | "))
  whatif <- lapply(seq_along(c0$whatif), function(i) {
    w <- c0$whatif[[i]]; what <- paste("what if", i); wl <- unlist(w$code)
    wide(id, what, wl)
    v <- try_run(id, what, setup, wl); if (is.null(v)) return(NULL)
    if (!is.data.frame(v)) { bad(id, what, " must give a table"); return(NULL) }
    t <- table_of(v); fits(id, what, t)
    c(list(label = w$label, code = as.list(wl), say = w$say), t)
  })
  if (length(whatif) < 1) bad(id, "needs at least one what if")
  c(list(id = id, topic = c0$topic, title = c0$title, data = data, code = as.list(code), ask = c0$ask,
         right = right, why = c0$why, wrong = wrong, steps = steps, whatif = whatif),
    if (!is.null(c0$write)) list(write = write_of(id, c0$write, setup, code)))
}

files <- sort(setdiff(list.files(dir, "\\.json$", full.names = TRUE), file.path(dir, "pack.json")))
if (!length(files)) { cat("No cards in", dir, "\n"); quit(status = 1) }
pack <- fromJSON(file.path(dir, "pack.json"), simplifyVector = FALSE)
cards <- lapply(files, build)
seen <- vapply(cards, function(c) if (is.null(c)) NA_character_ else paste(unlist(c$code), collapse = "\n"), "")
dup <- which(duplicated(seen) & !is.na(seen))
for (i in dup) bad(cards[[i]]$id, "has the same code as another card")
if (length(problems)) {
  cat("REFUSED\n", paste0("  ", problems, "\n"), sep = "")
  ids <- sub("\\.json$", "", basename(files))
  good <- !vapply(cards, is.null, NA) & !vapply(ids, function(i) any(startsWith(problems, paste0(i, ": ")) | startsWith(problems, paste0(i, ".json: "))), NA)
  if (!keep || !any(good)) quit(status = 1)
  cards <- unname(cards[good])
}
write(toJSON(list(format = 1, id = pack$id, lang = pack$lang, title = pack$title, cards = cards), auto_unbox = TRUE, pretty = TRUE), out)
cat(length(cards), "cards ran and were written to", out, "\n")
