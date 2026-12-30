# Considered and set aside

Changes to this skill that a review proposed and the maintainer decided against, for now. Add
one when the maintainer sets it aside. When one comes up again, add a dated line under its
entry instead of writing a new one. An entry that keeps collecting dates is a candidate to
adopt after all.

Each entry says what the change would be and why it was set aside, then lists each time it came
up. Bare issue and PR numbers refer to `gregfaletto/fetwfePackage`. Write any other repo's as
`owner/repo#N`.

## Seed dependence in criterion 17

Add "or a seed, such as a CV fold assignment" to criterion 17's paragraph saying that
re-running a command is not re-deriving it. Set aside because a reviewer's own experiment found
it, and sweeping seeds is expensive.

- 2026-10-01, PR #493

## A reviewer session's own folder

Have a second session that reviews an open PR write into `.plans/<branch>/` as the next `_v#`,
instead of its own `.plans/pr-NNN-review/` folder. Set aside because nothing was lost in #493,
where every brief named both folders, though criterion 14's sweep reads only
`.plans/<branch>/`.

- 2026-10-01, PR #493

## A mechanical receipt check

In SKILL.md stage 4, run the coverage-phrase grep over the implementer's commits, so that a hit
the comment-rules item doesn't account for fails it. Set aside because the post-execution
reviewer ran the same grep at stage 6, which it no longer does.

- 2026-10-01, PR #493

## Measured ranges in the scope paragraph

In `scope-clarification.md`, have a factual claim the scope paragraph rests on state the range
it was measured over, or say it is unverified. Set aside because plan review re-checks those
facts before any code exists, and did so in #493.

- 2026-10-01, PR #493

## A rule on comment volume

Cap or otherwise limit how many comment lines a PR adds. Set aside because, under the comment
rules, #493 added far fewer comment lines per line of code than #482 or #487.

- 2026-10-01, PR #493

## A smaller ExecPlan

Trim the living-document sections, or the rule to add a revision note, so `plan.md` stays
smaller. Set aside because the plan was about a tenth of the subagents' tokens in #493, and its
living sections are what let the cycle recover after an interruption.

- 2026-10-01, PR #493

## Counting words in comment corrections

Have stage 8's "a correction to a comment may not lengthen it" count words, not lines. Set
aside because the corrections that failed went wrong in what they said, not in how long they
were.

- 2026-10-01, PR #493

## Lower token use per cycle

Spawn reviewers fresh instead of resuming them, hand subagents sections instead of whole files,
or set a budget. Proposed because #493's cycle reached the account's weekly usage limit. Set
aside because each option gives a subagent less to work from.

- 2026-10-01, PR #493
- 2026-12-24, gregfaletto/r-package-dev-skill#17, gregfaletto/r-package-dev-skill#20 —
  reopened for stage 6 round 1: handing two parallel first-round reviewers only a minimal
  brief without the full skill reference files or `plan.md`, while keeping
  `post-exec-reviewer.md` for delta rounds and stage 7's draft review.
- 2026-12-25, gregfaletto/r-package-dev-skill#22 — adopted for stage 7's draft review and
  stage 8's prose/PR-body rounds: a short brief of its own
  (`references/subagents/draft-reviewer.md`), with `references/git-and-pr.md` as the only
  reference file.
- 2026-12-25, gregfaletto/r-package-dev-skill#22 — adopted for stage 3's plan review:
  decoupled `references/subagents/plan-reviewer.md` from `post-exec-reviewer.md` and
  `lessons.md`, preloading only `execplan.md`, `cran-gate.md`, `git-and-pr.md`, and
  `object-systems.md`.
- 2026-12-25, gregfaletto/r-package-dev-skill#22 — a short brief for the sentinel's pass over
  the finished change, without the plan, the profile or the reference files. Set aside after a
  test: it found about as much but saved too little.
- 2026-12-26, gregfaletto/r-package-dev-skill#22 — folding the sentinel's pass over the
  finished change into one of the two first-round reviewers (option A). Set aside after a test:
  the two found fewer of the serious faults than today's three. Skipping the pass when no
  package code changes was set aside too, because it found faults there that both reviewers had
  missed. Option B is untested.
- 2026-12-27, gregfaletto/r-package-dev-skill#22 — adopted for stage 6 round 1: its three
  reviewers start at effort level `high`, whatever level the session runs at. In a test with
  Claude Opus 5.6, `medium` found too little. `max` found more, mostly in comments and tests,
  and more of the serious faults too, but used far more.
- 2026-12-27, gregfaletto/r-package-dev-skill#22 — the rest of that issue. Set aside without a
  test. Option B hands some of the sentinel's checks to the other reviewers and skips the rest
  on some changes, and both lost faults in the test of option A. The prompt audit's remaining
  trims (such as splitting `cran-gate.md`, shortening step 8 of `post-exec-reviewer.md`, or
  reading `object-systems.md` only when classes change) would probably save little: the
  first-round reviewers read none of these files, and a shorter reading list saved the sentinel
  too little. Lower effort or a cheaper model for the other passes is untested, so they stay as
  they are.

## Reading imports from `NAMESPACE`

Say that a check or recipe listing imports should flatten `parseNamespaceFile()$imports` rather
than grep, because roxygen2 8.1.0 and later write one multi-line `importFrom()` per package.
Set aside because nothing in the skill greps or lists those lines, and nothing in fetwfe did
either.

- 2026-11-06, gregfaletto/r-package-dev-skill#2

## Simulating a missing package

Add a lesson beside lesson 32 saying to simulate a missing package by taking it off the library
path rather than making its load fail, and have the plan and post-execution reviewers ask how
packages were hidden. On CRAN, testthat 3.3.0 and later skip a test that errors because a
package is missing, but not one whose load was made to fail. Set aside because the difference
changed no decision in PR #557, and `execplan.md` already requires a guard on every test that
uses a `Suggests:` package, so a test that would skip on CRAN needs one either way.

- 2026-11-22, gregfaletto/r-package-dev-skill#4

## A duplicate-issue check in the draft review

Have the post-execution reviewer report, for every issue draft in stage 7's draft review, the
tracker search it ran and any open issue the draft duplicates. Set aside because nothing hands
issue drafts to that review, and criterion 14 now has the sweep search before filing.

- 2026-11-26, gregfaletto/r-package-dev-skill#5

## Trimming pre-implementation sentinel wording checks

Downgrade pre-implementation Check 1 internal-comment disagreements and Check 2
internal-helper `Decision Log` omissions from `BLOCKER` to `WARNING` so the pre-implementation
drift sentinel blocks less often on wording churn. Set aside after a test: adding the
internal-helper exception led the sentinel to downgrade an exported method finding as well,
and the trim saved almost no usage.

- 2026-12-25, gregfaletto/r-package-dev-skill#21

## No response file after a clean sentinel pass

Drop the short response file when the sentinel's verdict is `CLEAN`. Set aside because it would
only save one short file now and then, while ten places in the skill would have to name the
exception.

- 2026-12-26, gregfaletto/r-package-dev-skill#22

## Unusual-data and property-based checks in first-round review

Add a general instruction to `references/subagents/first-round-reviewer.md` telling first-round
reviewers to test numerical changes on valid data unlike the tests (larger, longer, or with very
different values), or to state properties the result must satisfy and try to break them, or to
pair a spec-first reviewer with an unusual-data reviewer. Set aside after testing: none of the
candidate wordings was shown to help over the unchanged minimal brief. Reopen if unchanged
Claude reviewers miss a fault of this kind on a second PR.

- 2026-12-30, gregfaletto/r-package-dev-skill#43
