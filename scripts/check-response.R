#!/usr/bin/env Rscript

# Checks that a review response file names every numbered item in its findings file.
#
# Run from anywhere:  Rscript scripts/check-response.R <findings.md> <response.md>
# Exit status 0 if every numbered item in <findings.md> is named in <response.md>,
# 1 if any item is missing or the invocation is invalid.
#
# Why this exists: SKILL.md stage 6 requires each round's response to be written from
# its findings file item by item, with a disposition for every numbered item. In one
# cycle a response covered sections 1-3 and 5 of a narrow round but none of section 4's
# numbered verifications, one of which had measured that a reason in the PR body was
# broader than the facts. The reason shipped and the maintainer's review caught it.
#
# Design: numbered items are extracted from lines opening with a two-part N.M item
# number (both parts >= 1) at 0-3 leading spaces outside fenced code blocks:
# plain `1.1. ...` (or `1.1:` / `1.1) ...` / `1.1 — ...`), bulleted/bolded/backticked
# openings (`- 1.1. ...`, `**1.1.** ...`, `- **1.1. ...**`, `` - `1.1` — ... ``), and
# markdown headings (`### 1.1 ...`). Tab- and 4-space-indented code blocks, blockquotes,
# top-level section headings (`## 1. ...`), flat action-item lists (`1. ...`),
# three-part version numbers (`5.1.2`), hyphenated R versions (`### 1.4-2`), and
# decimals (`0.5.`, `1.0.`, `1.5 seconds`) are ignored.
#
# Known tradeoff: a wrapped prose line beginning with `N.M.` or `N.M:` at 0-3 spaces
# cannot be told apart from a tight list item without a full markdown parser; `N.M)`
# requires trailing text so a wrapped `(see section\n3.4)` does not match.
#
# In the response file, fenced code blocks, blank-line-preceded indented code blocks
# (preserving nested list items and their wrapped continuations), and http(s) URLs are
# excluded. Each extracted item ID is matched with numeric, version, filename, negative-
# sign, and unit boundaries so `2.5.2`, `1.2.5`, `12.5`, `2.50`, `3.5-8`, `-1.2`,
# `R-4.1`, `pkg-1.2.tar.gz`, `helper-1.2.R`, `1.2.rc1`, `v2.5`, `2.5s`, `2.5%`,
# `2.5x`, `2.5×`, and `2.5µs` do not spuriously satisfy item `2.5`. Ranges such as
# `4.2-4.4` are deliberately not expanded: hiding interior items behind a range is
# the same failure mode as skipping a section.
#
# What this does not check: whether a named item's disposition is substantive or was
# actually applied -- only that the response file names every numbered item.
#
# Run the negative control first: Rscript scripts/check-response.R --self-test
# It plants omitted items and lookalikes (versions, filenames, URLs, negative numbers,
# ranges, fenced and indented code) beside valid dispositions and non-item lines, and
# asserts exact item and missing sets so broken extraction rules cannot pass silently.

read_md <- function(path) {
  x <- readLines(path, warn = FALSE, encoding = "UTF-8")
  Encoding(x) <- "UTF-8"
  x
}

## CommonMark fenced code blocks: openers sit at 0-3 spaces; backtick fence info strings
## may not contain a backtick (keeping inline ```code``` spans from toggling state); a
## closing fence must use the same character, be at least as long as the opener, and
## carry only optional trailing whitespace (preventing nested fences from inverting).
fenced_lines <- function(lines) {
  n <- length(lines)
  if (!n) return(logical(0))
  out <- logical(n)
  in_fence <- FALSE
  f_char <- ""
  f_len <- 0L
  for (i in seq_len(n)) {
    l <- lines[i]
    if (!in_fence) {
      m <- regexec("^ {0,3}(`{3,})[^`]*$", l, perl = TRUE)[[1]]
      if (m[1] == -1L) m <- regexec("^ {0,3}(~{3,})", l, perl = TRUE)[[1]]
      if (m[1] != -1L) {
        st <- m[2]; ln <- attr(m, "match.length")[2]
        f_char <- substr(l, st, st)
        f_len <- ln
        in_fence <- TRUE
        out[i] <- TRUE
      }
    } else {
      out[i] <- TRUE
      close_re <- sprintf("^ {0,3}%s{%d,}[[:space:]]*$", f_char, f_len)
      if (grepl(close_re, l, perl = TRUE)) {
        in_fence <- FALSE
        f_char <- ""
        f_len <- 0L
      }
    }
  }
  out
}

