#!/usr/bin/env Rscript

# Checks that a git commit is strictly a comment-only R fix (identical AST, no documented
# help-text or NAMESPACE/Collate roxygen tag changes).
#
# Run from anywhere inside the package repo:  Rscript scripts/check-comment-commit.R <sha>
# Exit status 0 if <sha> modifies only existing .R/.r files, preserves the parsed AST with
# comments dropped, and leaves all documented roxygen blocks (non-@noRd `#'` blocks) and
# NAMESPACE/Collate/eval roxygen tags unchanged; 1 otherwise.
#
# Why this exists: SKILL.md used to send every review-round comment-fix commit through a
# subagent pass, turning prose cleanup into multi-round review spirals. For a review-round
# comment-only fix commit on a plain .R-source package, two mechanical properties settle
# whether a subagent code pass is owed: every touched file is a modified .R file whose AST
# parses identically with comments dropped, and no documented help text or NAMESPACE-affecting
# roxygen tag changed. Comment length is intentionally not restricted, because restoring a
# missing detail requested by a reviewer legitimately adds lines.
#
# Design: resolves the git repository top-level once (`git rev-parse --show-toplevel`) so
# invocations from subdirectories behave identically to the repo root, then inspects `<sha>`
# against its single parent `<sha>^`:
#   1. Rejects non-commits, root commits, merge commits, empty commits, file additions/
#      deletions/renames, mode-only commits (0 content diff hunks), and any file not ending
#      in `.R` / `.r` (so regenerated `man/*.Rd` or `NAMESPACE` fail loudly as not
#      comment-only and go to review). Uses `-c core.quotepath=false` so non-ASCII paths
#      are not C-quoted.
#   2. Reads `<sha>^:<path>` and `<sha>:<path>` (stripping trailing `\r` for CRLF files),
#      parses both with `keep.source = FALSE`, and requires `identical(as.list(old),
#      as.list(new))`, catching any change to executable code, string literals (including
#      `"# ..."` and raw strings), or syntax.
#   3. Parses both versions with `keep.source = TRUE`, locates real `COMMENT` tokens via
#      `getParseData()` (ignoring `#'` inside multiline string literals), groups contiguous
#      `#'` roxygen lines into blocks, and verifies that:
#      (a) all documented roxygen blocks (blocks lacking `@noRd`) are identical in text and
#          relative position across top-level expressions (catching help-text edits even when
#          `devtools::document()` has not regenerated `man/*.Rd`, as well as adding/removing
#          `@noRd`, splitting a documented block, or moving it to another object); and
#      (b) any NAMESPACE, Collate, or eval roxygen tags inside `@noRd` blocks (`@export*`,
#          `@S3method`, `@import*`, `@rawNamespace`, `@useDynLib`, `@include`, `@eval*`,
#          including multiline continuations) are identical.
#
# What this does not check:
#   - Whether the commit was actually requested by a review (apply this check only to
#     review-round comment-fix commits, not to a PR's initial implementation commits).
#   - `@inherit*` tags (same-file or cross-file) pulling prose from a `@noRd` helper block
#     into an exported help page.
#   - Generated / literate (`litr`) packages whose source is `.Rmd` and whose rebuild writes
#     `.Rmd`, `<pkg>/R/*.R`, `<pkg>/DESCRIPTION`, and `docs/*`: this script accepts `.R`/`.r`
#     files only, so it applies to plain `.R`-source packages.
#
# Run the negative control first: Rscript scripts/check-comment-commit.R --self-test
# It builds a throwaway git repo in tempdir() with valid comment-only commits (including
# lengthening comments / @noRd roxygen, CRLF, non-ASCII paths, lowercase `.r`, and `#'`
# inside a multiline string literal) and planted defects (code edits, string edits,
# documented help-text edits/additions/deletions, removing/adding `@noRd`, splitting or
# moving a documented block, NAMESPACE/Collate tags inside `@noRd` blocks, subdirectory runs,
# non-.R files, added files, mode-only commits, empty commits, merge/root commits, and bad
# CLI arguments).

