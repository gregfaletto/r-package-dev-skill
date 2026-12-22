#!/usr/bin/env Rscript

# Checks that a git commit is strictly a comment-only R fix that does not lengthen comments.
#
# Run from the package repo root:  Rscript scripts/check-comment-commit.R <sha>
# Exit status 0 if <sha> is a comment-only fix commit with no comment growth,
# 1 if it changes executable code, touches non-.R files, grows any comment hunk,
# or the invocation is invalid.
#
# Why this exists: SKILL.md stage 8 used to send every comment-only fix commit through
# a subagent review pass, turning prose cleanup into multi-round review spirals. For a
# comment-only fix commit, two mechanical properties settle whether a subagent round is
# owed: every touched file is a modified .R file whose AST parses identically with
# comments dropped, and no comment hunk grew (whether full-line `#`, `@noRd` roxygen
# `#'`, or an inline trailing `#` comment on a code line).
#
# Design: inspects `<sha>` against its single parent `<sha>^` via `git`:
#   1. Rejects non-commits, root commits, merge commits, empty commits, file additions/
#      deletions/renames, and any file not ending in `.R` / `.r` (so a public roxygen
#      edit whose regenerated `man/*.Rd` or `NAMESPACE` was staged fails loudly as not
#      comment-only and goes to review).
#   2. Parses `<sha>^:<path>` and `<sha>:<path>` with `keep.source = FALSE` and requires
#      `identical(as.list(old), as.list(new))`, catching any change to executable code,
#      string literals (including `"# ..."`), or syntax.
#   3. Parses both versions with `keep.source = TRUE`, reads `COMMENT` token line numbers
#      from `getParseData()`, and requires `new_comments <= old_comments` both for every
#      `git diff -U0` hunk (preventing deletions in one block from hiding growth in
#      another) and for the file total.
#
# What this does not check: whether an edited roxygen tag would dirty `man/*.Rd` or
# `NAMESPACE` if `devtools::document()` has not yet been run -- run the CRAN gate's
# `document()` step first so any regenerated `.Rd` / `NAMESPACE` is already committed.
#
# Run the negative control first: Rscript scripts/check-comment-commit.R --self-test
# It builds a throwaway git repo in tempdir() with valid comment-only commits and
# planted defects (code edits, string edits, comment growth, inline trailing comments,
# cross-hunk growth, non-.R files, added files, merge commits, and bad arguments).

git_run <- function(repo, args) {
  quoted <- vapply(c("-C", repo, args), shQuote, character(1), USE.NAMES = FALSE)
  out <- suppressWarnings(
    system2("git", quoted, stdout = TRUE, stderr = TRUE)
  )
  st <- attr(out, "status")
  list(status = if (is.null(st)) 0L else as.integer(st), out = out)
}

git_show_lines <- function(repo, rev_path) {
  r <- git_run(repo, c("show", rev_path))
  if (r$status != 0L) return(NULL)
  x <- r$out
  Encoding(x) <- "UTF-8"
  x
}

parse_ast <- function(lines) {
  tryCatch(
    list(ok = TRUE, expr = as.list(parse(text = lines, keep.source = FALSE))),
    error = function(e) list(ok = FALSE, msg = conditionMessage(e))
  )
}

comment_lines_from_parse <- function(lines) {
  pd <- tryCatch(
    getParseData(parse(text = lines, keep.source = TRUE)),
    error = function(e) NULL
  )
  if (is.null(pd) || !nrow(pd)) return(integer(0))
  pd$line1[pd$token == "COMMENT"]
}

parse_hunks <- function(diff_lines) {
  hdrs <- diff_lines[grepl("^@@ -[0-9]+", diff_lines)]
  if (!length(hdrs)) {
    return(data.frame(old_start = integer(0), old_len = integer(0),
                      new_start = integer(0), new_len = integer(0)))
  }
  re <- "^@@ -([0-9]+)(?:,([0-9]+))? \\+([0-9]+)(?:,([0-9]+))? @@"
  m <- regexec(re, hdrs, perl = TRUE)
  parts <- regmatches(hdrs, m)
  keep <- lengths(parts) >= 5L
  parts <- parts[keep]
  if (!length(parts)) {
    return(data.frame(old_start = integer(0), old_len = integer(0),
                      new_start = integer(0), new_len = integer(0)))
  }
  parse_len <- function(s) if (nzchar(s)) as.integer(s) else 1L
  data.frame(
    old_start = vapply(parts, function(p) as.integer(p[2]), integer(1)),
    old_len   = vapply(parts, function(p) parse_len(p[3]),  integer(1)),
    new_start = vapply(parts, function(p) as.integer(p[4]), integer(1)),
    new_len   = vapply(parts, function(p) parse_len(p[5]),  integer(1))
  )
}

