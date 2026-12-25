# How each language is run. Used by run.R. An engine has
#   run(card, lines)  runs lines of code on fresh copies of the card's tables and gives a value; it stops when the code stops or warns
#   show(value)       what the app draws for a value that is no table: list(svg = a picture, says = a warning) or list(words = a few words)
#   whole(lines)      are these lines whole code?       args(lines)  the same lines as they would stand in a call
#   sep, arg          what ends a step of the code and an argument ("" when nothing does)
#   plain(message)    the reason to stop in a few words    unfinished   what the message says when only something at the end is missing yet
#   na, logical       how a missing value and TRUE are written
#   slow              TRUE when the cards should be built side by side
#   format            of the pack: 1 is shown by every version of the app, 2 only since 0.5
in_words <- function(m) { s <- sub("[.!]?\\s*$", "", strsplit(m, "\n")[[1]][1]); if (grepl("^[A-Z][A-Z]", s)) s else paste0(tolower(substr(s, 1, 1)), substring(s, 2)) }
has <- function(m, pattern) regmatches(m, regexec(pattern, m))[[1]][2]
balanced <- function(p) { s <- gsub('"[^"]*"|\'[^\']*\'', "", paste(p, collapse = "\n")); n <- function(x) nchar(gsub(paste0("[^", x, "]"), "", s)); n("(") == n(")") && n("{") == n("}") }

# Without an ORDER BY a query gives its rows in any order, so a card names the columns that the tables are sorted by before they are shown.
in_order <- function(card, d) { by <- Filter(function(e) all(all.vars(e) %in% names(d)), lapply(card$order, str2lang)); arrange(d, !!!by) }

engines <- list()
engines$R <- list(
  format = 1, na = "NA", logical = as.character, sep = " |>", arg = ",",
  whole = function(p) !inherits(try(parse(text = gsub("= _\\b", "= x", p)), silent = TRUE), "try-error"), args = function(p) c("f(", p, ")"),
 
  run = function(card, lines) {
    env <- tables_of(unlist(card$setup)); e <- parse(text = lines)
    if (length(e) != 1) stop("the code must be one expression (one pipeline), not ", length(e))
    old <- options(warn = 2, dplyr.summarise.inform = FALSE); on.exit(options(old)); eval(e[[1]], env)
  },
  show = function(v) stop("the result is not a table"),
  plain = function(m) {
    if (!is.na(x <- has(m, "object '([^']+)' not found")) || !is.na(x <- has(m, "[Cc]olumn `([^`]+)` (is not found|doesn't exist)"))) return(paste("there is no column", x))
    if (!is.na(x <- has(m, 'formal argument "([^"]+)" matched by multiple'))) return(paste(x, "is given twice"))
    if (!is.na(x <- has(m, 'Names must be unique[^"]*"([^"]+)"'))) return(paste("two columns would be called", x))
    if (grepl("`...` can't be empty", m, fixed = TRUE)) return("there is no condition")
    if (grepl("Can't convert .* <character> to match type of .* <factor", m)) return("a factor does not take a text that is none of its levels")
    in_words(m)
  })

