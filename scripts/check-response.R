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
# number (both parts >= 1) outside fenced code blocks and 4-space-indented code blocks:
# plain `1.1. ...` (or `1.1:` / `1.1)`), bulleted or bolded `- **1.1.** ...` /
# `**1.1. ...**`, and markdown headings `### 1.1 ...`. Top-level section headings
# (`## 1. ...`), flat action-item lists (`1. ...`), three-part version numbers
# (`2.5.2`), and decimals (`0.5.`, `1.0.`, `1.5 seconds`) are ignored.
#
# In the response file (outside fenced code blocks), each extracted item ID is matched
# with numeric and version boundaries so `2.5.2`, `1.2.5`, `12.5`, `2.50`, `v2.5`,
# `2.5s`, and `2.5%` do not spuriously satisfy item `2.5`. Ranges such as `4.1-4.3`
# are deliberately not expanded: skipping individual item numbers behind a range is
# the same failure mode as skipping a section.
#
# What this does not check: whether a named item's disposition is substantive or was
# actually applied -- only that the response file names every numbered item.
#
# Run the negative control first: Rscript scripts/check-response.R --self-test
# It plants omitted items and lookalikes (versions, ranges, fenced code, longer
# numbers) beside valid dispositions and non-item lines, and confirms separation.

read_md <- function(path) {
  x <- readLines(path, warn = FALSE, encoding = "UTF-8")
  Encoding(x) <- "UTF-8"
  x
}

## Lines inside ``` or ~~~ fences are code examples or transcripts, not findings or
## dispositions.
fenced_lines <- function(lines) {
  open <- FALSE
  vapply(lines, function(l) {
    if (grepl("^[[:space:]]*(```|~~~)", l)) { open <<- !open; return(TRUE) }
    open
  }, logical(1), USE.NAMES = FALSE)
}

## ---- extracting numbered items from a findings file ------------------------
## These opening forms cover how review subagents number N.M items while keeping
## 4-space-indented blocks, blockquotes, flat lists, section headings, version
## numbers, and decimal measurements out.
HEADING_ITEM_RE <- paste0(
  "^[[:space:]]{0,3}#{1,6}[[:space:]]+(?:\\*\\*)?([1-9][0-9]*\\.[1-9][0-9]*)",
  "(?![0-9A-Za-z_]|\\.[0-9])(?:[.:)]?(?:\\*\\*)?(?:[[:space:]]|$)|[[:space:]]*[—–-])"
)
BOLD_EXACT_RE <- paste0(
  "^[[:space:]]{0,3}(?:[-*+][[:space:]]+)?\\*\\*([1-9][0-9]*\\.[1-9][0-9]*)",
  "[.:)]?\\*\\*[.:)]?(?:[[:space:]]|$)"
)
BOLD_LEAD_RE <- paste0(
  "^[[:space:]]{0,3}(?:[-*+][[:space:]]+)?\\*\\*([1-9][0-9]*\\.[1-9][0-9]*)",
  "(?:[.:)](?:[[:space:]]|$)|[[:space:]]+[—–-](?:[[:space:]]|$))"
)
PLAIN_ITEM_RE <- paste0(
  "^[[:space:]]{0,3}(?:[-*+][[:space:]]+)?([1-9][0-9]*\\.[1-9][0-9]*)",
  "[.:)](?:[[:space:]]|$)"
)

ITEM_RES <- c(HEADING_ITEM_RE, BOLD_EXACT_RE, BOLD_LEAD_RE, PLAIN_ITEM_RE)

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
## Fenced code blocks in the response are dropped so pasted transcripts or diffs
## containing a coincidental number do not satisfy an omitted item. Four-space-indented
## lines are kept because markdown permits 4-space nested list items in responses.
is_named <- function(id, prose_lines) {
  if (!length(prose_lines)) return(FALSE)
  esc <- gsub(".", "\\.", id, fixed = TRUE)
  pat <- paste0("(?<![0-9.A-Za-z_])", esc, "(?![0-9A-Za-z_%]|\\.[0-9])")
  any(grepl(pat, prose_lines, perl = TRUE))
}

check_response <- function(findings_path, response_path) {
  f_lines <- read_md(findings_path)
  r_lines <- read_md(response_path)
  items <- extract_items(f_lines)
  r_prose <- r_lines[!fenced_lines(r_lines)]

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
## argument count, or a path that does not exist on disk must fail loudly rather than
## quietly falling through to an OK line.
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
    return(c(probs, sprintf(
      "Expected 2 file arguments (<findings.md> <response.md>), got %d", length(paths))))
  }
  c(probs, sprintf("No such file: %s", paths[!file.exists(paths)]))
}

