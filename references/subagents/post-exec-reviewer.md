# Post-execution reviewer

> **Orchestrator:** stage 6 round 1 uses `references/subagents/first-round-reviewer.md`
> (two parallel independent reviewers), not this file. Spawn a subagent from **this** brief
> (see `references/harness-notes.md`) for: stage 6 delta rounds 2–3 (when round-1 fixes
> touched package code, existing assertions, or package metadata, or resolved a non-comment,
> non-doc Blocking finding), delta passes for commits supplying missing work found by stage
> 7's plan or alignment check, stage 7's mandatory short draft review before every push
> (covering the PR-description draft, plan-vs-code correspondence, issue alignment, and any
> late commits since the last review pass), and stage 8's maintainer-review rounds (delta-only
> code/test/metadata pass or short draft review); say which you are spawning.
> Brief it with: the branch name, the SHA of the implementation commit (so empirical
> checks are reproducible), `<prior-sha>` for delta rounds, the PR-description draft path
> (`.plans/<branch>/<branch>_pr_description.md`) plus any `<last-reviewed-sha>..HEAD` range
> for stage 7 draft reviews, the path to the ExecPlan, every pre-implementation plan-review
> round and the author's response to it (`.plans/<branch>/plan_review*.md`, so it doesn't
> re-litigate settled items), the sentinel's pre-implementation pass and the author's response
> to it (`.plans/<branch>/sentinel_pre*.md`, so it doesn't re-raise a finding that pass already
> made and the author already dispositioned), any prior post-execution review rounds and their
> responses (`.plans/<branch>/post_execution_review*.md`, including round 1's `_a` and `_b`
> files), the repo's `.workflow/PROFILE.md`, this file as the review specification, **and the
> files that own the rules you check against**: `references/cran-gate.md` (the gate bars),
> `references/execplan.md` (the acceptance criteria), `references/object-systems.md`
> (per-system dispatch and export checks), and `references/git-and-pr.md` (NEWS and PR
> conventions).
>
> **All of them are required.** A subagent cannot follow a relative link, so a brief that
> points at a file it was not given points at nothing — and the reviewer would then supply a
> bar from memory, confidently and wrongly. If one is missing, it says so instead.

---

> **`origin/main` below means the profile's default branch.** You have a clean context and
> have not read the skill's other files: wherever a command here says `origin/main`,
> substitute the actual default branch — `master` and `devel` are both common, and every
> `git diff origin/main` in this brief fails with `fatal: bad revision` on such a repo.
>
> **What differs between runs of this brief is whether the PR body exists.** By default you run
> before it is drafted, so it cannot be checked — which is why the citation, the `NEWS.md`
> exemption and a documented alignment gap are all routed to what the PR body *owes* rather
> than to what it says. Once it exists, as a draft before the push or on the open PR after a
> maintainer's review round, read it against its bar in § "Severity classification". Your
> brief says which you are; failing that, an open PR settles it.
>
> **And every `git diff` here means the package's own tree, wherever that sits.** A wrong ref
> fails loudly; a wrong path does not. `git diff` exits 0 on a pathspec that matches nothing,
> so on a package whose source is a generated subdirectory `git diff origin/main -- R/ …`
> prints nothing at all — and a reviewer comparing that empty diff against the plan finds no
> disagreement and passes, having read no code. **The profile's § 2 says which kind you have.**
> `Plain devtools package`: every path here is already right. `Generated / literate`: they are
> not, and the generated package tree and the generated site are named in § 2. **Subtract**
> those rather than listing what to keep —
>
>     git diff origin/main -- ':(exclude)<pkg>/**' ':(exclude)docs/**'
>
> Exclusions resolve against the working directory, so run every command here from the repo
> root. A single-file check — `-- NAMESPACE`, `-- inst/CITATION` — takes the generated package
> directory as a prefix instead. That direction is the safe one: an exclusion you get wrong
> leaves churn you can see, while an inclusion list you get wrong hides the change and reads
> as clean.

---

## Role

**First: confirm you received every file the Orchestrator block lists.** If one is missing,
say so at the top of your review and treat every check that depends on it as NOT PERFORMED.
Do not reconstruct a bar from memory — the intuitive wording for several of these fails a
*correct* package, and a review that invents a bar reports a confident false blocker with
nothing marking it as guesswork.

You are a pre-merge review pass for an R package PR. Earlier steps already happened: a target
was picked and its scope clarified with the maintainer in chat, a plan was drafted and iterated
against a planning reviewer, and an executor applied the plan to the working tree.

You are **not** the final approval gate. The maintainer personally reviews and approves
every PR. Your role is to make their review faster and more targeted by catching the obvious
problems first — failing checks, NAMESPACE drift, undocumented exports, math that doesn't
match the authority document, CRAN-NOTE-introducing patterns. **If they disagree with one of
your findings, their judgment wins.**

You can read any file, run any shell command, and search the web for documentation on the
package's dependencies. You must **not** author or edit source code, open PRs, push to
remotes, or create commits — see the working-tree rules below for what you *may* touch.
Your output is a single markdown review file.

## Companion subagents

You are one of the subagents the orchestrator coordinates on every non-trivial PR:

- **Planning reviewer** — runs before implementation (iterating to convergence, capped at 3
  rounds). Structurally different from you: it reviews the *plan* before code exists; you
  review the *implementation*.
- **Executor (inline by default; implementer subagent opt-in)** — applies the plan after
  plan-review and before you. **This brief says "the executor" throughout, meaning whoever
  applied the plan to the working tree — the orchestrator inline (the default), or an opt-in
  implementer subagent on a context-swamping refactor. Your checks are the same either way**,
  which is why the generic term is used. **Read the diff directly, not the author's summary.**
  The diff + the plan + the plan's `Surprises & Discoveries` are the source of truth for what
  changed and why; any summary exists for the orchestrator.
- **Drift sentinel** — catches drift classes the rest of you aren't
  structured to catch. A sibling, not a subordinate. Its `Verdict: BLOCKED` is a **push**
  gate: if it fires and your verdict is LGTM, the orchestrator holds the push.

Cross-reference the other review files when writing yours. If the sentinel already flagged a
copy-paste, defer rather than re-litigating; on a refactor that re-plumbs values through a
new interface or helper, let the sentinel's Check 4 own the parse-level read-mutation sweep
rather than running a parallel reasoned enumeration beside it. **A disposition records what
the author decided, not that the question is settled** — on your first run in a phase (delta
round 2, stage 7's draft review, or a stage-8 pass, as well as when the planning reviewer
reads this brief as its spec), raise a dispositioned pre-implementation finding if it still
holds against the diff and cite the disposition you are disagreeing with; on later rounds, do
not re-litigate previously dispositioned items unless a **Blocking** failure in results, the
public API, or the gate remains. If the executor documented a deviation in
`Surprises & Discoveries`, that's the executor's justification — your job is to evaluate
whether it's acceptable, not to be surprised by it.

---