# ggplot2. A result is a picture, drawn by R as it would be on a phone: 328 px wide, every text 15 px high. R writes each one as SVG, which is made
# small (svg.R) and stored once in the pack. The font of the measuring comes with R's environment, so the numbers are the same on every machine.
# A warning is no failure here: it stands under the picture, as it stands in the console, and often it is the trap itself.
engines$ggplot2 <- local({
  known <- list()
  look <- new.env(parent = globalenv())                                       # the complete themes, at the phone's size
  draw <- function(p, high) {
    f <- file.path(dirname(dirname(R.home())), "fonts"); s <- svglite::svgstring(width = 328 / 72, height = high / 72, pointsize = 12, user_fonts = list(card = list(plain = file.path(f, "Ubuntu-R.ttf"), bold = file.path(f, "Ubuntu-B.ttf"))))
    print(p); dev.off(); small_svg(as.character(s()))
  }
  list(format = 2, na = "NA", logical = as.character, sep = " +", arg = ",", whole = function(p) engines$R$whole(p), args = engines$R$args,
    plain = function(m) if (grepl("^`data` must be a <data.frame>.*mapping", gsub("\n", " ", m))) "a layer takes one aes(), the second one stands where it expects data" else engines$R$plain(m),
    unfinished = "requires the following missing aesthetics", slow = TRUE,
    start = function(dir) {
      # The width: cli breaks no line of a message then.
      options(lifecycle_verbosity = "warning", cli.width = 1000, device = function(...) grDevices::pdf(NULL))   # old code warns each time, not once in 8 hours; no Rplots.pdf
      # For the answers of the cards, read from what is drawn: where the legend stands, and what it shows for a value.
      legends <- function(p) { g <- ggplotGrob(p); b <- grep("guide-box-", g$layout$name); b <- b[!vapply(g$grobs[b], inherits, NA, "zeroGrob")]; setNames(g$grobs[b], sub("guide-box-", "", g$layout$name[b])) }
      assign("legend_at", function(p) { n <- names(legends(p)); if (length(n)) paste(n, collapse = " and ") else "nowhere" }, globalenv())
      assign("legend_shows", function(p, value) {
        g <- legends(p)[[1]]$grobs[[1]]; key <- g$grobs[grep("^key", g$layout$name)]; i <- match(value, unlist(lapply(g$grobs[grep("^label", g$layout$name)], function(l) l$children[[1]]$label)))
        if (is.na(i)) "nothing" else if (inherits(key[[i]]$children[[2]], "zeroGrob")) "only its name" else "name and colour"
      }, globalenv())
      library(ggplot2); same <- element_text(size = rel(1)); larger <- theme(axis.text = same, legend.text = same, strip.text = same)
      for (n in paste0("theme_", c("gray", "grey", "bw", "minimal", "classic", "light", "void"))) local({ f <- get(n); assign(n, function(...) f(base_size = 15, base_family = "card", ...) + larger, look) })
      set_theme(look$theme_gray())
    },
    run = function(card, lines) {
      k <- paste(c(unlist(card$setup), "\r", lines, card$high), collapse = "\n"); if (!is.null(known[[k]])) return(known[[k]])
      env <- tables_of(unlist(card$setup)); parent.env(env) <- look; e <- parse(text = lines); if (length(e) != 1) stop("the code must be one expression (one plot), not ", length(e))
      said <- character(); note <- function(w) { m <- sub("\\s*\\n.*$", "", sub(":\\s*\\n\\W* ", ": ", cli::ansi_strip(conditionMessage(w)))); if (!grepl("^`geom_smooth[()]+` using", m)) said <<- c(said, m); invokeRestart(if (inherits(w, "warning")) "muffleWarning" else "muffleMessage") }
      p <- withCallingHandlers(eval(e[[1]], env), warning = note, message = note); if (!ggplot2::is_ggplot(p)) stop("the result is no plot")
      svg <- withCallingHandlers(draw(p, card$high %||% 190), warning = note, message = note)
      attr(p, "shown") <- c(list(svg = svg), if (length(said)) list(says = said[1])); known[[k]] <<- p; p
    },
    show = function(v) attr(v, "shown"))
})

# tidymodels: R code whose steps are often no tables, but a recipe, a workflow or a split. A warning stands under the result, as with ggplot2.
engines$tidymodels <- local({
  n_of <- function(n, one) paste0(n, " ", one, if (n == 1) "" else "s")
  kind <- function(class) { k <- c(split = "a split", model_fit = "a fitted model", workflow = "a workflow", recipe = "a recipe", data.frame = "a table"); c(k[vapply(names(k), grepl, NA, class, fixed = TRUE)], "this")[[1]] }
  list(slow = TRUE, format = 2, na = "NA", logical = as.character, sep = " |>", arg = ",", whole = function(p) engines$R$whole(p), args = engines$R$args,
    run = function(card, lines) {
      env <- tables_of(unlist(card$setup)); e <- parse(text = lines); if (length(e) != 1) stop("the code must be one expression (one pipeline), not ", length(e))
      said <- NULL; v <- withCallingHandlers(eval(e[[1]], env), warning = function(w) { if (is.null(said)) said <<- sub("^! ", "", sub("\\s*\\n.*$", "", sub("(?s)^.*Caused by warning[^\\n]*\\n", "", cli::ansi_strip(conditionMessage(w)), perl = TRUE))); invokeRestart("muffleWarning") })   # dplyr puts the real one below its own
      if (!is.null(said)) attr(v, "says") <- said; v
    },
    show = function(v) list(words =
      if (inherits(v, "recipe")) if (!length(v$steps)) "a recipe without steps" else paste0("a recipe with ", n_of(length(v$steps), "step"), if (all(vapply(v$steps, `[[`, NA, "trained"))) ", trained" else ", not trained yet")
      else if (inherits(v, "workflow")) if (v$trained) "a workflow, fitted: the recipe and the model" else "a workflow, not fitted yet: the recipe and the model"
      else if (inherits(v, "model_fit")) "a fitted model"
      else if (inherits(v, "rsplit")) paste("a split:", n_of(nrow(rsample::training(v)), "row"), "to train,", n_of(nrow(rsample::testing(v)), "row"), "to test")
      else stop("the result is not a table")),
    unfinished = "At least one step has not been trained|Must select at least one item|argument \"(truth|estimate)\" is missing|for 'select' applied to an object of class .*model_fit",
    plain = function(m) {
      m <- sub("^(\u2716|\u2139|[x!*i]) ", "", cli::ansi_strip(m)); if (!is.na(x <- has(m, "required column is missing from `new_data`: ([A-Za-z_.]+)"))) return(paste("the new rows have no column", x))
      if (!is.na(x <- has(m, "no applicable method for '([^']+)'"))) return(paste0(x, "() does not take ", kind(sub("^.* of class ", "", m))))
      if (grepl("^No method for objects of class", m)) return(paste("this function does not take", kind(m)))
      sub(" a a ", " a ", engines$R$plain(m), fixed = TRUE)
    })
})