usage <- function() {
  cat("Usage: Rscript scripts/check-response.R <findings.md> <response.md>\n")
  cat("       Rscript scripts/check-response.R --self-test\n")
}

## ---- negative control ------------------------------------------------------
## Plant every omission class and lookalike beside valid dispositions and non-item
## lines, and confirm the checker separates them cleanly.
self_test <- function() {
  d <- file.path(tempdir(), "check-response-selftest")
  unlink(d, recursive = TRUE); dir.create(d, showWarnings = FALSE)
  f <- file.path(d, "findings.md")
  r <- file.path(d, "response.md")
  fc <- file.path(d, "clean_findings.md")
  rc <- file.path(d, "clean_response.md")

  writeLines(c(
    "# Review (round 1)", "",
    "## 1. Blocking issues", "",
    "1.1. Plain numbered blocker answered in response.",
    "1.2. Plain numbered blocker omitted from response.",
    "1.4. Plain numbered blocker whose digits only appear inside 1.1.4 and 11.4.",
    "",
    "## 2. Streamlining opportunities", "",
    "**2.1. Bold lead-in item answered in a table.**",
    "### 2.2 — Heading item answered in a bullet",
    "2.5. Item whose digits only appear inside devtools 2.5.2.",
    "",
    "## 3. Robustness / clarity concerns", "",
    "- 3.1. Bulleted item answered in a 4-space nested bullet.",
    "3.2. Item whose digits only appear as 3.20, 3.2s, 3.2%, v3.2, and in a fence.",
    "### 3.3 Heading item omitted from response",
    "- **3.4.** Bold bullet item omitted from response.",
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
    "- 1.6 seconds elapsed on second run.",
    "0.5. Zero-section decimal.",
    "1.0. Zero-item decimal.",
    "2.5.2. Three-part version number.",
    "    1.8. Four-space-indented code line.",
    "> 1.7. Blockquoted item.",
    "```",
    "1.9. Fenced code block item.",
    "```"
  ), f, useBytes = TRUE)

  writeLines(c(
    "# Response (round 1)", "",
    "- 1.1. Applied in commit abc1234.",
    "- Checked under devtools 2.5.2, R 1.1.4, and section 11.4.",
    "- Benchmarked at 3.2s (3.2% delta, 3.20 baseline, tag v3.2).",
    "",
    "| Item | Disposition |",
    "|---|---|",
    "| 2.1 | Applied |",
    "",
    "- **2.2** Applied.",
    "- Section 3:",
    "    - 3.1: applied.",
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

  want_missing <- c(
    "1.2" = "plain numbered item omitted from response",
    "1.4" = "item whose digits only appear inside 1.1.4 and 11.4",
    "2.5" = "item whose digits only appear inside version devtools 2.5.2",
    "3.2" = "item appearing only as 3.20, 3.2s, 3.2%, v3.2, or inside a code fence",
    "3.3" = "heading item (### 3.3) omitted from response",
    "3.4" = "bold bullet item (- **3.4.**) omitted from response",
    "4.1" = "section 4 numbered verification omitted from response",
    "4.3" = "item only covered implicitly inside a range (4.2-4.4)"
  )
  caught <- vapply(names(want_missing), function(id) id %in% res$missing_ids, logical(1))

  clean_cases <- c(
    "plain item named with trailing dot (1.1)" = !("1.1" %in% res$missing_ids),
    "bold lead-in item named in a markdown table (2.1)" = !("2.1" %in% res$missing_ids),
    "heading item named in bold bullet (2.2)" = !("2.2" %in% res$missing_ids),
    "bulleted item named in 4-space nested bullet (3.1)" = !("3.1" %in% res$missing_ids),
    "section 4 item named with section sign (4.5)" = !("4.5" %in% res$missing_ids),
    "non-items are not extracted (decimals, versions, flat lists, code, quotes)" =
      !any(c("1.5", "1.6", "0.5", "1.0", "2.5.2", "1.8", "1.7", "1.9") %in% res$items$id),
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
    "accepts --self-test alone" = !length(argument_problems("--self-test")),
    "accepts two existing files" = !length(argument_problems(c(f, r)))
  )

  cat("self-test: planted omitted items, lookalikes, valid dispositions, and argument checks\n")
  for (id in names(want_missing)) {
    cat(sprintf("  [%s] catches (%s): %s\n",
                if (caught[[id]]) " ok " else "MISS", id, want_missing[[id]]))
  }
  for (nm in names(clean_cases)) {
    cat(sprintf("  [%s] ignores: %s\n", if (clean_cases[[nm]]) " ok " else "FALSE+", nm))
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