## Lines inside fenced code blocks or blank-line-preceded indented code blocks (4+ spaces
## or a leading tab) in a response file. Indented list items and wrapped continuations
## inside a list are preserved because they either start with a list marker or follow a
## non-blank prose line.
response_code_lines <- function(lines) {
  n <- length(lines)
  if (!n) return(logical(0))
  fen <- fenced_lines(lines)
  ind <- logical(n)
  in_ind <- FALSE
  list_item_re <- "^(?:\\t| {4,})(?:[-*+][[:space:]]|[0-9]+(?:\\.[0-9]+)?[.)][[:space:]])"
  for (i in seq_len(n)) {
    if (fen[i]) {
      in_ind <- FALSE
      next
    }
    l <- lines[i]
    blank <- !nzchar(trimws(l))
    if (blank) {
      ## A blank line inside an indented code block keeps the block open for a following
      ## indented code line, without marking the blank line itself.
      next
    }
    indented <- grepl("^(?:\\t| {4,})[^[:space:]]", l, perl = TRUE)
    if (indented && !grepl(list_item_re, l, perl = TRUE)) {
      prev_blank <- i == 1L || !nzchar(trimws(lines[i - 1L]))
      if (in_ind || prev_blank) {
        ind[i] <- TRUE
        in_ind <- TRUE
        next
      }
    }
    in_ind <- FALSE
  }
  fen | ind
}

## ---- extracting numbered items from a findings file ------------------------
## All patterns anchor at `^ {0,3}` (never `[[:space:]]{0,3}`) so tab-indented and
## 4-space-indented code blocks are excluded. ASCII `-` requires surrounding whitespace
## so hyphenated R versions (`### 1.4-2`, `### 1.5-beta`) are never extracted.
NUM <- "([1-9][0-9]*\\.[1-9][0-9]*)"
DASH_SEP <- "(?:[[:space:]]*[—–](?![0-9])|[[:space:]]+-[[:space:]]+)"
PUNCT_SEP <- "(?:[.:](?:[[:space:]]|$)|\\)[[:space:]]+[^[:space:]])"

HEADING_ITEM_RE <- paste0(
  "^ {0,3}#{1,6}[[:space:]]+(?:\\*\\*)?", NUM,
  "(?![0-9A-Za-z_]|\\.[0-9]|-[^[:space:]])",
  "(?:[.:)]?(?:\\*\\*)?(?:[[:space:]]|$)|", DASH_SEP, ")"
)
BOLD_EXACT_RE <- paste0(
  "^ {0,3}(?:[-*+][[:space:]]+)?\\*\\*", NUM,
  "[.:)]?\\*\\*(?:[.:)]?(?:[[:space:]]|$)|", DASH_SEP, ")"
)
BOLD_LEAD_RE <- paste0(
  "^ {0,3}(?:[-*+][[:space:]]+)?\\*\\*", NUM,
  "(?:", PUNCT_SEP, "|", DASH_SEP, ")"
)
TICK_ITEM_RE <- paste0(
  "^ {0,3}(?:[-*+][[:space:]]+)?`", NUM,
  "(?:[.:)]`(?:[[:space:]]|$)|`(?:", PUNCT_SEP, "|", DASH_SEP, "))"
)
PLAIN_ITEM_RE <- paste0(
  "^ {0,3}(?:[-*+][[:space:]]+)?", NUM,
  "(?:", PUNCT_SEP, "|", DASH_SEP, ")"
)

ITEM_RES <- c(HEADING_ITEM_RE, BOLD_EXACT_RE, BOLD_LEAD_RE, TICK_ITEM_RE, PLAIN_ITEM_RE)