count_in_span <- function(line_nums, start, len) {
  if (len <= 0L || !length(line_nums)) return(0L)
  sum(line_nums >= start & line_nums < start + len)
}

check_commit <- function(sha, repo = ".") {
  problems <- character(0)
  add <- function(msg) problems <<- c(problems, msg)

  rev <- git_run(repo, c("rev-parse", "--verify", "--quiet", paste0(sha, "^{commit}")))
  if (rev$status != 0L || !length(rev$out)) {
    return(list(problems = sprintf("Not a valid commit: %s", sha), files = character(0)))
  }
  full_sha <- trimws(rev$out[1])

  par <- git_run(repo, c("rev-list", "--parents", "-n", "1", full_sha))
  if (par$status != 0L || !length(par$out)) {
    return(list(problems = sprintf("Could not read parents of commit %s", sha),
                files = character(0)))
  }
  toks <- strsplit(trimws(par$out[1]), "[[:space:]]+")[[1]]
  parents <- toks[-1]
  if (length(parents) != 1L) {
    kind <- if (length(parents) == 0L) "root commit" else "merge commit"
    return(list(problems = sprintf("%s is a %s (expected a single-parent commit)", sha, kind),
                files = character(0)))
  }
  parent_sha <- parents[1]

  ns <- git_run(repo, c("diff-tree", "--no-commit-id", "--name-status", "-r",
                        "--no-renames", full_sha))
  if (ns$status != 0L) {
    return(list(problems = sprintf("Could not inspect files changed in %s", sha),
                files = character(0)))
  }
  entries <- ns$out[nzchar(trimws(ns$out))]
  if (!length(entries)) {
    return(list(problems = sprintf("%s changes no files (empty commit)", sha),
                files = character(0)))
  }

  r_files <- character(0)
  for (e in entries) {
    parts <- strsplit(e, "\t", fixed = TRUE)[[1]]
    status <- parts[1]
    path <- if (length(parts) >= 2L) paste(parts[-1], collapse = "\t") else ""
    if (!identical(status, "M")) {
      add(sprintf("%s  file status is %s (comment-only fix may only modify existing .R files)",
                  path, status))
      next
    }
    if (!grepl("\\.[Rr]$", path)) {
      add(sprintf("%s  not an .R file (non-.R changes are not comment-only)", path))
      next
    }
    r_files <- c(r_files, path)
  }

  for (path in r_files) {
    old_lines <- git_show_lines(repo, paste0(parent_sha, ":", path))
    new_lines <- git_show_lines(repo, paste0(full_sha, ":", path))
    if (is.null(old_lines) || is.null(new_lines)) {
      add(sprintf("%s  could not read before/after contents from git", path))
      next
    }

    old_ast <- parse_ast(old_lines)
    new_ast <- parse_ast(new_lines)
    if (!old_ast$ok) {
      add(sprintf("%s  parent version failed to parse: %s", path, old_ast$msg))
      next
    }
    if (!new_ast$ok) {
      add(sprintf("%s  new version failed to parse: %s", path, new_ast$msg))
      next
    }
    if (!identical(old_ast$expr, new_ast$expr)) {
      add(sprintf("%s  executable code changed (AST differs with comments dropped)", path))
      next
    }

    old_cl <- comment_lines_from_parse(old_lines)
    new_cl <- comment_lines_from_parse(new_lines)
    diff_res <- git_run(repo, c("diff", "--no-ext-diff", "--no-color", "-U0",
                                parent_sha, full_sha, "--", path))
    if (diff_res$status != 0L) {
      add(sprintf("%s  could not compute unified-0 diff", path))
      next
    }
    hunks <- parse_hunks(diff_res$out)
    hunk_grew <- FALSE
    for (k in seq_len(nrow(hunks))) {
      oc <- count_in_span(old_cl, hunks$old_start[k], hunks$old_len[k])
      nc <- count_in_span(new_cl, hunks$new_start[k], hunks$new_len[k])
      if (nc > oc) {
        hunk_grew <- TRUE
        add(sprintf("%s:%d  comment hunk grew (%d -> %d comment line(s))",
                    path, hunks$new_start[k], oc, nc))
      }
    }
    if (!hunk_grew && length(new_cl) > length(old_cl)) {
      add(sprintf("%s  total comment lines grew (%d -> %d)",
                  path, length(old_cl), length(new_cl)))
    }
  }

  list(problems = problems, files = r_files)
}