git_run <- function(repo, args) {
  err_file <- tempfile("git-err-")
  on.exit(unlink(err_file), add = TRUE)
  quoted <- vapply(c("-C", repo, args), shQuote, character(1), USE.NAMES = FALSE)
  out <- suppressWarnings(
    system2("git", quoted, stdout = TRUE, stderr = err_file)
  )
  st <- attr(out, "status")
  err <- if (file.exists(err_file)) readLines(err_file, warn = FALSE) else character(0)
  list(status = if (is.null(st)) 0L else as.integer(st), out = out, err = err)
}

git_show_lines <- function(repo, rev_path) {
  r <- git_run(repo, c("show", rev_path))
  if (r$status != 0L) return(NULL)
  x <- sub("\r$", "", r$out, useBytes = TRUE)
  Encoding(x) <- "UTF-8"
  x
}

parse_ast <- function(lines) {
  tryCatch(
    list(ok = TRUE, expr = as.list(parse(text = lines, keep.source = FALSE))),
    error = function(e) list(ok = FALSE, msg = conditionMessage(e))
  )
}

NS_TAG_RE <- paste0(
  "^[[:space:]]*#+'[[:space:]]*@",
  "(export|exportClass|exportMethod|exportPattern|exportS3Method|S3method|",
  "import|importClassesFrom|importFrom|importMethodsFrom|",
  "rawNamespace|useDynLib|include|eval|evalRd|evalNamespace)",
  "([[:space:]]|$)"
)

roxygen_signature <- function(lines) {
  pd <- tryCatch(
    getParseData(parse(text = lines, keep.source = TRUE)),
    error = function(e) NULL
  )
  if (is.null(pd) || !nrow(pd)) {
    return(list(doc_blocks = list(), ns_tags = list()))
  }
  comment_lines <- sort(unique(pd$line1[pd$token == "COMMENT"]))
  rox_lines <- comment_lines[grepl("^[[:space:]]*#+'", lines[comment_lines])]
  if (!length(rox_lines)) {
    return(list(doc_blocks = list(), ns_tags = list()))
  }

  top_exprs <- pd[pd$parent == 0L & pd$token != "COMMENT", , drop = FALSE]

  grp <- cumsum(c(TRUE, diff(rox_lines) != 1L))
  blocks <- split(rox_lines, grp)

  doc_blocks <- list()
  ns_tags <- list()
  for (bl in blocks) {
    txt <- lines[bl]
    anchor <- c(sum(top_exprs$line1 <= bl[1]), sum(top_exprs$line2 < bl[1]))
    has_nord <- any(grepl("^[[:space:]]*#+'[[:space:]]*@noRd([[:space:]]|$)", txt))
    if (!has_nord) {
      doc_blocks[[length(doc_blocks) + 1L]] <- list(anchor = anchor, lines = txt)
    } else {
      ns_lines <- character(0)
      in_ns <- FALSE
      for (ln in txt) {
        if (grepl(NS_TAG_RE, ln)) {
          in_ns <- TRUE
        } else if (grepl("^[[:space:]]*#+'[[:space:]]*@[A-Za-z]", ln)) {
          in_ns <- FALSE
        }
        if (in_ns) ns_lines <- c(ns_lines, ln)
      }
      if (length(ns_lines)) {
        ns_tags[[length(ns_tags) + 1L]] <- list(anchor = anchor, lines = ns_lines)
      }
    }
  }
  list(doc_blocks = doc_blocks, ns_tags = ns_tags)
}

