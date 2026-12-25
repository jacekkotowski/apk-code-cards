# Runs every card's code for real and writes the pack the app reads.
#   Rscript cards/run.R <folder of cards> <pack.json> [keep]
# A card is refused (exit 1, every reason printed) if its code fails or warns, two choices are the same,
# or it does not fit a phone. With "keep" the good cards are still written when others are refused (exit 1 only if none is good). The card format is described in cards/FORMAT.md.
`%||%` <- function(a, b) if (is.null(a)) b else a
suppressPackageStartupMessages({ library(dplyr); library(tidyr); library(stringr); library(jsonlite) })
MAX_LINE <- 34; MAX_ROWS <- 10; MAX_COLS <- 5; MAX_WIDTH <- 40; MAX_SCREEN <- 12  # the last: rows of data and lines of code on one screen
args <- commandArgs(TRUE); dir <- args[1]; out <- args[2]; keep <- identical(args[3], "keep")
problems <- character()
bad <- function(id, ...) problems <<- c(problems, paste0(id, ": ", ...))

fmt <- function(x) {
  if (is.numeric(x)) ifelse(is.na(x), "NA", format(round(x, 2), trim = TRUE, drop0trailing = TRUE, scientific = FALSE, nsmall = 0))
  else ifelse(is.na(x), "NA", as.character(x))
}
fmt1 <- function(x) vapply(x, fmt, "")            # each number on its own, so 10 is not written 10.00
table_of <- function(d) {
  g <- if (is_grouped_df(d)) group_vars(d) else character()
  d <- ungroup(d)
  list(cols = as.list(names(d)),
       rows = lapply(seq_len(nrow(d)), function(i) as.list(unname(vapply(d, function(col) fmt(col[[i]]), "")))),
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
  data <- lapply(tables, function(n) c(list(name = n), table_of(get(n, env))))
  for (d in data) fits(id, paste0("table ", d$name), d)
  tall <- sum(vapply(data, function(d) length(d$rows), 0)) + length(code)
  if (tall > MAX_SCREEN) bad(id, "the rows of data and the lines of code are ", tall, " together, at most ", MAX_SCREEN, ", so that both fit one screen")
  value <- try_run(id, "code", setup, code); if (is.null(value)) return(NULL)
  if (!is.data.frame(value)) { bad(id, "the code must give a table"); return(NULL) }
  # The table after every line that ends a step of the pipeline.
  steps <- list()
  for (k in seq_along(code)) {
    if (k < length(code) && !grepl("\\|>\\s*$", code[k])) next
    part <- code[seq_len(k)]; part[k] <- sub("\\s*\\|>\\s*$", "", part[k])
    if (inherits(try(parse(text = part), silent = TRUE), "try-error")) next
    t <- table_of(run(setup, part)); fits(id, paste0("the table after line ", k), t)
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
  list(id = id, topic = c0$topic, title = c0$title, data = data, code = as.list(code), ask = c0$ask,
       right = right, why = c0$why, wrong = wrong, steps = steps, whatif = whatif)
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
