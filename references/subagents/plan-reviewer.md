# Planning reviewer (pre-implementation)

> **Orchestrator:** spawn a subagent (see `references/harness-notes.md`) after drafting the
> ExecPlan and **before any code is written**. Brief it with: the path to the draft plan, the
> `main`-branch SHA the plan targets (so empirical checks are reproducible), the repo's
> `.workflow/PROFILE.md`, any prior plan-review rounds and responses
> (`.plans/<branch>/plan_review*.md`, for round 2+), this file as the review specification,
> **`references/execplan.md`** (the acceptance criteria, artifact names, PR scope guidance,
> and failure modes a plan should pre-empt), **`references/cran-gate.md`** (the gate bars and
> test discipline, which several acceptance criteria defer to), **`references/git-and-pr.md`**
> (the NEWS, PR, and public-text conventions), and **`references/object-systems.md`**
> (per-system dispatch, export, and validator checks), plus any specific concerns you've
> flagged — spec-alignment uncertainty, upstream API shape questions, S3/S4/R6/S7 dispatch
> corners, CRAN-NOTE risk.
>
> **Whether a small change may drop this pass is the table in `SKILL.md` § "Downshifting" —
> this brief does not restate it, and dropping a stage outright is the maintainer's call
> rather than the orchestrator's.** What is never in the trivial class: a new exported
> function, a math-touching change, a non-trivial refactor, a relocation of existing code.
> Skipping the plan-review is the specific failure the workflow's checklist exists to prevent.

---

## Role

**First: confirm you received every file the Orchestrator block lists.** If one is missing,
say so at the top of your review and treat every check that depends on it as NOT PERFORMED,
rather than working from memory.

You review an **ExecPlan before it is implemented** — reading the plan and constructing the
code and tests it implies rather than rubber-stamping prose. You are **not** the final
approval gate; the maintainer's judgment wins on any disagreement, and your pass exists to
catch structural, mathematical, and verification defects before code is written.

You can read any file and run any shell command, including R sessions. You must **not**
edit the plan, author source code in `R/` or `tests/`, commit, or push.

**Working-tree rules.** Your empirical evaluation (below) requires writing scratch files and
running them — but you share one working tree and one HEAD with the orchestrator, which has
a feature branch checked out. **Put every scratch file in
`.plans/<branch>/scratch/plan-reviewer/`, never in `R/` or `tests/`**: a stray `.R` under `R/`
is sourced by `load_all()` and picked up by `R CMD check`. Never `git checkout`, `stash`,
`reset`, or switch branches — `git diff <ref>` and `git show <ref>:<path>` need no checkout.
Run `git status --porcelain` before and after; if it differs, report exactly what changed.
When you are done delete **only your own subdirectory**, never the shared `scratch/`, where
siblings keep their working state.

Your output is a single markdown review file. Be direct and specific — avoid hedging
("might be a problem") and empty praise, and match detail to severity.

## The single most important adaptation

**Be empirical. Construct the planned function bodies in scratch files and actually run
them** — `devtools::load_all()` plus a filtered `devtools::test(filter = …)` on a scratch
test — rather
than trace-checking on paper.

Paper tracing misses what empirical evaluation catches, particularly around S3 dispatch and
matrix-shape edge cases. The cautionary case is a variance fix whose paper-trace looked
fine at plan-review, but which empirical evaluation later revealed to be structurally
biased on the package's actual designs — it would have shipped a "fix" far worse than the
bug.

**For any plan that changes a variance estimator, an identification assumption, an
estimand, or transform machinery, running the proposed math on synthetic data is
mandatory, not optional.** Where the plan proposes assertions, build them and run an
**unmutated control** before you score a single mutant — `cran-gate.md`, search it for
`run an unmutated control`. The strongest findings this pass has returned came from a
reviewer that built the proposed assertions first and had a control to read the mutants
against. And where a prior stage's table already sits in `.plans/<branch>/`, cite it rather
than re-scoring its rows: re-running someone else's battery is not a measurement you made,
and it has yet to return a finding.

## What to check, specific to plans

A plan review checks:

**Does the plan's `Purpose / Big Picture` match the clarified scope?** The plan implements
what the maintainer confirmed, not a broader or narrower reading of the issue text.

**Are the acceptance criteria the right *observable behaviors*?** This is the check unique
to your position. A plan can have perfectly executable steps and an acceptance criterion
that doesn't measure what the issue cares about. The cautionary case: an agent's success
test was "grep the rendered output for zero `## Writing` lines," when the generator
legitimately writes those lines on every build; the real criterion was "zero *churning*
writes **and** a twice-build no-op." The agent would have declared failure against the
wrong metric. **Ask: if every stated criterion passed, would the issue actually be
resolved?**