run <- function(sha, repo = ".", quiet = FALSE) {
  r <- check_commit(sha, repo = repo)
  if (!quiet) {
    if (length(r$problems)) {
      cat(paste0("  ", r$problems, collapse = "\n"), "\n", sep = "")
      cat(sprintf("\nNOT COMMENT-ONLY: %s failed the mechanical comment-commit check.\n", sha))
    } else {
      cat(sprintf("OK: %s is comment-only across %d .R file(s) (identical AST, no comment growth).\n",
                  sha, length(r$files)))
    }
  }
  r
}

## ---- what the caller asked for ---------------------------------------------
KNOWN_FLAGS <- c("--self-test")

argument_problems <- function(args) {
  flags <- args[startsWith(args, "-")]
  pos <- args[!startsWith(args, "-")]
  probs <- sprintf("Unrecognised option: %s", setdiff(flags, KNOWN_FLAGS))
  if (length(probs)) return(probs)
  if ("--self-test" %in% flags) {
    if (length(pos)) probs <- c(probs, "--self-test takes no commit argument")
    return(probs)
  }
  if (length(pos) != 1L) {
    return(sprintf("Expected 1 commit SHA argument, got %d", length(pos)))
  }
  character(0)
}

usage <- function() {
  cat("Usage: Rscript scripts/check-comment-commit.R <sha>\n")
  cat("       Rscript scripts/check-comment-commit.R --self-test\n")
}