check_commit <- function(sha, repo = ".") {
  problems <- character(0)
  add <- function(msg) problems <<- c(problems, msg)

  top_res <- git_run(repo, c("rev-parse", "--show-toplevel"))
  if (top_res$status != 0L || !length(top_res$out)) {
    return(list(problems = sprintf("Not inside a git repository: %s", repo),
                files = character(0)))
  }
  top <- trimws(top_res$out[1])

  rev <- git_run(top, c("rev-parse", "--verify", "--quiet", paste0(sha, "^{commit}")))
  if (rev$status != 0L || !length(rev$out)) {
    return(list(problems = sprintf("Not a valid commit: %s", sha), files = character(0)))
  }
  full_sha <- trimws(rev$out[1])

  par <- git_run(top, c("rev-list", "--parents", "-n", "1", full_sha))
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

  ns <- git_run(top, c("-c", "core.quotepath=false", "diff-tree", "--no-commit-id",
                       "--name-status", "-r", "--no-renames", full_sha))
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
    old_lines <- git_show_lines(top, paste0(parent_sha, ":", path))
    new_lines <- git_show_lines(top, paste0(full_sha, ":", path))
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

    diff_res <- git_run(top, c("diff", "--no-ext-diff", "--no-color", "-U0",
                               parent_sha, full_sha, "--", path))
    if (diff_res$status != 0L) {
      add(sprintf("%s  could not compute unified-0 diff", path))
      next
    }
    if (!any(grepl("^@@ -[0-9]+", diff_res$out))) {
      add(sprintf("%s  no content diff hunks (mode-only or empty diff)", path))
      next
    }

    old_rox <- roxygen_signature(old_lines)
    new_rox <- roxygen_signature(new_lines)
    if (!identical(old_rox$doc_blocks, new_rox$doc_blocks)) {
      add(sprintf("%s  documented roxygen help text changed (non-@noRd #' block)", path))
    }
    if (!identical(old_rox$ns_tags, new_rox$ns_tags)) {
      add(sprintf("%s  roxygen NAMESPACE/Collate/eval tag changed inside @noRd block", path))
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
      cat(sprintf(
        "OK: %s is comment-only across %d .R file(s) (identical AST, no documented help-text or NAMESPACE tag edits).\n",
        sha, length(r$files)
      ))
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
## Builds a real temporary git repo and verifies valid comment-only commits and
## every planted defect class (including subdirectory runs, CRLF, and non-ASCII paths).
self_test <- function() {
  d <- file.path(tempdir(), "check-comment-commit-selftest")
  unlink(d, recursive = TRUE); dir.create(d, showWarnings = FALSE)
  dir.create(file.path(d, "R"), showWarnings = FALSE)
  dir.create(file.path(d, "man"), showWarnings = FALSE)

  g <- function(...) {
    r <- git_run(d, c(...))
    if (r$status != 0L) stop("git failed in self-test: ", paste(c(r$out, r$err), collapse = "\n"))
    r$out
  }
  commit_file <- function(rel, lines, msg, sep = "\n") {
    con <- file(file.path(d, rel), open = "wb")
    writeChar(paste0(paste(lines, collapse = sep), sep), con, eos = NULL, useBytes = TRUE)
    close(con)
    g("add", rel)
    g("commit", "-m", msg)
    trimws(g("rev-parse", "HEAD")[1])
  }

  g("init", "-q", "-b", "main")
  g("config", "user.name", "Test")
  g("config", "user.email", "test@example.com")
  g("config", "commit.gpgsign", "false")
  g("config", "core.quotepath", "true")

  base_r <- c(
    "#' Exported estimator",
    "#' @param x Numeric vector.",
    "#' @return Numeric vector.",
    "#' @export",
    "est <- function(x) {",
    "  .helper(x)",
    "}",
    "",
    "#' Internal helper",
    "#' @param x Numeric vector.",
    "#' @importFrom stats",
    "#'   median",
    "#' @keywords internal",
    "#' @noRd",
    ".helper <- function(x) {",
    "  # Block A line 1",
    "  # Block A line 2",
    "  msg <- \"# literal hash",
    "#' not a roxygen block\"",
    "  y <- x + 1",
    "  # Block B line 1",
    "  y * 2",
    "}"
  )
  base_sha <- commit_file("R/helper.R", base_r, "base")

  make_case <- function(branch, setup_fn) {
    g("checkout", "-q", "-b", branch, base_sha)
    sha <- setup_fn()
    g("checkout", "-q", "main")
    sha
  }

  ## Valid commits (must pass with 0 problems).
  sha_del <- make_case("ok-del", function() {
    commit_file("R/helper.R", base_r[-17], "delete one comment line")
  })
  sha_repl <- make_case("ok-repl", function() {
    x <- base_r
    x[10] <- "#' @param x Finite numeric vector."
    x[21] <- "  # Block B revised in place"
    commit_file("R/helper.R", x, "replace @noRd roxygen and comment in place")
  })
  sha_grow_comment <- make_case("ok-grow-comment", function() {
    x <- append(base_r, "  # Block B line 2 restored per review", after = 21)
    commit_file("R/helper.R", x, "lengthen plain comment block per review")
  })
  sha_grow_nord <- make_case("ok-grow-nord", function() {
    x <- append(base_r, "#' @details Restored invariant note.", after = 10)
    commit_file("R/helper.R", x, "lengthen @noRd roxygen block per review")
  })
  sha_inline <- make_case("ok-inline", function() {
    x <- base_r; x[20] <- "  y <- x + 1  # clarified unit offset"
    commit_file("R/helper.R", x, "add inline trailing comment")
  })
  sha_blank_above <- make_case("ok-blank-above", function() {
    x <- append(base_r, "", after = 20)
    commit_file("R/helper.R", x, "insert blank line above plain comment")
  })
  sha_comments_only_file <- make_case("ok-comments-only", function() {
    commit_file("R/only_comments.R", c("# header 1", "# header 2"), "seed comment file")
    commit_file("R/only_comments.R", c("# header 1 revised"), "edit comment-only file")
  })
  sha_crlf_ok <- make_case("ok-crlf", function() {
    commit_file("R/crlf.R", c("# old", "f <- function(x) x + 1"), "seed crlf", sep = "\r\n")
    commit_file("R/crlf.R", c("# old", "# added", "f <- function(x) x + 1"),
                "edit crlf", sep = "\r\n")
  })
  sha_nonascii_ok <- make_case("ok-nonascii", function() {
    rel <- "R/caf\u00e9.R"
    commit_file(rel, c("# old", "g <- function(x) x"), "seed non-ascii path")
    commit_file(rel, c("# new", "g <- function(x) x"), "edit non-ascii path")
  })
  sha_lower_r_ok <- make_case("ok-lower-r", function() {
    commit_file("R/lower.r", c("# old", "h <- function(x) x"), "seed lowercase .r")
    commit_file("R/lower.r", c("# new", "h <- function(x) x"), "edit lowercase .r")
  })

  ## Defect commits (must fail with specific messages).
  sha_code <- make_case("bad-code", function() {
    x <- base_r; x[20] <- "  y <- x + 2"
    commit_file("R/helper.R", x, "change executable code")
  })
  sha_str <- make_case("bad-str", function() {
    x <- base_r; x[18] <- "  msg <- \"# changed literal"
    commit_file("R/helper.R", x, "change string literal containing hash")
  })
  sha_doc_edit <- make_case("bad-doc-edit", function() {
    x <- base_r; x[2] <- "#' @param x Non-empty numeric vector."
    commit_file("R/helper.R", x, "edit exported help text")
  })
  sha_doc_add <- make_case("bad-doc-add", function() {
    x <- append(base_r, "#' @details Extra help sentence.", after = 3)
    commit_file("R/helper.R", x, "add sentence to exported help text")
  })
  sha_doc_del <- make_case("bad-doc-del", function() {
    commit_file("R/helper.R", base_r[-3], "delete line from exported help text")
  })
  sha_doc_new_block <- make_case("bad-doc-new-block", function() {
    x <- append(base_r, c("#' Undocumented helper turned documented", ""), after = 7)
    commit_file("R/helper.R", x, "add new non-@noRd roxygen block")
  })
  sha_drop_nord <- make_case("bad-drop-nord", function() {
    commit_file("R/helper.R", base_r[-14], "remove @noRd making internal block documented")
  })
  sha_add_nord <- make_case("bad-add-nord", function() {
    x <- append(base_r, "#' @noRd", after = 4)
    commit_file("R/helper.R", x, "add @noRd to previously documented block")
  })
  sha_split_doc <- make_case("bad-split-doc", function() {
    x <- append(base_r, "", after = 2)
    commit_file("R/helper.R", x, "split documented roxygen block with blank line")
  })
  sha_move_doc <- make_case("bad-move-doc", function() {
    doc <- base_r[1:4]
    rest <- base_r[-(1:4)]
    x <- c(rest, "", doc)
    commit_file("R/helper.R", x, "move documented roxygen block past code")
  })
  sha_move_doc_into_body <- make_case("bad-move-doc-into-body", function() {
    f1_f2 <- c(
      "f1 <- function(x) {",
      "  x + 1",
      "}",
      "",
      "#' Exported f2",
      "#' @export",
      "f2 <- function(x) x * 2"
    )
    commit_file("R/two.R", f1_f2, "seed two functions")
    moved <- c(
      "f1 <- function(x) {",
      "#' Exported f2",
      "#' @export",
      "  x + 1",
      "}",
      "",
      "f2 <- function(x) x * 2"
    )
    commit_file("R/two.R", moved, "move documented roxygen flush-left into f1 body")
  })
  sha_multi_hash_doc <- make_case("bad-multi-hash-doc", function() {
    commit_file("R/ess.R", c("##' Exported ESS title", "##' @export", "e <- function() 1"),
                "seed multi-hash roxygen")
    commit_file("R/ess.R", c("##' Changed ESS title", "##' @export", "e <- function() 1"),
                "edit multi-hash roxygen help text")
  })
  sha_ns_tag <- make_case("bad-ns-tag", function() {
    x <- base_r; x[12] <- "#'   mean"
    commit_file("R/helper.R", x, "edit multiline @importFrom inside @noRd block")
  })
  sha_ns_add <- make_case("bad-ns-add", function() {
    x <- append(base_r, "#' @export", after = 13)
    commit_file("R/helper.R", x, "add @export inside @noRd block")
  })
  sha_move_ns <- make_case("bad-move-ns", function() {
    nord_blk <- base_r[9:14]
    rest <- base_r[-(9:14)]
    x <- c(rest, "", nord_blk)
    commit_file("R/helper.R", x, "move @noRd block carrying @importFrom past code")
  })
  sha_crlf_doc <- make_case("bad-crlf-doc", function() {
    commit_file("R/crlf2.R", c("#' Old title", "f <- function(x) x + 1"),
                "seed crlf2", sep = "\r\n")
    commit_file("R/crlf2.R", c("#' New title", "f <- function(x) x + 1"),
                "edit crlf2 doc", sep = "\r\n")
  })
  sha_non_r <- make_case("bad-non-r", function() {
    commit_file("man/helper.Rd", c("\\name{helper}", "\\title{Old}"), "seed Rd")
    commit_file("man/helper.Rd", c("\\name{helper}", "\\title{New}"), "edit Rd")
  })
  sha_added_r <- make_case("bad-added-r", function() {
    commit_file("R/new.R", c("# brand new file"), "add new R file")
  })
  sha_mode_only <- make_case("bad-mode-only", function() {
    Sys.chmod(file.path(d, "R/helper.R"), mode = "0755")
    g("add", "R/helper.R")
    g("commit", "-m", "chmod only")
    trimws(g("rev-parse", "HEAD")[1])
  })
  sha_empty <- make_case("bad-empty", function() {
    g("commit", "--allow-empty", "-m", "empty commit")
    trimws(g("rev-parse", "HEAD")[1])
  })
  sha_merge <- make_case("bad-merge", function() {
    g("checkout", "-q", "-b", "side-a", base_sha)
    commit_file("R/helper.R", base_r[-17], "side a")
    g("checkout", "-q", "-b", "side-b", base_sha)
    x <- base_r; x[21] <- "  # Block B side b"
    commit_file("R/helper.R", x, "side b")
    g("merge", "-q", "--no-ff", "side-a", "-m", "merge commit")
    trimws(g("rev-parse", "HEAD")[1])
  })

  has_prob <- function(sha, pat, repo_dir = d) {
    r <- run(sha, repo = repo_dir, quiet = TRUE)
    any(grepl(pat, r$problems, fixed = TRUE))
  }
  is_clean <- function(sha, repo_dir = d) {
    r <- run(sha, repo = repo_dir, quiet = TRUE)
    !length(r$problems) && length(r$files) >= 1L
  }

  defects <- c(
    "catches executable code change (AST differs)" =
      has_prob(sha_code, "executable code changed"),
    "catches string literal edit containing `#`" =
      has_prob(sha_str, "executable code changed"),
    "catches edit to exported roxygen help text" =
      has_prob(sha_doc_edit, "documented roxygen help text changed"),
    "catches added line in exported roxygen help text" =
      has_prob(sha_doc_add, "documented roxygen help text changed"),
    "catches deleted line in exported roxygen help text" =
      has_prob(sha_doc_del, "documented roxygen help text changed"),
    "catches brand-new non-@noRd roxygen block" =
      has_prob(sha_doc_new_block, "documented roxygen help text changed"),
    "catches removing @noRd from an internal block" =
      has_prob(sha_drop_nord, "documented roxygen help text changed"),
    "catches adding @noRd to a documented block" =
      has_prob(sha_add_nord, "documented roxygen help text changed"),
    "catches splitting a documented roxygen block" =
      has_prob(sha_split_doc, "documented roxygen help text changed"),
    "catches moving a documented roxygen block across code" =
      has_prob(sha_move_doc, "documented roxygen help text changed"),
    "catches moving a documented roxygen block flush-left into a function body" =
      has_prob(sha_move_doc_into_body, "documented roxygen help text changed"),
    "catches edit to multi-hash (##') exported roxygen help text" =
      has_prob(sha_multi_hash_doc, "documented roxygen help text changed"),
    "catches editing multiline @importFrom inside @noRd block" =
      has_prob(sha_ns_tag, "NAMESPACE/Collate/eval tag changed"),
    "catches adding @export inside @noRd block" =
      has_prob(sha_ns_add, "NAMESPACE/Collate/eval tag changed"),
    "catches moving an @noRd block carrying @importFrom past code" =
      has_prob(sha_move_ns, "NAMESPACE/Collate/eval tag changed"),
    "catches documented help-text edit when invoked from a subdirectory (R/)" =
      has_prob(sha_doc_edit, "documented roxygen help text changed", repo_dir = file.path(d, "R")),
    "catches CRLF documented help-text edit" =
      has_prob(sha_crlf_doc, "documented roxygen help text changed"),
    "catches modification to non-.R file (man/helper.Rd)" =
      has_prob(sha_non_r, "not an .R file"),
    "catches newly added .R file (status A)" =
      has_prob(sha_added_r, "file status is A"),
    "catches mode-only commit (0 content diff hunks)" =
      has_prob(sha_mode_only, "no content diff hunks"),
    "catches empty commit (0 files)" =
      has_prob(sha_empty, "empty commit"),
    "catches merge commit" =
      has_prob(sha_merge, "merge commit"),
    "catches root commit (0 parents)" =
      has_prob(base_sha, "root commit"),
    "catches nonexistent commit SHA" =
      has_prob("deadbeef0000", "Not a valid commit")
  )

  clean_cases <- c(
    "ignores `#'` inside a multiline string literal when extracting doc blocks" =
      length(roxygen_signature(base_r)$doc_blocks) == 1L,
    "accepts deleting a plain comment line" = is_clean(sha_del),
    "accepts replacing plain comment and @noRd roxygen lines in place" = is_clean(sha_repl),
    "accepts lengthening a plain comment block (restoring requested detail)" =
      is_clean(sha_grow_comment),
    "accepts lengthening an @noRd roxygen block (restoring requested detail)" =
      is_clean(sha_grow_nord),
    "accepts adding an inline trailing `#` comment" = is_clean(sha_inline),
    "accepts inserting blank line above a plain comment" = is_clean(sha_blank_above),
    "accepts editing a comments-only .R file" = is_clean(sha_comments_only_file),
    "accepts valid CRLF comment-only edit (including growth)" = is_clean(sha_crlf_ok),
    "accepts valid edit on non-ASCII filename under core.quotepath=true" =
      is_clean(sha_nonascii_ok),
    "accepts valid edit on lowercase .r file" = is_clean(sha_lower_r_ok)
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