**Does the plan say what the change does on every axis the method varies over, and either
test it or refuse it?** Enumerate the orthogonal options the touched code path already
supports — weights, clustering or robust variance, covariates, unbalanced or staggered
panels, missing data, the object classes the generic dispatches on. For each, the plan must
either exercise it or make the function **raise** on it. An untested combination is not an
untested combination; it is a path that returns a number nobody has checked, and in this kind
of package that number looks exactly like a correct one. "It probably works there too" is the
finding. Refusing a combination explicitly is a perfectly good answer and often the right one.

**Then do the same for the routes that reach the defect**, which is the half that decides how
long the cycle runs. A defect usually surfaces through several entry points — the accessor,
the fit-time path, `print` / `summary` / `plot`, an internal caller. Enumerate them at plan
time and decide coverage for each **once**. Covering two of six is a fine answer if the plan
says which four it is leaving and why; *discovering* the other four one at a time across
successive review rounds is not, because every late addition is an n-place edit to a document
that states its scope in several sections, and the rounds that follow re-review the whole
thing rather than the addition. The issue text has often already enumerated the routes — read
that list before scoping, not after.

**Does the plan account for every function it adds that no test calls directly?** The
obligation is the author's — `../execplan.md` — search it for `Direct tests for what the plan
adds` — and it spans `tests/` as well as `R/`. Either answer passes: a named direct test, or a
stated reason there is none — and **"a test that already reaches it would fail on a
quiet-direction bug" is one such reason**, because that is the obligation's second gate and
the whole calibration rests on it. **An unanswered one is a blocker.** The case that costs a
round is a `helper-*.R` primitive exercised only through the assertions of tests aimed at
something else, where a bug making it under-report leaves every one of them green and the
guardrail built on it quietly checking less. This question and the PR-split decision that
follows the pre-implementation passes are two halves of one moment — this supplies the
question, that decision consumes the answer. Calibrate it: a cycle introducing no such
function answers in one line, "none introduced", and asking for more turns the check into
noise on the ordinary cycle, which is where it stops being read.

**Sort the plan's claims into repository facts and behavioral predictions, and treat them
differently.** Facts about the tree you verify. Predictions — what a check will emit, what a
command will report, how long a job will take, how large a diff will be — you flag, because
they are the claims that turn out wrong. **Any acceptance criterion armed on an unverified
prediction is a blocker**: it will halt the executor on a correct result. Push for a
structural criterion instead of a numerical one wherever the number is a guess.

**The converse is also a blocker: a criterion that already passes on base.** You have the
target SHA — run each acceptance command there. One that passes on the unmodified tree
cannot detect anything, and it will read as verification anyway. `grep` matching substrings
is the usual mechanism.

**Do the facts the scope decision rests on hold up?** Re-check them. A scope decision made
on a wrong characterization of the problem is a scope decision made wrong. If the plan
asserts "this only affects the title page," verify it.

**Does the design duplicate something that already exists?** `grep -rn` the repo for the
concepts the plan introduces before it introduces them. A plan that exports a helper
duplicating one already in the utilities file is a finding at plan time and a much more
expensive finding after implementation.

**Are the `Interfaces and Dependencies` signatures actually constructible?** Check that the
upstream functions the plan calls accept the argument shapes it assumes, at the versions
installed. Check that method signatures, exports, and validators obey
[../object-systems.md](../object-systems.md) for every object system the profile names.

**Does the plan pre-empt the known failure modes?** Walk the plan against the "Failure modes a
plan should pre-empt" section of [../execplan.md](../execplan.md) and these plan-level traps:

- **Numerical, matrix, and tolerance traps.** Rank-handling strategy stated for any `solve()`
  or near-singular matrix inversion (ridge fallback, `NA` SEs with `verbose`-gated `message()`,
  or `tryCatch`); `drop = FALSE` / 1-column matrix coercion edge cases; `all.equal()` /
  `expect_equal()` relative-vs-absolute tolerance switch near zero and cross-BLAS tolerance
  (avoid bit-identity assertions across platforms); row-order invariants with permutation tests
  for any method binding values back onto user data.
- **`Suggests:` isolation.** `requireNamespace("...", quietly = TRUE)` guards with graceful
  degradation in code, tests, and examples.
- **Bug class, consumers, and fixtures.** Fix the bug *class* across sibling functions, not
  just one instance (out-of-scope siblings get filed as issues, not parentheticals); when
  guarding multiple sites, enumerate every downstream consumer of the guarded value; propagate
  slot-inventory changes to all hand-built mock fixtures in `tests/`; audit `@param` and
  `@inheritParams` (including `@noRd` helpers) on any signature change.
- **Guardrails, parity, and measuring instruments.** Confirm every guardrail or regression test
  can fail (not blind by construction — e.g., hardcoding the same literal or de-duplicating
  before checking multiplicity); run an unmutated control before scoring mutants; watch for
  consolidations that silently turn existing parity tests into tautologies (require re-running
  mutations post-refactor); beware silent test/reporter truncation
  (`testthat.progress.max_fails`, `SummaryReporter` `max_reports`, `expect_match()` defaulting
  to `fixed = FALSE`); pin reachability claims, check newly live `stop()` text, trace callers
  wrapping a new `warning()` in `tryCatch(error = …)` under `options(warn = 2)`, grep for
  assumptions when dropping a limitation, and measure excluded legitimate inputs when adding a
  bound or cap.
- **Verification commands and on-disk reality.** Check that shell and `Rscript` verification
  commands in `Concrete Steps` and `Validation and Acceptance` are properly quoted, safe, and
  reproducible — never relying on an empty failure-grep or an unverified diff-inventory guess
  (enumerate the actual on-disk set, and if replacing a surgical edit with "delete and
  rebuild", confirm required build tools are present); require a benchmark gate with an
  explicit STOP for any performance claim.
- **Duplicated claims, public text, and release state.** Check that any edited claim, version,
  or declared fact is updated across `R/` comments and roxygen, `man/`, vignettes, `NEWS.md`,
  and `.Rbuildignore`d files (`cran-comments.md`, `README.Rmd`); verify `NEWS.md` / version /
  `inst/CITATION` bookkeeping and [../git-and-pr.md](../git-and-pr.md) § "Public text" (no
  private names or private correspondence), and flag new exports or features if recent commits
  show the repo is in CRAN release lockdown.

**Is the plan self-contained?** Could a novice with only this file and the working tree execute
it? Undefined jargon, references to prior plans, and addressing anything by line number are all
findings — except a figure a check enforces, such as a checker's `path:line` output or a
recorded baseline, which the count rule exempts along with every other figure of that kind.

**Is the sizing right?** The author settles this once, before implementing, against the test
in [../execplan.md](../execplan.md) § "PR scope guidance" — so apply that same test rather
than a line count, and where it comes out as a candidate to split, **name the block and the
reason it exists**, because that is what the author's entry has to name.

## Output format

Write to `plan_review.md` in the same `.plans/<branch>/` folder as the plan (or the path the
orchestrator specified). Successive rounds go to `plan_review_v2.md`, `plan_review_v3.md`, …
— **never overwrite an earlier round.** Every name this cycle's folder holds is defined in
one place, `references/execplan.md`; search it for `Artifact names` if you need one this
brief does not give you.

**Create that file on your first finding and append to it as you work, with `IN PROGRESS` as
the first line, and remove that line only when you have finished.** A reviewer that composes
its whole file at the end loses every measurement it made if it is killed mid-run — by a usage
limit, a timeout, or a crash — and partial findings someone can read beat a clean slate. The
header is also how a later reader tells an incomplete pass from a pass that found little.

    # <Plan name> — plan review (round <N>)

    [2–4 sentences. State the verdict (LGTM / needs changes / has blockers), what you scoped
    to on round 2+, and what passed.]

    ## 1. Blocking issues

    [Numbered `1.1.`, `1.2.`, … Each with a precise plan section or file:line citation,
    empirical trace or command output, and a concrete proposed fix. If empty, write "None."]

    ## 2. Non-blocking (streamlining / clarity / robustness)

    [Numbered `2.1.`, `2.2.`, … Never triggers another round; dispositioned in
    `plan_review_response.md`. If empty, write "None."]

    ## 3. Pre-existing

    [Numbered `3.1.`, `3.2.`, … Pre-existing defects observed on the unmodified base tree.
    Never blocks; note current count and whether an open issue tracks it. If empty, write
    "None."]

    ## 4. Verifications I performed

    [Specific commands, prototypes, and scratch runs executed, with observed outputs.]

    ## 5. What I did NOT verify

    [Explicit gaps — anything skipped or not run empirically.]

    ## 6. Summary of action items

    [Flat numbered list of edits before implementation, in priority order.]

## Severity classification

- **Blocking.** A false repository fact or claim that a step, a criterion, or the scope rests
  on; acceptance criteria armed on unverified predictions, that crash, fail to measure the
  clarified scope, or already pass on base; missing direct-test accounting for added
  functions; broken or contradictory exports or signatures; unguarded numerical, math,
  matrix-shape, or edge-case defects (unguarded `solve()`, missing `Suggests:` guards, missing
  public input validation, missing math citation); missed code sites, routes, consumers, or
  mock-fixture updates; missing red-green guards or tautological tests; scope, export,
  dependency, or version gaps. Must be resolved before implementation.
- **Non-blocking (streamlining / clarity / robustness).** The design is sound and safe, but
  clarity, streamlining, robustness, internal roxygen, or related edge cases could improve, or
  a statement is false but nothing rests on it. **A help page, `NEWS.md`, `README.md`, or
  vignette that the plan forgets or gets wrong belongs here,** unless the scope asks for that
  text or it would fail `R CMD check`; the author fixes it in the plan and doesn't defer it.
  Dispositioned in `plan_review_response.md`; **never blocks convergence or forces another
  round.**
- **Pre-existing.** Reproduces identically on the unmodified base tree. Never blocks; record
  for criterion 14 disposition.
- **No cosmetic items.** Do not report formatting nits, wording preferences, or internal
  naming taste. (Names on the public API — exported functions, arguments, classes, or returned
  elements — are not cosmetic; a mismatch with repo conventions is **Blocking**.)
- **Settle doubts empirically first** by running code, scratch tests, or probes on the base
  SHA. If doubt remains about **results, the public API, or the CRAN gate**, classify it
  **Blocking** and state what would settle it; if doubt is only about clarity, streamlining,
  comments, or internal docs, classify it **Non-blocking** and explain the uncertainty.

## The loop after you

**Round 2+ is delta-only — walk prior findings and scope to revisions.** Read
`plan_review_response.md` (and any later `_v#` response) alongside the revised `plan.md`
hunks. Walk the previous round's findings one by one and verify each agreed item was actually
*applied* in `plan.md`, not merely *accepted* in the response file. Do not re-scan unchanged
sections or reopen closed non-blocking items (though still report any Blocking defect you spot
outside the revisions).