## ---- negative control ------------------------------------------------------
## Builds a real temporary git repo and verifies both valid comment-only commits
## and every planted defect class.
self_test <- function() {
  d <- file.path(tempdir(), "check-comment-commit-selftest")
  unlink(d, recursive = TRUE); dir.create(d, showWarnings = FALSE)
  dir.create(file.path(d, "R"), showWarnings = FALSE)
  dir.create(file.path(d, "man"), showWarnings = FALSE)

  g <- function(...) {
    r <- git_run(d, c(...))
    if (r$status != 0L) stop("git failed in self-test: ", paste(r$out, collapse = "\n"))
    r$out
  }
  commit_file <- function(rel, lines, msg) {
    writeLines(lines, file.path(d, rel), useBytes = TRUE)
    g("add", rel)
    g("commit", "-m", msg)
    trimws(g("rev-parse", "HEAD")[1])
  }

  g("init", "-q", "-b", "main")
  g("config", "user.name", "Test")
  g("config", "user.email", "test@example.com")
  g("config", "commit.gpgsign", "false")

  base_r <- c(
    "#' Internal helper",
    "#' @param x Numeric vector.",
    "#' @keywords internal",
    "#' @noRd",
    ".helper <- function(x) {",
    "  # Block A line 1",
    "  # Block A line 2",
    "  # Block A line 3",
    "  msg <- \"# literal hash\"",
    "  y <- x + 1",
    "  # Block B line 1",
    "  y * 2",
    "}"
  )
  base_sha <- commit_file("R/helper.R", base_r, "base")

  ## Helper to branch off base_sha and make one isolated commit.
  make_case <- function(branch, setup_fn) {
    g("checkout", "-q", "-b", branch, base_sha)
    sha <- setup_fn()
    g("checkout", "-q", "main")
    sha
  }

  ## Valid commits (must pass with 0 problems).
  sha_del <- make_case("ok-del", function() {
    commit_file("R/helper.R", base_r[-8], "delete one comment line")
  })
  sha_repl <- make_case("ok-repl", function() {
    x <- base_r
    x[2] <- "#' @param x Finite numeric vector."
    x[11] <- "  # Block B revised in place"
    commit_file("R/helper.R", x, "replace @noRd roxygen and comment in place")
  })
  sha_comments_only_file <- make_case("ok-comments-only", function() {
    commit_file("R/only_comments.R", c("# header 1", "# header 2"), "seed comment file")
    commit_file("R/only_comments.R", c("# header 1 revised"), "shorten comment-only file")
  })

  ## Defect commits (must fail with specific messages).
  sha_code <- make_case("bad-code", function() {
    x <- base_r; x[10] <- "  y <- x + 2"
    commit_file("R/helper.R", x, "change executable code")
  })
  sha_str <- make_case("bad-str", function() {
    x <- base_r; x[9] <- "  msg <- \"# changed literal\""
    commit_file("R/helper.R", x, "change string literal containing hash")
  })
  sha_grow <- make_case("bad-grow", function() {
    x <- append(base_r, "  # Block B line 2 added", after = 11)
    commit_file("R/helper.R", x, "lengthen comment block")
  })
  sha_inline <- make_case("bad-inline", function() {
    x <- base_r; x[10] <- "  y <- x + 1  # added inline comment"
    commit_file("R/helper.R", x, "add inline trailing comment")
  })
  sha_cross_hunk <- make_case("bad-cross-hunk", function() {
    ## Deletes 2 lines in Block A (net -1 total) while adding 1 line in Block B!
    x <- base_r[-c(7, 8)]
    x <- append(x, "  # Block B line 2 hidden growth", after = 9)
    commit_file("R/helper.R", x, "delete in block A while growing block B")
  })
  sha_non_r <- make_case("bad-non-r", function() {
    commit_file("man/helper.Rd", c("\\name{helper}", "\\title{Old}"), "seed Rd")
    commit_file("man/helper.Rd", c("\\name{helper}", "\\title{New}"), "edit Rd")
  })
  sha_added_r <- make_case("bad-added-r", function() {
    commit_file("R/new.R", c("# brand new file"), "add new R file")
  })
  sha_merge <- make_case("bad-merge", function() {
    g("checkout", "-q", "-b", "side-a", base_sha)
    commit_file("R/helper.R", base_r[-8], "side a")
    g("checkout", "-q", "-b", "side-b", base_sha)
    x <- base_r; x[11] <- "  # Block B side b"
    commit_file("R/helper.R", x, "side b")
    g("merge", "-q", "--no-ff", "side-a", "-m", "merge commit")
    trimws(g("rev-parse", "HEAD")[1])
  })

  has_prob <- function(sha, pat) {
    r <- run(sha, repo = d, quiet = TRUE)
    any(grepl(pat, r$problems, fixed = TRUE))
  }
  is_clean <- function(sha) {
    r <- run(sha, repo = d, quiet = TRUE)
    !length(r$problems) && length(r$files) >= 1L
  }

  defects <- c(
    "catches executable code change (AST differs)" =
      has_prob(sha_code, "executable code changed"),
    "catches string literal edit containing `#`" =
      has_prob(sha_str, "executable code changed"),
    "catches lengthened comment block" =
      has_prob(sha_grow, "comment hunk grew"),
    "catches inline trailing comment added to code line" =
      has_prob(sha_inline, "comment hunk grew"),
    "catches per-hunk growth disguised by deletions elsewhere" =
      has_prob(sha_cross_hunk, "comment hunk grew"),
    "catches modification to non-.R file (man/helper.Rd)" =
      has_prob(sha_non_r, "not an .R file"),
    "catches newly added .R file (status A)" =
      has_prob(sha_added_r, "file status is A"),
    "catches merge commit" =
      has_prob(sha_merge, "merge commit"),
    "catches root commit (0 parents)" =
      has_prob(base_sha, "root commit"),
    "catches nonexistent commit SHA" =
      has_prob("deadbeef0000", "Not a valid commit")
  )

  clean_cases <- c(
    "accepts deleting a comment line" = is_clean(sha_del),
    "accepts replacing comment and @noRd roxygen lines in place" = is_clean(sha_repl),
    "accepts shortening a comments-only .R file" = is_clean(sha_comments_only_file)
  )

  arg_cases <- c(
    "rejects option one hyphen off --self-test" =
      any(grepl("Unrecognised option: --selftest", argument_problems("--selftest"), fixed = TRUE)),
    "rejects --self-test combined with a commit argument" =
      any(grepl("--self-test takes no commit argument",
                argument_problems(c("--self-test", "HEAD")), fixed = TRUE)),
    "rejects missing commit argument" =
      any(grepl("Expected 1 commit SHA argument", argument_problems(character(0)), fixed = TRUE)),
    "accepts --self-test alone" = !length(argument_problems("--self-test")),
    "accepts single commit SHA" = !length(argument_problems("HEAD"))
  )

  cat("self-test: planted valid comment-only commits, defects, and argument checks\n")
  for (nm in names(defects)) {
    cat(sprintf("  [%s] %s\n", if (defects[[nm]]) " ok " else "MISS", nm))
  }
  for (nm in names(clean_cases)) {
    cat(sprintf("  [%s] %s\n", if (clean_cases[[nm]]) " ok " else "FALSE+", nm))
  }
  for (nm in names(arg_cases)) {
    cat(sprintf("  [%s] arguments: %s\n", if (arg_cases[[nm]]) " ok " else "WRONG", nm))
  }

  ok <- all(defects) && all(clean_cases) && all(arg_cases)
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

  sha <- args[!startsWith(args, "-")]
  res <- run(sha[1])
  quit(status = if (length(res$problems)) 1L else 0L)
}