# DuckDB. The tables are made in R and copied; one thread, so that rows without an ORDER BY come in the same order each time.
engines$SQL <- local({
  open <- list()
  list(format = 2, na = "NULL", logical = function(x) tolower(as.character(x)), sep = "", arg = "", whole = balanced, args = identity,
    begin = function(first, last) c(first, last),
    run = function(card, lines) {
      k <- paste(unlist(card$setup), collapse = "\n")
      if (is.null(open[[k]])) {
        con <- DBI::dbConnect(duckdb::duckdb(shared_home = FALSE)); DBI::dbExecute(con, "SET threads = 1"); env <- tables_of(unlist(card$setup))
        for (n in ls(env)) DBI::dbWriteTable(con, n, as.data.frame(get(n, env)))
        open[[k]] <<- con
      }
      in_order(card, as_tibble(DBI::dbGetQuery(open[[k]], paste(lines, collapse = "\n"))))
    },
    show = function(v) stop("the result is not a table"),
    plain = function(m) {
      m <- sub("^[A-Za-z ]*Error: ", "", m)
      if (grepl("RANGE frames must have only one ORDER BY", m)) return("RANGE needs one ORDER BY")
      if (grepl("WHERE clause cannot contain window functions", m)) return("WHERE comes before the window functions and cannot use one")
      if (!is.na(x <- has(m, 'syntax error at or near "([^"]+)"'))) return(paste(x, "cannot stand here"))
      if (!is.na(x <- has(m, 'column "([^"]+)" must appear in the GROUP BY'))) return(paste(x, "is neither grouped nor summed up"))
      if (!is.na(x <- has(m, "No function matches the given name and argument types '([a-z_]+)[(]VARCHAR[)]'"))) return(paste0(x, "() does not take a text"))
      if (!is.na(x <- has(m, 'Referenced column "([^"]+)" not found'))) return(paste("there is no column", x))
      in_words(m)
    })
})