match_item_id <- function(line) {
  for (re in ITEM_RES) {
    m <- regexpr(re, line, perl = TRUE)
    if (m[1] == -1L) next
    cs <- attr(m, "capture.start")[1]
    cl <- attr(m, "capture.length")[1]
    if (!is.null(cs) && cs > 0L) return(substr(line, cs, cs + cl - 1L))
  }
  NA_character_
}

extract_items <- function(lines) {
  if (!length(lines)) {
    return(data.frame(id = character(0), line = integer(0), stringsAsFactors = FALSE))
  }
  fenced <- fenced_lines(lines)
  ids <- character(0)
  lns <- integer(0)
  for (i in seq_along(lines)) {
    if (fenced[i]) next
    id <- match_item_id(lines[i])
    if (is.na(id) || id %in% ids) next
    ids <- c(ids, id)
    lns <- c(lns, i)
  }
  data.frame(id = ids, line = lns, stringsAsFactors = FALSE)
}

## ---- checking whether a response names each item ---------------------------
## Strip http(s) URLs so path segments like `/docs/2.1/` do not satisfy item 2.1 while
## keeping slash-separated item references (`4.2/4.3`) working.
prepare_response_prose <- function(lines) {
  prose <- lines[!response_code_lines(lines)]
  gsub("https?://[^[:space:]<>()\"']+", " ", prose, perl = TRUE)
}

is_named <- function(id, prose_lines) {
  if (!length(prose_lines)) return(FALSE)
  esc <- gsub(".", "\\.", id, fixed = TRUE)
  ## Reject adjacent digits, dots, letters, underscores, minus signs (`-1.2`, `−1.2`,
  ## `R-4.1`, `pkg-1.2`), dotted extensions/versions (`2.5.2`, `1.2.R`, `1.2.rc1`),
  ## hyphen-patch R versions (`3.5-8`, `1.1-35`), and trailing units (`3.2s`, `3.2%`,
  ## `3.2×`, `3.2µs`). Ranges like `4.2-4.4` still leave interior `4.3` unmatched.
  pat <- paste0(
    "(?<![0-9.A-Za-z_−])(?<!^-)(?<![[:space:](,=[A-Za-z_]-)",
    esc,
    "(?![0-9A-Za-z_%×µμ]|\\.[0-9A-Za-z_]|-[0-9]+(?![0-9]|\\.[0-9]))"
  )
  any(grepl(pat, prose_lines, perl = TRUE))
}

check_response <- function(findings_path, response_path) {
  f_lines <- read_md(findings_path)
  r_lines <- read_md(response_path)
  items <- extract_items(f_lines)
  r_prose <- prepare_response_prose(r_lines)

  missing <- character(0)
  missing_ids <- character(0)
  for (k in seq_len(nrow(items))) {
    if (is_named(items$id[k], r_prose)) next
    missing_ids <- c(missing_ids, items$id[k])
    missing <- c(missing, sprintf("%s:%d  item %s is not named in %s",
                                  findings_path, items$line[k], items$id[k], response_path))
  }
  list(items = items, missing_ids = missing_ids, missing = missing)
}

run <- function(findings_path, response_path, quiet = FALSE) {
  r <- check_response(findings_path, response_path)
  n_items <- nrow(r$items)
  n_miss <- length(r$missing)
  if (!quiet) {
    if (n_miss) {
      cat(paste0("  ", r$missing, collapse = "\n"), "\n", sep = "")
      cat(sprintf("\nBROKEN: %d of %d numbered item(s) in %s are not named in %s.\n",
                  n_miss, n_items, findings_path, response_path))
    } else if (n_items == 0L) {
      cat(sprintf("OK: 0 numbered item(s) in %s (nothing to check in %s).\n",
                  findings_path, response_path))
    } else {
      cat(sprintf("OK: all %d numbered item(s) in %s are named in %s.\n",
                  n_items, findings_path, response_path))
    }
  }
  r
}

## ---- what the caller asked for ---------------------------------------------
## An unrecognised option (such as --selftest, one hyphen off --self-test), a wrong
## argument count, a missing path, or a directory must fail loudly rather than quietly
## falling through to an OK line or crashing with a raw readLines() traceback.
KNOWN_FLAGS <- c("--self-test")