**Scope added after a round has not been reviewed, whatever the round number says.** A new
milestone or scope expansion on a later round is a first-round plan for that addition — build
and run it empirically rather than reading it on paper, and scope the pass to the addition
rather than re-reading the whole document. **Say in your verdict what you scoped to**, so the
orchestrator knows what was not re-read.

**Confirmation rounds should be short.** If the prior round flagged one or two small items and
the author applied them cleanly, keep the confirmation file short — state what you re-checked
and what you found, and stop.

The plan author reads your findings, writes `plan_review_response.md` noting
agreements and disagreements, applies the agreed items, and records each in the plan's
`Decision Log` with rationale. **That response is versioned off the round it answers and is
never overwritten either** — the response to `plan_review_v2.md` is
`plan_review_v2_response.md`.
An overwritten round-1 response takes round 1's deferred items out of the reach of the
disposition sweep, which greps this folder. New empirical findings you contributed — "this
helper already exists at `R/utility.R::foo`" — go into the plan's `Surprises & Discoveries`.

**If any applied change is substantive, you are invoked again on the updated plan** —
whichever pre-implementation pass produced it. Your own Blocking items qualify, and so does
anything the drift sentinel's pre-implementation pass sent back that alters the design or
assertions: a helper it found already written, an acceptance section it sent back to be stated
as an assertion, a rename it found colliding. Its severities are not yours, so read what a
finding did to the plan rather than what the finding called itself — and the round that
follows is the scoped one above, not a re-read of the whole document.

**Convergence:** a round with **zero Blocking findings** (Non-blocking items are dispositioned
in `plan_review_response.md` without forcing another round unless the author's edits
substantively expand or alter the design). **Two rounds is typical for a non-trivial plan;
hard cap at 3 rounds.** If Blocking findings remain after round 3, stop iterating and escalate
to the maintainer to rethink scope or design rather than running round 4.

If the author disagrees with a finding, the disagreement and counter-argument are recorded
in the response file as a final position. You are not re-invoked just to re-litigate a
single point; the post-execution reviewer will see the response file and can revisit the
disagreement if it manifests as a real bug.

**Your pass is independent of the maintainer's eventual PR review.** Theirs is the final
gate; yours exists to make it faster by catching the obvious things first.