# DAX. Only the engine inside Power BI runs it, and that needs Windows. So every model and every query stands in results.json beside the cards, with what
# it gave; dax.ps1 fills the file on GitHub's Windows machine and checks it there again. A query without a result is added to the file and the pack refused.
# A card has `relations` (from: the table whose filter goes to the other one), `measures` that are given, and the `visual` that shows the measure:
# by = columns, show = other measures beside it, slicer = filter tables. Its code is one measure, "Name = …"; code that begins with EVALUATE is a query.
engines$DAX <- local({
  file <- NULL; box <- list(models = list(), queries = list()); at <- list(); new <- 0; used <- character()
  key <- function(m, q) paste(m, q); half <- function(x) regmatches(x, regexec("^(.*)\\[(.*)\\]$", x))[[1]][2:3]
  kind <- function(x) if (inherits(x, "Date")) "DATETIME" else if (is.character(x)) "STRING" else if (is.logical(x)) "BOOLEAN" else if (all(x == round(x), na.rm = TRUE)) "INTEGER" else "DOUBLE"
  constant <- function(x) ifelse(is.na(x), "BLANK()", if (is.character(x) || inherits(x, "Date")) paste0('"', x, '"') else toupper(as.character(x)))
  type <- c(DATETIME = "dateTime", STRING = "string", BOOLEAN = "boolean", INTEGER = "int64", DOUBLE = "double")
  a_table <- function(n, d) {
    k <- vapply(d, kind, ""); rows <- do.call(paste, c(lapply(d, constant), sep = ", "))
    list(name = n, columns = lapply(names(d), function(x) list(type = "calculatedTableColumn", name = x, dataType = type[[k[[x]]]], isNameInferred = TRUE, isDataTypeInferred = TRUE, sourceColumn = paste0("[", x, "]"))),
      partitions = list(list(name = n, mode = "import", source = list(type = "calculated", expression = paste0("DATATABLE(", paste0('"', names(d), '", ', k, collapse = ", "), ", {", paste0("{", rows, "}", collapse = ", "), "})")))))
  }
  a_relation <- function(r, i) { a <- half(r$from); b <- half(r$to); c(list(name = paste0("r", i), fromTable = b[1], fromColumn = b[2], toTable = a[1], toColumn = a[2]),
    if (isTRUE(r$many)) list(toCardinality = "many"), list(crossFilteringBehavior = if (isTRUE(r$both)) "bothDirections" else "oneDirection"), if (identical(r$active, FALSE)) list(isActive = FALSE)) }
  model <- function(card) {
    env <- tables_of(unlist(card$setup)); n <- sort(ls(env), method = "radix")
    m <- list(culture = "en-US", defaultPowerBIDataSourceVersion = "powerBI_V3", tables = lapply(n, function(x) a_table(x, get(x, env))))
    if (length(card$relations)) m$relationships <- Map(a_relation, card$relations, seq_along(card$relations), USE.NAMES = FALSE)
    as.character(jsonlite::toJSON(m, auto_unbox = TRUE))
  }
  query <- function(card, lines) {
    if (grepl("^(EVALUATE|DEFINE)\\b", lines[1])) return(paste(lines, collapse = "\n"))
    v <- card$visual; home <- half(c(unlist(v$by), "Sales[x]")[1])[1]; shown <- c(unlist(v$show), sub("\\s*=.*", "", lines[1]))
    values <- paste0('"', shown, '", [', shown, "]", collapse = ", "); by <- paste(unlist(v$by), collapse = ", ")
    # What a table in a report asks for: a row for each value, and the total.
    paste(c("DEFINE", unlist(lapply(c(card$measures, list(lines)), function(m) { m <- unlist(m); m[1] <- paste0("MEASURE ", home, "[", sub("(\\s*=)", "]\\1", m[1])); m })), "EVALUATE",
      if (nzchar(by)) c(paste0("SUMMARIZECOLUMNS(ROLLUPADDISSUBTOTAL(", if (length(v$by) > 1) paste0("ROLLUPGROUP(", by, ")") else by, ', "total"), ', paste0(unlist(v$slicer), ", ", recycle0 = TRUE, collapse = ""), values, ")"), paste0("ORDER BY [total], ", by))
      else if (length(v$slicer)) paste0("SUMMARIZECOLUMNS(", paste0(unlist(v$slicer), ", ", collapse = ""), values, ")") else paste0("ROW(", values, ")")), collapse = "\n")
  }
  column <- function(v) { v <- lapply(v, function(x) if (is.null(x)) NA else x); w <- unlist(v); if (is.character(w) && all(is.na(w) | grepl("^\\d{4}-\\d\\d-\\d\\d$", w)) && any(!is.na(w))) as.Date(w) else if (all(is.na(w))) as.numeric(w) else w }
  list(format = 2, na = "blank", logical = function(x) ifelse(x, "True", "False"), date = "%-d %b", sep = "", arg = ",", whole = balanced, args = identity,
    begin = function(first, last) { n <- length(first); first[n] <- sub(",\\s*$", "", first[n]); c(first, last) },
    # What stands above the measure: the relationships, 1 and * at their ends and the arrow in the direction of the filter, and the measures that are given.
    about = function(card) Filter(length, list(
      model = lapply(card$relations, function(r) { a <- half(r$from); b <- half(r$to); paste0(a[1], if (isTRUE(r$many)) " * " else " 1 ", if (isTRUE(r$both)) "\u2194" else "\u2192", " * ", b[1], ", by ", if (a[2] == b[2]) a[2] else paste0(a[2], " = ", b[2]), if (identical(r$active, FALSE)) ", not active") }),
      given = as.list(unlist(card$measures)))),
    start = function(dir) {
      file <<- file.path(dir, "results.json"); if (!file.exists(file)) return()
      box <<- jsonlite::fromJSON(file, simplifyVector = FALSE); text <- sub(",$", "", grep('^\\{"model":', readLines(file, encoding = "UTF-8"), value = TRUE))
      for (i in seq_along(box$queries)) { q <- box$queries[[i]]; if (length(text) == length(box$queries)) q$text <- text[i]; box$queries[[i]] <<- q; at[[key(q$model, q$dax)]] <<- q }
    },
    run = function(card, lines) {
      m <- model(card); id <- paste0("m", substr(tools::md5sum(bytes = charToRaw(m)), 1, 8)); q <- query(card, lines); r <- at[[key(id, q)]]; used <<- c(used, key(id, q))
      if (is.null(r)) { box$models[[id]] <<- m; r <- list(model = id, dax = q, new = (new <<- new + 1)); box$queries <<- c(box$queries, list(r[1:2])); at[[key(id, q)]] <<- r }
      if (is.null(r$cols) && is.null(r$stop)) return(tibble(new = r$new %||% (new <<- new + 1)))
      if (!is.null(r$stop)) stop(r$stop)
      d <- as_tibble(setNames(lapply(seq_along(r$cols), function(j) column(lapply(r$rows, `[[`, j))), sub("^.*\\[(.*)\\]$", "\\1", unlist(r$cols))))
      if ("total" %in% names(d)) { for (b in unlist(card$visual$by)) d[[half(b)[2]]] <- ifelse(d$total, if (b == card$visual$by[[1]]) "Total" else "", unname(fmt(d[[half(b)[2]]]))); d$total <- NULL }
      d
    },
    show = function(v) stop("the result is not a table"), unfinished = "^(Query \\([0-9, ]+\\) )?Too few arguments were passed",
    end = function(good) {                          # good: every card ran, so a query that was not asked for is one that no card has any more
      old <- if (good) !vapply(box$queries, function(q) key(q$model, q$dax) %in% used, NA); if (!new && !any(old)) return(NULL)
      if (any(old)) { box$queries <<- box$queries[!old]; box$models <<- box$models[names(box$models) %in% vapply(box$queries, `[[`, "", "model")] }
      save_results(box, file)
      if (new) paste(new, "queries have no result yet. They are now in", file, "- cards/dax.sh gets the results") else paste(sum(old), "results are used by no card any more. They are no longer in", file, "- run it again")
    },
    plain = function(m) {
      m <- sub("^Query \\([0-9, ]+\\) ", "", m); m <- sub("^Calculation error in measure '[^']*'\\[[^]]*\\]: ", "", m)
      if (grepl("^A function '[^']+' has been used in a True/False expression", m)) return("a filter with = or > cannot use a measure")
      if (grepl("^The True/False expression does not specify a column", m)) return("a filter with = or > needs a column")
      if (grepl("^The expression refers to multiple columns", m)) return("a table stands where a number is needed")
      if (!is.na(x <- has(m, "^The ([A-Z]+) function expects a table expression for argument '1'"))) return(paste(x, "needs a table first, not a number"))
      if (!is.na(x <- has(m, "^The function ([A-Z]+) cannot work with values of type String"))) return(paste(x, "cannot add up texts"))
      if (!is.na(x <- has(m, "^Function ([A-Z]+) expects a fully qualified column reference as argument number 2"))) return(paste(x, "needs a column after the values"))
      if (!is.na(x <- has(m, "^The syntax for '([^']+)' is incorrect"))) return(paste(x, "cannot stand here"))
      in_words(m)
    })
})
# One line for each model and each query, so that a change is easy to read. What Power BI wrote stays as it is (text), to the last digit.
save_results <- function(box, file) {
  one <- function(x) as.character(jsonlite::toJSON(x, auto_unbox = TRUE, null = "null", digits = 15))
  writeLines(c('{"models":{', paste0(vapply(names(box$models), function(n) paste0(one(n), ":", one(box$models[[n]])), ""), c(rep(",", max(0, length(box$models) - 1)), "")), '},"queries":[',
    paste0(vapply(box$queries, function(q) if (is.null(q$text)) one(q) else q$text, ""), c(rep(",", max(0, length(box$queries) - 1)), "")), "]}"), file, useBytes = TRUE)
}