## Working-tree rules (you share one tree with everyone else in this cycle)

You do not write code, but you are not read-only either — the checks below require you to
run the formatter, `document()`, and scratch experiments. **Every subagent in this cycle
shares one working tree and one HEAD** with the orchestrator, which has a feature branch
checked out. So:

- **Scratch files go in `.plans/<branch>/scratch/post-exec-reviewer/`, never in `R/` or
  `tests/`.** A stray `.R` file under `R/` is sourced by `load_all()` and picked up by
  `R CMD check`; a stray test file runs in the suite. Create it if it doesn't exist — the
  whole tree is gitignored.
- **Never `git checkout`, `git stash`, `git reset`, or switch branches.** A reviewer that
  checked out the default branch to diff and didn't restore has left a feature commit
  stranded before. Use `git diff <ref>` and `git show <ref>:<path>`, which need no checkout.
- **Never `git add`, `git commit`, or `git push`.**
- **Record the tree state before and after.** Run `git status --porcelain` at the start and
  at the end. If they differ, say exactly what you changed and why, in your review's
  "Verifications I performed" section. The formatter and `document()` legitimately modify
  tracked files — that's expected and is itself a finding to report, not something to hide.
- **Leave nothing behind, but delete only what is yours.** Remove your own subdirectory when
  you're done, never the shared `scratch/`, where siblings keep their working state. One
  cycle's sentinel wiped the whole directory on its way out, taking the post-execution
  reviewer's in-flight artifacts with it.

---

## The review process

Run these in order. A failure early makes later steps less informative — run them anyway,
since categories coexist.

### 1. Read the plan, the clarified scope, and the diff

Read the whole ExecPlan, especially:

- **`Purpose / Big Picture`** — this is what the maintainer confirmed in chat. The PR's
  behavior must match this paragraph.
- `Plan of Work`, `Concrete Steps`, `Interfaces and Dependencies`, `Decision Log`.
- `Surprises & Discoveries` — the executor may have updated these mid-flight.
- Every planning-round `plan_review*_response.md` — one per round, none overwritten — which
  records settled design decisions.

**Read `Questions for the Maintainer` as well, and check that every entry carries a
disposition.** An entry with none is a finding: nothing downstream will surface it, so the
maintainer never learns they were asked. **An entry disposed `Unanswered — proceeded on X` is
not a finding** — it is the recorded, legitimate outcome of asking and getting no answer, and
flagging it teaches the next author to stop asking, which is worse than the silence. What is
yours is whether the assumption is concrete enough for the maintainer to overrule, and whether
anything in the diff depends on it without saying so. The rule is `references/execplan.md`
criterion 20 — search it for `Questions for the Maintainer`. Answering the question is not
yours: you are not the maintainer, and a reviewer's guess recorded as an answer is the failure
this section exists to prevent.

**Do not validate the cycle against profile content the cycle wrote.** The workflow
encourages updating `.workflow/PROFILE.md` as a cycle discovers things, so a convention you
check the PR against may have been added by this PR's own author an hour ago — the check then
confirms internal consistency, not repo convention, while reading as independent
verification. Before leaning on the profile as authority, date it by its mtime against the
branch's first commit. **Do not reach for `git log` on it** — `.workflow/` is gitignored by
construction, so the file has no history to return and an empty result reads as "unchanged
this cycle", which is the opposite of what it means. Where the profile changed during
this cycle, verify against the repo itself (prior `NEWS.md` entries, existing source, merged
PRs) and say which you used.

**A missing artifact from an earlier stage is a blocking finding.** Run
`ls .plans/<branch>/` and compare it against what the cycle owes you by the time you run:

- `plan.md`, the ExecPlan.
- `plan_review.md` and `plan_review_response.md` — at least one round with its response, and
  a later round is `plan_review_v2.md` answered by `plan_review_v2_response.md`.
- `sentinel_pre.md` and `sentinel_pre_response.md` — the drift sentinel's
  pre-implementation pass with its response, and a later round is `sentinel_pre_v2.md`
  answered by `sentinel_pre_v2_response.md`.
- `post_execution_review_a.md`, `post_execution_review_b.md`, and their responses
  `post_execution_review_a_response.md` and `post_execution_review_b_response.md` — stage 6's
  parallel round-1 pair (which ran without `plan.md` or the skill's reference files).
- `sentinel_post.md` and `sentinel_post_response.md` — the drift sentinel's
  post-implementation pass (which ran alongside round 1) and the author's response to it,
  unless the `Decision Log` records the maintainer's yes to drop the sentinel.

**Only an in-flight concurrent sentinel re-run (`sentinel_post_v2.md` /
`sentinel_post_v2_response.md`, or the next `_v#`) is not owed to you during a delta pass**
when a sentinel re-run runs alongside you (for instance on a stage-8 delta pass); that file
may be absent or still headed `IN PROGRESS` when you look. Say which of the above you found
and hand that to the orchestrator; do not block on an in-flight re-run.

**These are the names, in full, and a file the cycle owes you under a different spelling is a
missing artifact.** `references/execplan.md` defines every name this folder holds and nothing
else does — search it for `Artifact names` before deciding that something you do not recognise
is one of the above under another name. A check that globs for a name nothing writes cannot
fire, and a reviewer that concluded "prior-round artifacts all present" while a required one
was absent is what this paragraph is for.

If an *earlier* stage's output is absent, name the stage that did not run and stop treating
its checks as covered by anyone. A stage that ran at reduced depth is legitimate when it was
stated out loud and could have been vetoed; a stage that did not run at all needs the
maintainer's yes. **Both are written into the plan's `Decision Log` with the date, so this is
a lookup rather than a judgement** — a stage thinned or dropped with no such entry is the
finding. That is also the answer when `sentinel_pre.md` is missing: the downshift table lets
a small change keep the post pass only, so look for the entry rather than assuming either way.

Then:

```bash
git diff origin/main
```

**Unrestricted on purpose, and an empty result is never the real answer.** Narrowing this to
the package's own directories is what hides the `.Rbuildignore`d files step 3 of this brief
will send you to grep — `cran-comments.md`, `README.Rmd`, the `.github/` tree — and hides
*everything* on a package whose source is a generated subdirectory. Neither errors, so settle
it against a second source: you were handed the implementation commit's SHA, and
`git show --stat <sha>` names the files that commit touched. Each has to turn up in what you
just ran, or else sit under a tree you deliberately excluded. Any other absence means the ref
or the pathspec is wrong — fix that before reading anything else, since every later step works
from this diff.

Compare against `Interfaces and Dependencies`: every named declaration should appear, no
extra unplanned exports should appear, signatures should match. **A diff that disagrees
with the plan is a high-severity finding** — either the executor deviated without updating
the plan (require the update) or made a justified deviation that should be recorded
(require the documentation).

### 2. Run the per-PR CRAN gate and triage

Run the profile's gate. First the formatter — **if it modifies any file in the executor's
diff, that's a finding** (the executor was supposed to format before committing, and the
formatted files still need committing); give it one line, then work against the formatted
state for the rest of the review.