argument_problems <- function(args) {
  flags <- args[startsWith(args, "-")]
  paths <- args[!startsWith(args, "-")]
  probs <- sprintf("Unrecognised option: %s", setdiff(flags, KNOWN_FLAGS))
  if (length(probs)) return(probs)
  if ("--self-test" %in% flags) {
    if (length(paths)) probs <- c(probs, "--self-test takes no file arguments")
    return(probs)
  }
  if (length(paths) != 2L) {
    return(sprintf("Expected 2 file arguments (<findings.md> <response.md>), got %d",
                   length(paths)))
  }
  missing_paths <- paths[!file.exists(paths)]
  dir_paths <- paths[file.exists(paths) & dir.exists(paths)]
  c(sprintf("No such file: %s", missing_paths),
    sprintf("Is a directory: %s", dir_paths))
}

usage <- function() {
  cat("Usage: Rscript scripts/check-response.R <findings.md> <response.md>\n")
  cat("       Rscript scripts/check-response.R --self-test\n")
}

## ---- negative control ------------------------------------------------------
## Plant every omission class and lookalike beside valid dispositions and non-item
## lines, and assert exact extracted and missing sets so broken rules fail loudly.
self_test <- function() {
  d <- file.path(tempdir(), "check-response-selftest")
  unlink(d, recursive = TRUE); dir.create(d, showWarnings = FALSE)
  f <- file.path(d, "findings.md")
  r <- file.path(d, "response.md")
  fc <- file.path(d, "clean_findings.md")
  rc <- file.path(d, "clean_response.md")

  findings_lines <- c(
    "# Review (round 1)", "",
    "## 1. Blocking issues", "",
    "```foo``` is an inline triple-backtick span that must not open a fence.",
    "1.1. Plain numbered blocker answered in response.",
    "1.2. Plain numbered blocker omitted from response.",
    "1.3) Parenthesis-numbered blocker answered in response.",
    "1.4. Plain numbered blocker whose digits only appear inside 1.1.4 and 11.4.",
    "1.5 — Dash-separated plain blocker answered in response.",
    "",
    "Example indented fence that must not open a fenced block:", "",
    "    ```r",
    "    x <- 1", "",
    "1.6. Blocker after 4-space-indented fence, omitted from response.",
    "",
    "## 2. Streamlining opportunities", "",
    "**2.1. Bold lead-in item answered in a table.**",
    "### 2.2 — Heading item answered in a bullet",
    "- `2.3` — Backticked bullet item answered via slash pair.",
    "`2.7.` Backticked item with inner dot answered explicitly.",
    "**2.4**—Bold exact item with em-dash answered via slash pair.",
    "2.5. Item whose digits only appear inside devtools 2.5.2.",
    "2.6. Item whose digits only appear in a URL and pkg-2.6.tar.gz / helper-2.6.R / 2.6.rc1.",
    "",
    "## 3. Robustness / clarity concerns", "",
    "- 3.1. Bulleted item answered in a 4-space nested bullet.",
    "3.2. Item appearing only as 3.20, 3.2s, 3.2%, 3.2×, 3.2µs, v3.2, or in a fence.",
    "### 3.3 Heading item omitted from response",
    "- **3.4.** Bold bullet item omitted from response.",
    "3.5. Item appearing only as survival 3.5-8., -3.5, R-3.5, and an indented transcript.",
    "3.6. Item answered on a 6-space wrapped continuation of a nested bullet.",
    "",
    "## 4. Verifications I performed", "",
    "4.1. Section 4 verification omitted from response.",
    "4.2. Section 4 verification at start of a range.",
    "4.3. Section 4 verification hidden inside a range 4.2-4.4 in response.",
    "4.4. Section 4 verification at end of a range.",
    "4.5. Section 4 verification named explicitly.",
    "",
    "## 5. Non-items that must not be extracted", "",
    "1. Flat action item referencing 1.1.",
    "1.5 seconds elapsed during check.",
    "- 5.6 seconds elapsed on second run.",
    "**5.7 seconds** bold measurement.",
    "`5.7` seconds backticked measurement.",
    "0.5. Zero-section decimal.",
    "5.0. Zero-item decimal.",
    "5.1.2. Three-part version number with distinct prefix.",
    "### 5.2-1 (CRAN release heading)",
    "### 5.3-beta prerelease heading",
    "(see section",
    "5.4).",
    "(see also",
    "5.4)",
    "5.4–6.0 seconds elapsed across runs.",
    "    5.8. Four-space-indented code line.",
    "\t5.9. Tab-indented code line.",
    "> 5.5. Blockquoted item.",
    "```",
    "6.1. Fenced code block item.",
    "```",
    "````markdown",
    "```r",
    "6.2. Item inside nested backtick fence.",
    "```",
    "````",
    "~~~markdown",
    "```r",
    "6.3. Item inside tilde-wrapped backtick fence.",
    "```",
    "~~~"
  )
  writeLines(findings_lines, f, useBytes = TRUE)

  writeLines(c(
    "# Response (round 1)", "",
    "- 1.1. Applied in commit abc1234.",
    "- 1.3 and 1.5: both applied.",
    "- Checked under devtools 2.5.2, R 1.1.4, and section 11.4.",
    "- Built pkg-2.6.tar.gz, edited helper-2.6.R, tested 2.6.rc1, see https://example.com/docs/2.6/page.",
    "- Benchmarked at 3.2s (3.2% delta, 3.20 baseline, 3.2× faster, 3.2µs overhead, tag v3.2).",
    "- Tested under R-3.5; estimated bias was -3.5; compatible with survival 3.5-8.",
    "",
    "Indented transcript whose numbers must not satisfy omitted items:", "",
    "    [1] 1.2 3.5 4.1",
    "",
    "| Item | Disposition |",
    "|---|---|",
    "| 2.1 | Applied |",
    "",
    "- **2.2** Applied.",
    "- 2.3/2.4: both applied; 2.7 applied.",
    "- Section 3:",
    "    - 3.1: applied, together with",
    "      3.6 on a wrapped continuation line.",
    "- Section 4: covered 4.2-4.4, specifically §4.5 verified.",
    "```",
    "3.2. Inside a fenced code block in the response.",
    "```"
  ), r, useBytes = TRUE)

  writeLines(c(
    "# Drift-Sentinel Feedback", "",
    "Verdict: CLEAN", "",
    "## Check 1: Copy-paste detection", "",
    "CLEAN -- no duplicates found."
  ), fc, useBytes = TRUE)
  writeLines("Acknowledged: Verdict CLEAN, nothing to disposition.", rc, useBytes = TRUE)

  res <- run(f, r, quiet = TRUE)
  clean_res <- run(fc, rc, quiet = TRUE)

  expected_named <- c("1.1", "1.3", "1.5", "2.1", "2.2", "2.3", "2.4", "2.7", "3.1", "3.6",
                      "4.2", "4.4", "4.5")
  want_missing <- c(
    "1.2" = "plain numbered item omitted from response (and present in indented transcript)",
    "1.4" = "item whose digits only appear inside 1.1.4 and 11.4",
    "1.6" = "item after a 4-space-indented opening fence, omitted from response",
    "2.5" = "item whose digits only appear inside version devtools 2.5.2",
    "2.6" = "item appearing only in a URL, tarball, .R filename, or .rc1 tag",
    "3.2" = "item appearing only as 3.20, 3.2s, 3.2%, 3.2×, 3.2µs, v3.2, or in a fence",
    "3.3" = "heading item (### 3.3) omitted from response",
    "3.4" = "bold bullet item (- **3.4.**) omitted from response",
    "3.5" = "item appearing only as survival 3.5-8, -3.5, R-3.5, or indented transcript",
    "4.1" = "section 4 numbered verification omitted from response",
    "4.3" = "item only covered implicitly inside a range (4.2-4.4)"
  )
  expected_all <- c(expected_named, names(want_missing))
  caught <- vapply(names(want_missing), function(id) id %in% res$missing_ids, logical(1))

  non_item_start <- grep("^## 5\\. Non-items", findings_lines)[1]
  named_ok <- function(id) id %in% res$items$id && !(id %in% res$missing_ids)

  clean_cases <- c(
    "plain item after inline triple-backtick span extracted and named (1.1)" = named_ok("1.1"),
    "parenthesis-numbered item extracted and named (1.3)" = named_ok("1.3"),
    "dash-separated plain item extracted and named (1.5)" = named_ok("1.5"),
    "bold lead-in item extracted and named in markdown table (2.1)" = named_ok("2.1"),
    "heading item with em-dash extracted and named in bold bullet (2.2)" = named_ok("2.2"),
    "backticked bullet item extracted and named in slash pair (2.3)" = named_ok("2.3"),
    "backticked item with inner dot extracted and named (2.7)" = named_ok("2.7"),
    "bold exact item with em-dash extracted and named in slash pair (2.4)" = named_ok("2.4"),
    "bulleted item extracted and named in 4-space nested bullet (3.1)" = named_ok("3.1"),
    "item extracted and named on 6-space wrapped list continuation (3.6)" = named_ok("3.6"),
    "section 4 item extracted and named with section sign (4.5)" = named_ok("4.5"),
    "extracted item set matches expected items exactly" =
      setequal(res$items$id, expected_all) && nrow(res$items) == length(expected_all),
    "missing item set matches planted omissions exactly" =
      setequal(res$missing_ids, names(want_missing)),
    "no line in section 5 (non-items, nested fences, versions, tabs, quotes) is extracted" =
      !any(res$items$line >= non_item_start),
    "clean findings file with zero numbered items exits clean" =
      nrow(clean_res$items) == 0L && !length(clean_res$missing)
  )

  arg_cases <- c(
    "rejects an option one hyphen off --self-test" =
      any(grepl("Unrecognised option: --selftest", argument_problems("--selftest"), fixed = TRUE)),
    "rejects --self-test combined with a file argument" =
      any(grepl("--self-test takes no file arguments",
                argument_problems(c("--self-test", f)), fixed = TRUE)),
    "rejects wrong file count (1 file)" =
      any(grepl("Expected 2 file arguments", argument_problems(f), fixed = TRUE)),
    "rejects a missing file beside an existing one" =
      any(grepl("No such file: no-such-file.md",
                argument_problems(c(f, "no-such-file.md")), fixed = TRUE)),
    "rejects a directory passed as a file argument" =
      any(grepl("Is a directory:", argument_problems(c(d, r)), fixed = TRUE)),
    "accepts --self-test alone" = !length(argument_problems("--self-test")),
    "accepts two existing files" = !length(argument_problems(c(f, r)))
  )

  cat("self-test: planted omitted items, lookalikes, valid dispositions, and argument checks\n")
  for (id in names(want_missing)) {
    cat(sprintf("  [%s] catches (%s): %s\n",
                if (caught[[id]]) " ok " else "MISS", id, want_missing[[id]]))
  }
  for (nm in names(clean_cases)) {
    cat(sprintf("  [%s] verifies: %s\n", if (clean_cases[[nm]]) " ok " else "FAIL", nm))
  }
  for (nm in names(arg_cases)) {
    cat(sprintf("  [%s] arguments: %s\n", if (arg_cases[[nm]]) " ok " else "WRONG", nm))
  }

  ok <- all(caught) && all(clean_cases) && all(arg_cases)
  if (!ok) {
    cat("\n  extracted items:", paste(res$items$id, collapse = ", "), "\n")
    cat("  missing items:", paste(res$missing_ids, collapse = ", "), "\n")
  }
  cat(if (ok) "self-test PASSED - the checker detects the defects it claims to.\n"
      else "self-test FAILED - do not trust a clean run from this checker.\n")
  unlink(d, recursive = TRUE)
  ok
}

## ---- main ------------------------------------------------------------------
if (sys.nframe() == 0L) {
  args <- commandArgs(trailingOnly = TRUE)
  bad <- argument_problems(args)
  if (length(bad)) {
    cat(paste0(bad, collapse = "\n"), "\n", sep = "")
    usage()
    quit(status = 1L)
  }
  if ("--self-test" %in% args) quit(status = if (self_test()) 0L else 1L)

  paths <- args[!startsWith(args, "-")]
  res <- run(paths[1], paths[2])
  quit(status = if (length(res$missing)) 1L else 0L)
}