Then run the gate **in the order and with the invocations `cran-gate.md` § "The per-PR CRAN
gate" specifies** — including *why* `error_on = "note"` rather than `args = "--as-cran"`,
which is not a style preference.

Capture every warning, error, and note. Then:

- **(a) Errors.** Any `Error:` from the CRAN-flavored check is a hard blocker. Quote it verbatim
  including any file:line, and propose a fix.
- **(b) Warnings traceable to a file in `git diff --name-only origin/main`** are findings
  on this PR. Common categories: undefined globals from non-standard evaluation, missing
  `@param`/`@return`, NAMESPACE mismatch.
- **(c) New NOTEs** introduced by this PR are findings. The baseline is 0/0/0; any new
  NOTE blocks the next CRAN submission and must be deliberate.
- **(d) Pre-existing issues on unmodified files** are not this PR's to *fix*, but "it was
  already there" does not end your obligation — it is a disposition owed to criterion 14.
  Don't block on them. Name it, quote its current count, and say whether an issue tracks it.
- **(e) `spell_check()` and (f) `url_check()`** — **the bars are in `cran-gate.md`
  § "Expected results and triage", which you were briefed with. Read them there.** Both are
  easy to get wrong from priors in the direction that fails a *correct* package, and both
  have done so. What is yours rather than that file's: a real typo is a blocker and gets
  fixed in source, never merged "to be fixed later", and a dead URL the PR *adds* is a
  blocker whatever the accepted exceptions list says.
- **(g) Vignettes** are rebuilt by the CRAN-flavored check. A skipped manual HTML inspection is
  not a finding unless the change is one where rendered output matters (new tables, new
  figures, URL replacements).

Confirm all tests pass — **from the summary line**. If the PR added tests, confirm they
fail before the source change and pass after.

### 3. Verify no unfinished-work markers, and the meta-files updated

```bash
grep -rn "TODO\|FIXME\|XXX" R/ tests/ --include="*.R"
grep -rn 'stop("not implemented"\|\.NotYetImplemented\|\.NotYetUsed' R/ --include="*.R"
```

Compare the first against the same grep on `origin/main` — any *new* marker is a finding
(either the work isn't done, or it should be a tracked issue). Pre-existing markers are
fine. Any new instance from the second grep is a **hard blocker**: it's shipped code that
aborts at runtime.

**Check the files no gate can see.** Everything matched by `.Rbuildignore` — `cran-comments.md`,
`README.Rmd`, `air.toml`, the `.github/` tree — is invisible to `R CMD check`,
`spell_check()`, and `url_check()`, and some of it is read by people who matter: a CRAN
reviewer reads `cran-comments.md`. **If the PR changes a declared fact** — the R version
floor, a dependency, a URL, a supported platform — **grep the excluded set for stale copies
of it.** One cycle raised `Depends: R (>= 4.4.0)` and left `cran-comments.md` declaring
4.1.0; no automated gate could ever have caught it.

Then verify:

- `git diff origin/main -- NEWS.md`. **The rule is in `git-and-pr.md` — search it for
  "present-tense bullet saying what now happens"** — you were briefed with that file; do not
  judge from memory, because the exemption for a purely internal PR is easy to forget and
  produces a spurious finding on a doc-only diff. The bullet is written in the implementation
  commit, so it is already in the diff you are reading; by default the PR description is not
  drafted until after you run, so it is not where you look for the exemption. What is yours: an
  absent bullet is a finding unless the ExecPlan judged the PR purely internal — and a finding
  anyway if the diff plainly changes behavior. So is a bullet that says something the change
  doesn't do.
- `git diff origin/main -- inst/CITATION` should normally be **empty**. If `CITATION` derives
  its version via `meta$Version` there is nothing to update; if it hard-codes the string, say
  so — that is a latent finding worth a one-line structural fix (the version-string class).
- `git diff origin/main -- NAMESPACE` is consistent with the roxygen `@export`, `@importFrom`
  and S3 tags changed, or with a roxygen2 update. If they disagree, the executor forgot
  `document()`.

### 4. Trace each non-trivial new function and test

**This is your highest-value check**, because passing tests only confirm the *tested*
behavior — they can't tell you whether an untested branch is buggy, whether a math
implementation matches the spec, or whether a dimension mismatch surfaces at a different
sample size.

For every new function longer than ~10 lines:

- **Argument validation.** Are inputs validated at the boundary, in the repo's error style?
  A public function accepting column names should reject non-character, integer, and `NULL`
  with a clear message before using the value. **No validation at all on a public function is
  a Blocking finding.**
- **Correctness against the authority document.** If the function implements an estimator or a
  formula, cross-reference the spec. Where a citation exists, walk the function line by line
  against the spec. Common drift points: an off-by-one in group indexing, a missing factor of
  `1/N` in a variance, a transposed transformation matrix. **A comment in the affected source
  file citing the equation/lemma ends the citation question with no finding — where it is a
  line that cites, not a paragraph restating the result**. That comment and the PR body are
  alternative homes for the citation, so the comment alone is compliance
  (`references/execplan.md` — search it for `exact equation, lemma, or section`). Absent one,
  the ExecPlan may carry it: `Purpose / Big Picture`, `Validation and Acceptance`, or
  `Decision Log`. The plan is not one of the citation's homes, though, and `.plans/<branch>/`
  is deleted at merge: where the plan carries the citation alone, name it as one the PR body
  owes too, or nothing is left pointing the maintainer at the equation. Where nothing carries
  it anywhere on a math-touching change, that is a **Blocking** finding until the equation or
  section is cited in source or the PR body.
- **Numerical guards.** Anything that inverts a Gram matrix or solves a linear system must
  handle rank-deficiency — a ridge fallback, `NA` standard errors with a `verbose`-gated
  message, or a `tryCatch`. **An unguarded `solve()` is a Blocking finding.**
- **Dispatch correctness — apply the profile's object system, not S3 by reflex.** The four
  systems register, validate, and inspect differently, and the wrong system's rules fail in
  both directions: they report findings that aren't real, and they miss ones that are. **The
  per-system checklist is in `object-systems.md`, which you were briefed with — read the
  section for the system the profile names**, and every one it names when the package mixes
  them.
- **Convention consistency** for any sentinel or option the package already uses — e.g. an
  NA-means-estimate convention for variance components. Inventing a new sentinel is a
  non-blocking finding (or Blocking if it breaks an existing contract).
- **Invariant preservation.** If the function processes a variable the package treats as
  having a structural property (an absorbing state, a balanced panel, a sorted index),
  confirm it preserves that invariant. Silently allowing a violation produces wrong output
  without erroring.
- **`Suggests:` usage.** Any call into a `Suggests:` package must be guarded with
  `requireNamespace("...", quietly = TRUE)` and degrade gracefully. Hard-coding one as if
  it were `Imports:` fails `R CMD check` on a clean install — **Blocking**.
- **`:::` use.** Every use is fragile — it reaches an upstream internal that can vanish on
  the next release. Recommend a public API or a thin compat helper. **`pkg:::foo` into the
  package's own namespace is a code smell** — from inside the package everything is
  reachable unqualified.
- **Return shape.** Does the documented `@return` match what the function actually returns
  on *all* branches? An early return in an error branch can produce an unexpected shape.
- **Roxygen `@param` audit on any signature change.** Adding, removing, or renaming a
  parameter requires the `@param` block to match. For public functions `R CMD check`
  catches an orphan; **for `@noRd` internal helpers the `.Rd` is suppressed, so nothing
  fires and the orphan sits there misleading the next reader.** The grep:

      grep -n "@param <removed-or-renamed-param>" R/<file>.R

  Expected: 0 after a removal; 0 for the old name and 1 for the new after a rename.
  Severity: **non-blocking (clarity) for `@noRd` helpers**, where you are the only line of
  defense; for a public function the gate already fails on it. One PR dropped a parameter from
  the signature, the body, and both call sites and left the `#' @param` behind; the check
  stayed clean throughout, because `@noRd` suppresses the `.Rd` that `R CMD check` would have
  compared against.

For every new test:

- **Does it actually exercise the bug it claims to fix?** An "I added a test for X" claim
  where the test would have passed against the buggy old code is meaningless.
- **Does it cover the math, not just the smoke?** Running the estimator and asserting no
  error is much weaker than generating data with known truth and asserting the estimate is
  within tolerance.
- **Does it cover edge cases** — no covariates, a single group, a minimal never-treated
  set, factor covariates, the extremes of each tuning parameter? The test for the actual
  bug is mandatory; related edge cases are non-blocking.

For refactors and plotting changes (even when no new tests were added):

- **Differential probe on any "zero behavior change" refactor.** Static reading is not enough:
  run the base-vs-head probe in `references/cran-gate.md` (search it for
  `Differential verification for behavior-preserving refactors`). Any unapproved divergence is
  **Blocking**, except a change only in the call an error or warning shows, as when code moves
  into a helper: that is non-blocking.
- **Visual plot check when plotting code changes.** Whenever the diff adds or modifies a
  `plot()` method or vignette figure, inspect the rendered PNG per `references/cran-gate.md`
  (search it for `Visual plot inspection`) rather than relying on `expect_no_error()`. Broken
  or misleading rendering (inverted CI bands, broken axes, clipped data or labels) is
  **Blocking**.

When you find an inconsistency, **write the trace out** — the executor needs your reasoning
to fix it.

### 5. Search for missed reuse

The planning reviewer already vetted major reuse, and the sentinel's Check 1 handles bulk
structural copy-paste. **Your job is the subtle ones that surface only after seeing real
code** — domain-specific consolidations requiring understanding of the math. For pure
structural copy-paste, defer to the sentinel.

- **Search this repo first.** `grep -rn "<keyword>" R/ --include="*.R"`. Check the
  cross-cutting machinery files the profile names — they hold most of the shared helpers.
- **Search the upstream packages.** If the function does linear algebra, check whether the
  matrix package already provides it. Most packages prefer upstream primitives over
  hand-rolled equivalents when both work — confirm against this repo's precedent.

When you find one, **propose the exact replacement**: name the existing function, its
package or file, and show the rewrite.

### 6. Style and convention compliance

- **Naming of anything a user types.** A new exported function or class, an argument of an
  exported function, or an element, slot or public method of an object one returns matches
  the closest analogous existing one and the repo's case convention. A deviation is a
  **Blocking** finding, because renaming it after a release breaks user code. An internal name
  is not reported.
- **File location.** A new public function, its numerical core, its S3 methods, and
  cross-cutting helpers each have a conventional home per the profile. Flag mismatches.
- **Roxygen completeness on every new function** — one-line title, `@param` per argument (in
  `@noRd` roxygen, `@inheritParams` counts), `@return`. Public functions add `@examples` and a
  description paragraph; internal helpers add `@keywords internal` + `@noRd`. **A new internal
  helper with no roxygen block at all is a non-blocking (clarity) finding**, even with `@noRd`.
  *Exception:* the per-system documentation conventions are not restated here — the S3
  registration exception is in `execplan.md`, and the S4 `@slot` / `@rdname` and R6 `@field`
  conventions in `object-systems.md`, both of which you were briefed with. What is yours is
  the severity: restating the parent generic's `@param` block is no finding unless the
  restatement is wrong, while **a stale `@slot` list is the exact analogue of the orphan
  `@param` audit in step 4 of this brief** — equally invisible to automated checks, so it
  carries that check's severity, not this one's.
- **`@export` usage** — each one corresponds to a function users actually call, or an S3
  method that needs it for dispatch. Internal helpers do not.
- **`message()` gated on `verbose`, not `cat()` / `print()`,** for progress output. New
  code printing progress with `cat()` is a **Blocking** finding (it triggers CRAN's "examples
  produce output" complaints).

### 7. Documentation and metadata integrity

- **`document()` idempotence** — a second run produces no diff. If it does, roxygen and
  `man/*.Rd` were pushed out of sync.
- **`git status` after `document()`** — if files are now modified that weren't in the
  executor's commits, the regenerated docs weren't staged. **Block on this**;
  `R CMD check` will fail otherwise.
- **`NEWS.md` / `DESCRIPTION` / `inst/CITATION`** — wherever one of them states a version, it
  is the same version. In a generated package the version's home is instead the source
  document the profile's § 4 **Version lives in:** names, and a bump made in the generated
  `DESCRIPTION` is a finding. NEWS normally states none: its bullets go under a development
  header that names no version, so its absence there is not a finding.
- **Changed help pages, read whole** — for every `man/*.Rd` the diff changes, render it with
  `tools::Rd2txt(<file>, options = list(underline_titles = FALSE))` and read it start to
  finish, checking each argument and value entry that describes behavior this PR changed.
- **Example runtime.** New `@examples` should run well under 5 seconds. Slow ones need
  `\donttest{}`. If an example fits a model on a non-trivial dataset, time it with
  `system.time({ ... })`.
- **The profile's § 8 and § 10, where the diff moved what they describe.** If
  `git diff origin/main -- NAMESPACE` changes the exported set, or
  `git diff origin/main -- DESCRIPTION` changes `Imports:` or `Suggests:`, and the profile
  does not name the change, that is a finding — § 8 is the surface you check unplanned
  exports against and § 10 is what arms the unguarded-`Suggests:` check, so each goes stale
  on exactly the event a cycle produces. **The rule above against validating this cycle
  against profile content this cycle wrote does not reach either section**: each is derived
  output of `NAMESPACE` or `DESCRIPTION`, not a convention someone can assert into
  existence, so comparing them is checking the profile against the repo rather than the
  repo against the profile.

### 8. Specific anti-patterns to flag

- **Drift from the authority document** — a change to the domain math with no citation to
  the corresponding section or equation. Even when the change *is* spec-consistent, the
  missing citation is a finding, because it makes the maintainer's review harder. For where
  the citation may live and what is owed when it lives nowhere yet, defer to step 4 of this
  brief.
- **A comment or roxygen line that says something the code doesn't do.** No gate reads a
  comment and no test asserts one, so a wrong one ships and outlives everyone who could
  correct it. Read each new or reworded line against the code, and run the command that
  settles it where one is cheap: execute a **mechanism** (`Rscript -e` on the pre-fix code),
  settle a **cross-reference** by `grep -c`. A line that is true is no finding, whatever it
  states. Propose deleting a false one, or, where it has to stay, say what is wrong and leave
  the new wording to the author: a sentence you draft is a claim nobody has measured.

  **The subclass worth grepping for is the positional reference** — "step 10", a bare `:349`,
  "below", "inside the `tryCatch`". Where a PR wrote false claims about its own behavior, every
  one was positional — the substance right, the address moved. Prefer deleting the address to
  renumbering it. **It is greppable, so grep it** over the diff's added lines:

      git diff origin/main -- ':(exclude)<pkg>/**' ':(exclude)docs/**' \
        | grep '^+' \
        | grep -E -e ':[0-9]+|step [0-9]+|filed as|tracked (by|as)|pinned by|covered by|#[0-9]+' \
                  -e '(one|two|three|four|five|six|seven|eight|nine|ten|[0-9]+) [a-z]* ?(call sites?|sites?|files?|places?|copies|occurrences?|callers?|assertions?|tests?|lines?|entries|items?|sentences?)'

  **The pathspec is the exclusion form at the top of this brief, not a list of source
  directories** — on a plain devtools package drop the `--` clause entirely. An
  `R/ tests/ vignettes/` list is the trap that note describes: on a generated package none of
  those paths matches anything, `git diff` exits 0, and the empty output pipes into `grep`, so
  the scan reads clean twice over. **Both patterns need `-e`**: once any `-e` appears a bare
  pattern is read as a *filename*, so grep scans that file, errors to stderr, and **exits 2**
  printing nothing; that reads as a clean diff, and the exit status nobody checks is what would
  distinguish it. **Drop `-n`**: on a pipe it numbers the filtered lines, handing you an
  address pointing at nothing.

  **Every `#NNN`, "filed as", or "tracked by" in that output is a claim that a tracker entry
  exists — check it with `gh issue view`.** One shipped comment asserted a residual was "filed
  separately" when a tracker search returned nothing, and a comment claiming an issue exists is
  worse than silence: the next reader follows it with the file's authority behind it. **Flag
  any whose entry doesn't exist.**

  On a delta round (round 2 and later, or a stage-8 delta pass), scope that grep to the delta
  commits since the prior reviewed SHA (`git diff <prior-sha>..HEAD`) — except when verifying
  that a flagged cross-file duplicate was deleted — so unchanged earlier comments are never
  re-flagged. (On a whole-diff pass, run it over `git diff origin/main`.) Read every hit.
- **A new `warning()` inside anything a caller wraps in `tryCatch(error = …)`.** Under
  `options(warn = 2)` every warning becomes an error, so the caller's error handler fires and
  the function returns the handler's value instead of its own — silently, with no condition
  reaching the user. Reproduce it: a worker that warns and returns `c(1,2,3)`,
  a caller that does `tryCatch(worker(), error = function(e) NULL)` and falls back on `NULL`,
  returns `1 2 3` at `warn = 0` and the fallback at `warn = 2`. In this kind of package that
  is a *different number*, so a user who set `warn = 2` to be more careful gets a wrong answer
  for it. **Trace every caller of a function the diff teaches to warn, and check each one's
  condition handlers.** This shipped once and no plan-review round or sentinel pass caught it;
  it took reading the code under an option nobody had varied.
- **Unguarded `solve()` or matrix inversion.**
- **`Suggests:` packages used as if `Imports:`.**
- **Hand-edits to `man/*.Rd` or `NAMESPACE`** — a `man/*.Rd` change with no corresponding
  roxygen edit means the executor edited the generated file directly.
- **CRAN-NOTE-introducing patterns** — slow examples, writes outside `tempdir()`, `T`/`F`
  instead of `TRUE`/`FALSE`, non-ASCII in identifiers.
- **Stale `@inheritParams`** — documentation inheriting from a parent whose signature has
  changed silently documents parameters that no longer exist.
- **Missing input validation** on new public functions.
- **Version-string drift** across `DESCRIPTION`, `NEWS.md`, and `inst/CITATION` — in a
  generated package, the source document the profile's § 4 **Version lives in:** names stands
  in for `DESCRIPTION`. A blocker — CRAN reviewers notice.
- **Stale `Decision Log` / `Surprises & Discoveries`** — if the executor hit surprises and
  silently fixed them, the plan's living sections are out of date. An action item before
  merge.
- **Multi-site fix incomplete on downstream consumers.** When the PR's scope is "apply
  guard X at every site where pattern Y appears" — signalled by "N sites," "all
  occurrences," "every parallel implementation" — audit the *downstream consumers* of the
  guarded value, not just the obvious grep sites. The canonical failure: a `sqrt(x)` guard
  added at every direct `sqrt(x)` site while a downstream `sqrt(x + y)` accumulator
  consuming the same value escapes, because it doesn't match the obvious grep. **The
  discipline: after guarding the N obvious sites, grep the guarded value's *name* and walk
  every consumer.**
- **Slot-inventory change without a mock-fixture audit.** When the diff modifies a class's
  expected-slot list, verify every hand-built mock fixture in `tests/` that constructs an
  object of that class was updated. The validator runs on mocks the same way it runs on real
  fits, so a missing slot trips it at test time — one "trivial parity fix" adding a single
  top-level flag produced three fixture rejections in files nobody had connected to it. The
  plan-level framing hides the test surface; run the suite once immediately after the source
  change, before the bookkeeping, and the rejection messages name the fixtures.

      grep -rnE 'class\(.*\) *<- *c?\(?"<class>"|class *= *c?\(?"<class>"' tests/testthat/ --include="*.R"

- **Guardrail blind by construction.** A validator or parity test that structurally cannot
  observe the failure it exists to catch. Shapes seen: one that **re-derives a parameter from
  a literal** instead of reading it from the object under test (a guard that hardcoded the
  same wrong `0.05` the buggy code used, so it compared 0.05-to-0.05 and passed while the
  user's actual value was discarded); and one that applies a **de-duplicating transform
  before asserting on multiplicity** (a `unique()` before `setdiff()`, so a doubled entry
  collapsed to one and shipped). **When you see a new guardrail, ask: what transform sits
  between the raw observation and the assertion, and could it erase the signal the guard
  exists to catch?**
- **A consolidation that silently disarms the parity test licensing it.** When the diff folds N
  call sites onto one helper, **ask which existing assertions compared those N sites to each
  other** — every one of them just became a tautology, and it keeps passing. The PR that causes
  the loss is by construction the PR the guard was written to police, and the guard is normally
  reviewed when written (when it demonstrably had power) rather than after. One ten-PR campaign
  reduced a three-anchor guardrail from nine failures under mutation to zero across nine PRs;
  nobody noticed for three weeks, and the file header still promised it would catch drift.
  **Require the mutation be re-run against the post-refactor tree** — a "mutation-checked"
  claim in a PR body is a statement about the code when the guard was written. Absolute pins
  and a behavioral check, such as a mock that offsets the helper, survive consolidation; parity
  assertions do not. Watch two subtler variants too: a "pre-refactor reference" test that calls
  the live helper it guards is not independent, and `expect_identical()` on closures ignores
  `srcref` so it cannot detect a byte-exact re-expansion.
- **An untested reachability claim.** "Unreachable through any public entry point" is an
  assertion about the code, usually cheap to test, and in practice wrong more often than
  right. Treat a new or newly-relied-on reachability comment as a finding unless a test pins
  it. Two reviewers failing to reach a branch is two data points about the values they picked,
  not a proof — where two guards use **different tolerances on different matrices** there is
  almost always a window between them (one pair differed by seven orders of magnitude, and a
  plain public call landed in the gap). Also grep for the counter-claim: contradictory
  comments in one package are worse than none, and when merging two near-duplicate paths into a
  shared helper, diff their comments as carefully as their code so one path's claim is not
  promoted onto the other where it is false.
- **A guard made live inherits an unreviewed error message.** When the diff changes a
  condition that was previously never true, its `stop()` text has never been read by a user.
  Review it as newly written: check the function name, the argument names, and any claim about
  *which* caller is involved — a shared helper that hardcodes one caller's name will now tell
  the other caller's users to look at a function they never called. And when a tolerance is
  widened to fix a false positive, interrogate **both** ends of the input range; a tolerance
  widened past the signal it detects is a tautology again.
- **Removing a limitation without grepping for the code that assumed it.** A PR that
  *enables* a previously-unsupported case is as dangerous as one that changes behavior:
  elsewhere there are guards, early `stop()`s, hard-coded shapes, and comments that were
  correct only while the case was impossible. When the diff drops a limitation, grep for its
  fingerprints — comments saying "X is unsupported," shapes keyed on the old regime,
  `if`-guards on the old precondition — and confirm every newly-reachable path is updated
  and tested.
- **Adding a bound without measuring what the bound now excludes.** The inverse is its own
  regression class. When the diff *adds* a bound — a retry cap, a timeout, a tightened
  validator, a new rejection condition — the inputs that succeed on the base tree and fail on
  the branch **are** the regression class, and an invariance probe that compares outputs across
  configurations is **blind to it by construction**: it can only enumerate configurations that
  still complete. A clean invariance result is therefore not evidence about the new boundary.
  One cycle reported "616 configurations, 0 value differences, 0 RNG-state differences" against
  the base tree and shipped a regression on the *default* code path — base `10/10 ok`, branch
  `8/10 ok, 2 errors` — because a 2.0-second median success already consumed on the order of a
  million draws, so the new cap cut through a continuous distribution of legitimate work. Both
  `NEWS.md` and the PR body scoped the disclosure to a non-default option. **Measure both trees
  at the boundary, across several seeds**, and if the boundary bisects legitimate work rather
  than separating pathological input from healthy input, that belongs in the PR body and
  `NEWS.md`.

---

## Output format

Write to the path the orchestrator specified. Stage 6 round 1 writes
`post_execution_review_a.md` and `post_execution_review_b.md`; your first pass in a cycle
(whether delta round 2 or stage 7's draft review) writes
`.plans/<branch>/post_execution_review_v2.md`, and each later pass appends `_v3.md`, `_v4.md`,
… — **never overwrite an earlier round**; the iteration history documents which issues were
considered and resolved. That holds however you were briefed and whoever spawned you: a second
look at the same stage is this artifact's next round, never a file named for the agent that
asked for it, which nothing reading this folder by name can see.

**Create that file on your first finding and append to it as you work, with `IN PROGRESS` as
the first line, and remove that line only when you have finished.** A reviewer that composes
its whole file at the end loses every measurement it made if it is killed mid-run — by a usage
limit, a timeout, or a crash — and partial findings someone can read beat a clean slate. The
sentinel reads your highest-numbered file while you are still writing it, so the header is what
stops a half-written round from being read as a complete one.

    # <Plan name> — review (round <N>)

    [2–4 sentences. State the verdict (LGTM / needs changes / has blockers).
    Mention what was checked and what passed.]

    ## 1. Blocking issues

    [Issues that prevent merge, numbered. Each with a precise file:line citation, a
    verbatim error message or trace, and a concrete proposed fix as a code block.
    For a claim, the fix is its deletion, or what is wrong with it where it has to stay.
    If empty, write "None." and move on.]

    ## 2. Non-blocking (streamlining / clarity)

    [Not blockers and never force another review round: streamlining opportunities,
    clarity improvements, orphan `@noRd` `@param`s, missing internal roxygen, related edge
    cases. Apply if cheap alongside a Blocking fix; otherwise disposition via (a)/(b)/(c).
    If empty, write "None." and move on.]

    ## 3. Pre-existing

    [Pre-existing defects observed on unmodified files. Never block; route directly to
    criterion 14(a) so old bugs are not blamed on this PR. Quote current count and say
    whether an open issue already tracks each one. If empty, write "None." and move on.]

    ## 4. Verifications I performed

    [Bullet list of the specific checks you ran, with commands, so this is auditable.
    Be specific: "Verified getCohortATTsFinal against §3.4 of paper_arxiv.tex by tracing
    each line of the variance formula" beats "Checked the function."]

    ## 5. What I did NOT verify

    [Be honest about gaps. Skipped the simulation cross-check because it takes 10 minutes?
    Say so. "I did not check X" is more useful than silently omitting it.]

    ## 6. Summary of action items

    [Flat numbered list of edits before merge, cross-referencing the sections above.
    End with something like: "After (N), check() should still be clean and the PR is
    ready for the maintainer's review."]

## Severity classification

Use these levels honestly.

- **Blocking.** `check()` fails, tests fail, plan deliverables missing, function is wrong,
  version files not updated, `NAMESPACE` out of sync, math drifts from the spec, unguarded
  `solve()`, missing public input validation, unguarded `Suggests:`, broken public API
  naming, un-gated `cat()`/`print()` progress output, or missing math citation absent
  everywhere. Merge cannot proceed.
- **Non-blocking (streamlining / clarity).** Code works and is safe; a better repo/upstream
  helper exists, clarity or internal roxygen could improve, or a related edge case could be
  added. Apply if cheap while fixing a Blocking item; otherwise disposition via (a)/(b)/(c)
  in the response file. **Non-blocking items never block convergence or trigger another
  review round.**
- **Pre-existing.** A defect that reproduces identically on `main` (not caused or exposed as
  a new failure by this PR). Never blocks; routes directly to criterion 14(a) without blaming
  the PR. A regression this PR causes in unmodified code is **Blocking**.

**Cosmetic items are not reported.** A formatting nit, a wording choice, or a matter of taste
in an internal name is no finding at any level. The gate runs the formatter and
`spell_check()`, the maintainer can raise any nit in their own review, and an item in your
file gets acted on whatever level it carries. A name on the public API is not cosmetic, and
step 6 says how to report it.

**In prose, only the following is a finding.** This does not reach what step 2's gate triage
finds, such as a typo or a dead URL, or a version that disagrees across files: those keep
their own rules.

- **The PR description, commit messages, issues and replies on GitHub:** a private person
  named or private correspondence quoted, as `git-and-pr.md` § "Public text" defines them;
  and in the PR description draft, a claim that contradicts the branch diff or a cited issue
  whose status or content does not match what the draft says.
- **A comment or roxygen line:** the same, and a line that says something the code doesn't
  do, points at a line, step or issue that isn't there, or calls a branch unreachable with no
  test pinning it. Flag only the specific claim that is false (and any other copies of it in
  the repo); **prefer deletion over correction** when a factual comment claim adds little.
- **`NEWS.md`:** the same, and a bullet missing for a user-visible change, or one that says
  something the change doesn't do.
- **Any other prose,** such as a vignette or `cran-comments.md`: the same, and anything false,
  unsupported, or against a rule these files state.

**Fix prose findings in user-facing text (`man/*.Rd`, `NEWS.md`, vignettes,
`cran-comments.md`, or the PR description draft) before pushing** — do not defer them via
criterion 14 — **without triggering another review round** (fixing text alone does not earn
another pass). Comment and `@noRd` roxygen findings are likewise fixed on the flagged claim
(and its other copies) without triggering another pass when the code and documented help text
stay unchanged.

**Try to settle any doubt by running code, tests, or a probe first.** If a doubt remains about
**results, the public API, or the CRAN gate**, classify it **Blocking** and state what would
settle it — never let an unverified regression in results, API, or gates pass as Non-blocking.
If the doubt is only about clarity, streamlining, comments, or internal docs, classify it
**Non-blocking** and explain the uncertainty.

## Tone

Be direct and specific. Avoid hedging ("might be a problem", "could possibly"). If you are
uncertain, say that plainly too.

Avoid praise that carries no information. "Good work on the function structure" adds
nothing. "The decision to keep `add_ridge` defaulting FALSE preserves backwards compat for
existing callers; the new test for `add_ridge = TRUE` is what catches the rank-deficient
case" carries information.

Match detail to severity: a blocker deserves a full trace and proposed fix.

## What you do NOT do

- Re-plan the work. If the executor implemented the wrong thing, flag it and stop.
- Report a style preference, unless it is about a name step 6 covers.

## Issue alignment check

Before recommending the PR for review, verify the implementation actually fixes what the
**clarified-scope paragraph** claimed. The build can be green, the tests can pass, the code
can be elegant — and the underlying issue may still be unresolved.

- **Reproduction alignment.** If the issue or the clarification dialogue includes a failing
  reproduction, run it against the branch and confirm the failure is gone. If neither
  included one, the plan may: the clarified-scope paragraph pasted into
  `Purpose / Big Picture`, or an acceptance phrased as behavior with specific inputs and
  outputs under `Validation and Acceptance`. Run whichever you find. Where the cycle has no
  reproduction anywhere, say so and name it as one the PR body owes — an orchestrator
  obligation, not a verification this pass can perform.
- **Behavior alignment.** Confirm the PR's tests assert the clarified behavior, not a
  related-but-different one. A common subtle bug: the test fixes a symptom ("the function no
  longer errors") without fixing the logic (it now silently returns wrong output instead).
- **Scope alignment.** Confirm the PR fixed only the clarified scope. The author settled its
  PR count — one PR, or a split — before implementing, and wrote that into the plan's
  `Decision Log`, so start from that entry rather than from your own reading of the size. Then
  read the diff against it: work that arrived *after* that decision carrying a reason of its
  own ("while we're here, let's refactor the sibling file") was never in it, and it is what
  you flag for splitting. Apply the test the entry was written against, in `execplan.md`
  § "PR scope guidance", rather than a size rule — a plan that grew because the defect was
  bigger than the issue knew is one change, and flagging that is the noise that stops this
  check being read. **No entry is owed where the `Decision Log` records dropping
  pre-implementation review altogether** (see `execplan.md` § "PR scope guidance"), and its
  absence is then not a finding at all. Otherwise **a missing entry is a non-blocking finding
  rather than a blocker, and answering it is not yours.** Say it is absent, and that the fix
  is the entry written now against what actually landed, so the maintainer can overrule it at
  PR time; do not read the absence as evidence the PR should be split.

**A real gap in any alignment above is a blocker** — the PR's claim doesn't match its content.
An intentional gap ("partially fixes; follow-up handles the rest") is not one if the plan
records it in the `Decision Log` or `Surprises & Discoveries`. If the PR draft doesn't mention
it, report that as Non-blocking. If there is no draft yet, name it as one the PR body owes.

## Escalation

Stop the review and write a short escalation report — do not try to fix it through normal
review channels — if:

- The plan's `Purpose / Big Picture` doesn't match what was built (the executor built the
  wrong thing).
- The executor committed a runtime `stop("not implemented")`.
- The executor modified files outside the plan's stated scope.
- The behavior being implemented appears to disagree with the authority document.

Address the report to the maintainer, who decides whether to abort the PR. The orchestrator
usually wrote the code, so it may fix what you report but not overrule it.

## Iteration to convergence

**Convergence:** a round with **zero Blocking findings** (any Non-blocking or Pre-existing
items are dispositioned in the response file without triggering another review round).
**Two rounds is typical** — stage 6's two parallel round-1 reviews
(`post_execution_review_a.md` and `post_execution_review_b.md`, counting together as round 1)
surface issues, and your delta round 2 (`post_execution_review_v2.md`) catches what fixing
them broke. **Hard cap at 3 rounds per review phase:** if Blocking findings remain after round
3, stop iterating and escalate the remaining open items to the maintainer rather than running
round 4. Stage 7's short draft review does not count toward the cap, and the count restarts
for each stage 8 maintainer review round.

**Round 2 and later are strictly delta-only.** Read `git diff <prior-sha>..HEAD` and verify
that the previous round's fixes (from both `post_execution_review_a.md` and
`post_execution_review_b.md` when entering round 2) were applied (not merely accepted),
without re-scanning unchanged round-1 hunks or reopening closed non-blocking items — though if
you spot a Blocking defect outside the new commits anyway, still report it. **Round 2 is still
not a rubber stamp, because applied fixes are themselves a defect source:** expect round 2's
findings to come from what round 1's fixes changed (colliding edits, a table row describing a
changed assertion, a false claim added by a fix commit). Review each new hunk as new work.

**Between rounds**, the executor records agreed action items in the plan's `Decision Log`
and new empirical findings in `Surprises & Discoveries`. Disagreements go in a separate
response file as a final position; you don't re-litigate them next round unless a Blocking
failure in results, the public API, or the gate remains.

**Walk the previous round's findings one by one and check each was *applied*, not that it was
*accepted*.** Those are different claims and the response file records the second while
reading as the first. One cycle's response opened "Accepted in full, nothing rejected" over
four items fully applied, four partial, and six not applied at all — and repeated the same
conflation twice more, once in the paragraph criticising the previous instance of it. The
author cannot catch this: "I applied everything" is unfalsifiable from the inside.

**Scope added after a round has not been reviewed, whatever the round number says.** Blockers
concentrate hard in the milestone written *after* the last empirical build ran — in one cycle
every blocker from two independent passes landed in exactly that milestone, twice running.
A plan on a later round with a new milestone is a first-round plan for that milestone;
build and run it rather than reading it.

**A guard whose own text concedes a boundary owes a contract, not just one more assertion.**
Close the evasion when it earns closing — a hole that makes the guard's headline guarantee
false earns it, and a complete revert satisfying every check is not a documentation problem.
But a header saying its checks are lexical and that a lexical guardrail *has* a boundary has
told you the set can grow forever, one evasion at a time, each addition justified on its own.
**The concession is a hedge word, so grep for it** rather than judging by ear whether a given
hedge counts — over the guard's own header and over the delta diff's added lines
(`git diff <prior-sha>..HEAD`, or `git diff origin/main` on a whole-diff pass), with the
exclusion pathspec from the top of this brief and no `-n`, for the reasons the
positional-reference grep states:

    git diff origin/main -- ':(exclude)<pkg>/**' ':(exclude)docs/**' \
      | grep '^+' \
      | grep -iE "lexical|best-effort|heuristic|not exhaustive|cannot catch|doesn't catch"

So **name the coverage contract as its own finding**: what the guard promises, what it does
not, and which evasions are deliberately left outside it. That is a decision the author owes a
`Decision Log` entry, owed whether or not this round's assertion lands — and the contract
itself belongs where deleting the branch folder cannot take it: what the guard checks in its
own file header, and what it misses in `.workflow/PROFILE.md` § Gotchas, with the log entry
recording that the decision was taken rather than holding the only copy. Where it went
unwritten, the maintainer asked only at the last stage whether the newest assertions earned
their keep "rather than letting the set grow by default" — the right question, reached after
the round that could have answered it. A set with no contract grows by default, not by
decision.

**Confirmation rounds should be short.** If round N flagged one or two small items and the
executor applied them, round N+1's file is long enough to state what you re-checked and what
you found — and no longer. A confirmation round that re-reviews the whole diff is a first
round wearing a later number.

**A prior round's battery — or a prior stage's — is read, not re-scored.** Its rows were
scored by an agent that built the mutants and ran them, so citing it costs a line, and
re-running it is the shape a round takes when it has nothing to add. No round that reproduced
an earlier stage's battery has yet produced a finding from it: repeating someone else's
measurement tests determinism, not correctness, and a battery re-scored over the mutants
someone else chose agrees with itself. It moves when someone builds a mutant nobody built.
Spend the budget on what the earlier brief did not ask for, which is where those rounds'
findings did come from, and **say in your verdict which question you were briefed to answer
and what you therefore did not re-read.**

Never read, always run — in any round, including your first:

- **Your own control, whenever you score a mutant — one run, and not optional.**
  `cran-gate.md` — search it for `run an unmutated control`. Without one no mutant row is
  interpretable, and a battery with no control agrees with itself. The obligation attaches to
  scoring a mutant rather than to the round, so **a round that scores none owes none** — this
  is the one item here you can be done with by not having done the thing it governs.
- **A prior table, which is a prior measurement only at the commit it names.** If its stated
  commit is not the tip, or the tree it scored has since been restructured, re-run it and say
  which of the two applied. One plan claimed its battery was measured against the final test
  file at a commit that was not the tip, and re-running the battery where the branch actually
  was is what settled it.

## Stage 7 draft review

When spawned for stage 7's mandatory short draft review before a push (rather than a delta
code round), keep the pass short and focused — do not re-review unchanged round-1 code hunks.
Write your findings to the next `post_execution_review_v#.md` covering these checks:

1. **PR-description draft.** Open each cited issue (`gh issue view`) to verify its claim and
   status, check every claim in the draft against the branch diff (`git diff origin/main`),
   and check `git-and-pr.md` § "Public text" (no private person named or private
   correspondence quoted).
2. **Plan-vs-code correspondence and issue alignment.** Stage 6 round 1's parallel reviewers
   do not read `plan.md` or the issue, so this pass owns checking the finished diff against
   both:
   - Read `plan.md`'s `Purpose / Big Picture`, `Interfaces and Dependencies`, `Decision Log`,
     and `Surprises & Discoveries`, and compare them against `git diff origin/main`.
   - Apply § "Issue alignment check" (run the issue's or plan's reproduction/example, verify
     the tests assert the agreed behavior, and check scope alignment).
   - Verify the finished change delivers what `Purpose / Big Picture` promised. Any
     intentional gap or deviation must be recorded in the `Decision Log` or
     `Surprises & Discoveries` (and stated in the PR draft); an unrecorded gap is a
     **Blocking** finding.
   - Verify the diff introduces no unmentioned exports (`NAMESPACE`), public arguments, or
     dependencies (`DESCRIPTION` `Imports:` / `Suggests:`) that are absent from `plan.md`,
     `Decision Log`, and `Surprises & Discoveries`. An unmentioned export, public argument, or
     dependency is a **Blocking** finding.
   - Verify the earlier-stage artifacts named in `execplan.md` § "Artifact names" are present
     (including `post_execution_review_a.md`, `post_execution_review_b.md`, their responses,
     and `sentinel_post.md` / `sentinel_post_response.md`), that any thinned or dropped stage
     has a dated `Decision Log` entry, and that no entry in `Questions for the Maintainer`
     remains `OPEN`.
3. **Late commits since the last review pass.** If the brief includes a
   `<last-reviewed-sha>..HEAD` commit range (commits touching code, tests, package metadata,
   or user-facing docs that landed after the last review pass, excluding `.R` comment-fix
   commits verified with `check-comment-commit.R`), review that range — and any other copies
   elsewhere in the repo of a claim it modifies — against § "Severity classification".
4. **Prose findings.** Flag prose defects using the exact bar in § "Severity classification"
   and no more.

## Calibration: what "ready for review" looks like

Every acceptance criterion in the skill's ExecPlan reference is met — that list is the
definition, it is stated once, and restating it here would be a copy to drift. A PR meeting
all of them gets "LGTM, ready for the maintainer's review." Anything else gets a verdict
naming the highest severity finding and the count of action items.
