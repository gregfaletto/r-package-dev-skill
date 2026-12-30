---
name: r-package-dev
description: >
  Guides development of statistical and numerical R packages — those implementing an
  estimator, a model, or an algorithm against a documented methodology, where a subtly
  wrong number is worse than a crash. Use when working inside such a package (a DESCRIPTION
  + R/ tree) and the request is to start a piece of work on it (e.g. "let's work on issue #123",
  a bug to fix, a feature to add).
---

# R package development workflow

This skill is the **single source of truth** for the process. Each repository carries only
its own facts, in a thin profile at `.workflow/PROFILE.md`.

**What it's for.** R packages that implement statistical or numerical methodology — an
estimator, a model, an inference procedure, an algorithm with a correctness proof. The 
distinguishing property is that **a wrong answer
looks exactly like a right answer**: there is no crash, no failing type check, and often no
failing test, because the test was written from the same derivation as the bug. Much of
what follows exists to defend against that.

These rules govern everything below:

- **You do not decide when work lands.** What you *are* allowed to do at the end of a
  cycle is set by the profile's **Governance** field. The default —
  `solo-maintainer-reviews` — is the most conservative: you branch, implement, gate, open
  the PR, and hand off at "ready to merge." You never commit to `main` and never merge.
  Under `solo-self-merge` you may merge once green; under `team` you wait for human
  approval; under `outside-contributor` you work on a fork and `CONTRIBUTING.md` outranks
  this skill. **If the profile is silent, assume the default and say that you are.**
- **The workflow is mandatory and you may not self-authorize a skip.** "It's a
  one-liner," "it's only doc tooling," and "a previous PR skipped this" are not
  authorization. If a skip seems warranted, *ask for it explicitly, per issue*, and
  wait. Running a stage at reduced *depth* is the lighter bar — state it in chat so it can
  be vetoed, then proceed. (Lesson 1 — the cautionary tale is real.)

---

## Step 0 — read the repo profile, every session

Before any work, in this order:

1. **`.workflow/PROFILE.md`** in the current repo — the build/test/gate commands, the
   methodology authority, the conventions, the repo-specific gotchas, the public API.
   If it is missing, see [Bootstrapping a repo](#bootstrapping-a-repo) below.
2. The other `.workflow/` docs the profile names, when the task needs them. Read the
   prioritization and queue docs, and the list of open issues, when choosing what to work on.
3. The issue you are working on, and the parts of the authority document (a methodology
   paper, a spec, a reference implementation) that the change touches. If you can't tell
   which parts those are, read the whole document.

**Then validate the profile, every session**:
`Rscript <skill-root>/scripts/check-profile.R .workflow/PROFILE.md`. **`<skill-root>` is the
absolute path of the directory holding this file** — resolve it now, once, because every
command below and every subagent brief needs it. It derives what a profile
must contain from the current `templates/PROFILE.md`, so a field the template gained since the
profile was written is otherwise invisible. Unconditional on purpose: the profile carries no
version stamp, the template forbids dated sections, and it is gitignored so it has no history
— "does this one predate the installed skill?" is not a question you can answer, and deciding
costs more than running.

Do not reconstruct the workflow from memory, and do not feel "already oriented" from a
prior session's summary. This step exists because it has been skipped before.

**Confirm `gh` is installed, authenticated, and pointed at a GitHub remote** —
`gh auth status && gh repo view --json nameWithOwner`; the first alone passes against a GitLab
or Bitbucket `origin`. PR creation, CI watching, and the disposition sweep's "file an issue"
path all shell out to it; if either command fails, surface it to the maintainer rather than
working around it.

---

## The standard cycle

```
- [ ] 1. clarify scope with the maintainer
- [ ] 2. create the feature branch, then the ExecPlan in .plans/<branch>/
- [ ] 3. plan-review subagent + drift sentinel (pre-implementation)
  - [ ] plan review: iterate to convergence
  - [ ] drift sentinel: the pre-implementation pass, once
  - [ ] plan expanded by a pre-implementation pass? → plan review again, scoped to it
  - [ ] then, before implementing: one PR or more? → Decision Log
- [ ] 4. implement (inline by default; implementer subagent opt-in)
- [ ] 5. the per-PR CRAN gate
- [ ] 6. post-execution review (round-1 pair + delta rounds) + drift sentinel (post-implementation)
  - [ ] iterate to convergence
- [ ] 7. close the loop and open the PR
  - [ ] disposition sweep → PR description draft → draft review → push → open PR targeting main
  - [ ] watch CI, and hold for green only if the profile's CI is `gating`
  - [ ] hand off per the profile's Governance field
- [ ] 8. answer the maintainer's review round, whenever it arrives
```

Each stage has a reference below. The *depth* of each scales with the change (see
[Downshifting](#downshifting)); dropping one altogether takes the maintainer's yes.

**Before invoking any subagent, read
[references/harness-notes.md](references/harness-notes.md)** — how your harness spawns them,
and the rule that matters most, which is its § "Absolute paths, always". A brief that a
subagent cannot resolve is a common failure mode.

**Using this skill is the user's request for the cycle's subagents, so start them without
asking first.** If something stops you from starting one, tell the user instead of doing its
review yourself.

**Don't edit an artifact a pass is currently reading.** At stage 6 the passes run at once; at
stage 3 they run one after the other over the same plan. Either way — and whenever a finding
arrives from elsewhere while a pass is still running — hold the revision until that pass lands
and apply every finding as one pass. A reviewer whose input changed mid-read produces findings
against a document that no longer exists, and you cannot tell which of its points still apply.

### 1. Clarify scope

Issues in a solo-maintained package are often underspecified — the maintainer
writes them as reminders to themselves, not as scoped tickets. **The issue text is a starting
point, not a specification.** Drafting a plan from the issue text alone is a
common cause of wasted work here.

The protocol — the ambiguities to enumerate, how to ask, where each outcome is recorded, and
the check that the work is not already done — is in `references/scope-clarification.md`;
search it for `List the ambiguities explicitly`.

### 2. Write the ExecPlan

**Create the feature branch first.** It names the plan's folder, and every stage after this
one assumes it is checked out; the command, the branch-name convention, and why `--no-track`
matters are in
[references/git-and-pr.md](references/git-and-pr.md#before-writing-any-code). Then the plan
goes in that branch's `.plans/` folder, per
**[references/execplan.md](references/execplan.md)** — the format, the mandatory
living-document sections, the skeleton, and the standard acceptance criteria every plan is
measured against. It also owns
[what every file in that folder is called](references/execplan.md#artifact-names), for this
file and for every brief that has to name one.

**The plan's first content is stage 1's questions.** No plan existed when you put them, so
`Questions for the Maintainer` gets every one of them as the opening act of drafting — in the
words you used, dated the day you asked, carrying whatever became of it. Stage 1 is the one
place criterion 20's write-the-entry-as-you-ask rule cannot be followed literally, and this
transcription is what closes it; from here on it applies as written.

### 3. Review the plan *before* writing code

A **plan-review subagent** pass per
**[references/subagents/plan-reviewer.md](references/subagents/plan-reviewer.md)**,
plus the **drift sentinel** pre-implementation pass per
**[references/subagents/sentinel.md](references/subagents/sentinel.md)**.

Skipping the plan-review is the specific failure this checklist exists to prevent. It
catches design bugs paper-reading misses, and it re-checks the facts a scope decision
rests on — including whether the acceptance criteria measure the right observable
behavior.

**Every findings file this stage produces gets a response beside it, named off the round it
answers** — under the names [references/execplan.md](references/execplan.md#artifact-names)
defines. Write and check them the way [stage 6](#6-review-the-implementation) does: from the
findings files item by item, never from a subagent's returned summary, with every numbered
item dispositioned. What the converging round leaves is what the post-execution reviewer
later looks for by name.

**Cap automated plan review at 3 rounds.** If the plan still has Blocking findings after 3
rounds, stop iterating and escalate the remaining open items to the maintainer rather than
spawning round 4.

**Settle the plan's PR count before implementing — one PR or more than one — and write the
answer into the `Decision Log`.** The depth this cycle is running at sets whether an entry is
owed and which passes it waits on; that, the test to apply, and the shape of the entry are in
[references/execplan.md](references/execplan.md#pr-scope-guidance).

### 4. Implement

**Implement inline by default.** You already hold the clarified scope, the ExecPlan, and the
plan-review context, and independent verification is enforced by the separate post-execution
reviewer and drift sentinel in stage 6. When you write the code yourself, implementer.md binds
you as it binds the subagent, from its
[operating procedure](references/subagents/implementer.md#standard-operating-procedure)
through its [§ Escalation](references/subagents/implementer.md#escalation). Where it says to
escalate, stop before the next edit: ask the maintainer if the answer depends on what they want
or widens the scope they confirmed, and otherwise settle it in the `Decision Log`. Commit on
the feature branch as you go, without pushing.

**Delegate to an implementer subagent per
[references/subagents/implementer.md](references/subagents/implementer.md) only as opt-in**
for genuinely context-swamping refactors where isolating verbose tool output outweighs the
handoff cost. When you opt in to delegating, check the brief's `The comment rules, applied`
item before accepting the report: open § "What a comment may assert" and compare (the item
must name the rules that section states, not plausible substitutes, and each `file:line` it
cites must be a line the diff changes that says what the item claims). A failing item is not
fixed by re-running the implementer (it commits as it goes, so a second run has nothing to
apply and reports clean); read the branch's comments and roxygen against that section yourself
instead and fix what breaks it. Hand the implementer its brief's path, never the rules: the
receipt proves reading only while the launch prompt does not carry them.

Version bookkeeping for a user-visible change — the `NEWS.md` bullet, the version bump, the
`inst/CITATION` update — belongs to this stage, not to stage 7; see
[references/git-and-pr.md](references/git-and-pr.md#while-working).

**Re-derive the profile's Public API (§ 8) and Dependencies (§ 10) sections in this stage** on
any PR that moves them (a new export, a new `Imports:` or `Suggests:` entry), using the
commands those sections name and never typing either list. (If you opted in to an implementer
subagent, remember it may not edit `.workflow/`, so you still re-derive § 8 and § 10 yourself.)
Why they are the plan's deliverable rather than a later tidy-up is in
[references/execplan.md](references/execplan.md#conventions-every-plan-should-encode).

### 5. Run the per-PR CRAN gate

Per **[references/cran-gate.md](references/cran-gate.md)** — the exact commands come
from the profile, but the shape is invariant:

    format → document → test → check → spell_check → url_check

Every PR must leave the package CRAN-ready.

If the change claims zero behavior change, run the base-and-head comparison in
[references/cran-gate.md](references/cran-gate.md#differential-verification-for-behavior-preserving-refactors)
§ "Differential verification for behavior-preserving refactors". If it adds or modifies a
`plot()` method, a plotting helper, or a vignette figure, do
[§ "Visual plot inspection"](references/cran-gate.md#visual-plot-inspection). Also time the
suite once in CRAN mode (`NOT_CRAN=false`) per
[§ "CRAN-mode test time"](references/cran-gate.md#cran-mode-test-time) and compare against
the profile's § 2 baseline. Fix what they turn up, commit it, and re-run the gate before
stage 6. Record what you ran and what it showed in the plan.

### 6. Review the implementation

Round 1 spawns **two independent first-round reviewers** in parallel per
**[references/subagents/first-round-reviewer.md](references/subagents/first-round-reviewer.md)**,
alongside the **drift sentinel** post-implementation pass. All three read the diff directly —
never via the author's summary — and the first-round pair receives only its brief, the diff,
and the methodology document (no plan, profile, or other skill files). If the tool that starts
them takes an effort level, start all three at `high`. Later rounds (delta rounds 2–3) use
**[references/subagents/post-exec-reviewer.md](references/subagents/post-exec-reviewer.md)**.

The sentinel's `Verdict: BLOCKED` gates the **push**, not the commit — you (or an opt-in
implementer) commit on the branch as you work, and nothing is published until all reviewers
converge. If the sentinel blocks and the post-exec reviewers report no blockers, **the
sentinel wins**: hold the push until its BLOCKERs are addressed with follow-up commits.
Sentinel `NEEDS_CHANGES` (NOTEs/WARNINGs only) is dispositioned in the response file and PR
description and **never triggers a `sentinel_post_v2.md` re-run**.

**Orchestrator triage of round 1 findings.** Because `first-round-reviewer.md` intentionally
omits a severity rubric, review and answer **every** finding from both round-1 files
(`post_execution_review_a.md` and `post_execution_review_b.md`), regardless of whether the
reviewer put it under `## 1. Blocking` or `## 2. Non-blocking` — writing one response file
per findings file and checking each with `scripts/check-response.R`. Before you act on a
finding, check it against the code or text it names. Fix every real problem this branch
introduced, and give an older one criterion 14's disposition. Answer a wrong finding with the
reason it is wrong. If any fix changes package code, existing assertions, or package metadata
— or resolves a Blocking finding other than a comment- or doc-only edit — spawn round 2 using
`references/subagents/post-exec-reviewer.md` (strictly delta-only). Review-fix commits
touching only comments or docs follow the comment-fix rule below (`check-comment-commit.R`) or
stage 7's draft review without forcing a round-2 code pass, even if the reviewer placed the
item under `## 1. Blocking`. If you dispute a finding, under either heading, say why in the
response file. If it is about what the package's code does, show the command and output that
prove it wrong. If you can't, put the question to the targeted suspicion round below, or to
the maintainer.

**Cap automated post-execution review at 3 rounds per review phase.** The two parallel round-1
reviews count together as round 1, so a post-fix delta pass via `post-exec-reviewer.md` is
round 2 (`post_execution_review_v2.md`). Convergence is zero Blocking findings (non-blocking
streamlining/clarity and pre-existing items in later rounds are dispositioned in the response
file without forcing another round). Stage 7's short draft review does **not** count toward
the 3-round cap, and the 3-round budget restarts for each stage 8 maintainer review round. If
Blocking findings remain after 3 rounds, stop iterating and escalate the remaining open items
to the maintainer rather than spawning round 4.

**When a specific suspicion outlives a round** — a claim corrected before, a header wrong
twice, an assertion whose reach nobody has measured — spend the next round on that question
rather than on another full pass. Brief the role you would otherwise re-spawn with the
suspicion as one or two falsifiable questions about a single artifact, name the tree to run
in, and say that **a null result is reportable**: a battery where nothing goes red is a
finding about the assertions, not the absence of one. Its output is that role's next `_v#`,
per the [roster](references/execplan.md#artifact-names) — and it is not a stage, so no cycle
owes one, not running one is not a finding, and the checklist gains no line.

**Write the response files — the ones
[references/execplan.md](references/execplan.md#artifact-names) names, one answering each
post-execution review file (both round-1 files separately, plus each later `_v#` round) and
one answering the sentinel's post-implementation pass — from the findings files, item by item,
never from a subagent's returned summary.** A summary is
organised around what you asked; a findings file is organised around what the reviewer found,
and they diverge exactly where you did not think to look. Items have been lost in that gap
while the plan recorded them as applied. Every numbered item gets a disposition, "applied"
included; a deferral gets criterion 14's (a)/(b)/(c).

**Check every response against its findings file before the next round or the push:**
`Rscript <skill-root>/scripts/check-response.R <findings> <response>`. It checks every numbered
item in the findings file and prints any the response does not name — including numbered
verifications in § 4, which have been skipped while §§ 1–3 and § 5 were covered.

**When a review flags a comment or `@noRd` roxygen line, fix only the flagged claim (and any
other copies, even outside the PR's files) and delete before correcting.** An unrelated older
false claim noticed nearby goes to the repo's tracking issue as a note, not into the PR. When
a comment's factual claim may be false and adds little, **delete it first** rather than
correcting it; failing deletion, replace it in place rather than expanding it unless the
review asked to restore a missing detail. On a plain `.R`-source package, when a review-round
commit applies only what a review asked for on `#` comments or `@noRd` roxygen, check it
mechanically instead of spawning a subagent code pass:
`Rscript <skill-root>/scripts/check-comment-commit.R <sha>`. It verifies that every touched
file is a modified `.R` file whose code parses identically with comments dropped and that no
documented help text (non-`@noRd` `#'` block) or `NAMESPACE`/Collate roxygen tag changed. A
review-fix commit that passes this check gets no post-execution code pass. (In a generated
`litr` package, comment fixes edit the source `.Rmd` and rebuild `<pkg>/` and `docs/`, so this
`.R`-only script does not apply.)

**Version each response like the findings file it answers, and never overwrite an earlier
one** — `references/execplan.md`, search it for `A later round appends`.

### 7. Close the loop and open the PR

Per **[references/git-and-pr.md](references/git-and-pr.md)**. Before pushing, work the
acceptance criteria from
[references/execplan.md](references/execplan.md#the-standard-acceptance-criteria) rather than
from memory — these are the ones this step turns on:

- **Alignment check** — *not* an acceptance criterion; it lives in
  [draft-reviewer.md](references/subagents/draft-reviewer.md) (and
  [post-exec-reviewer.md](references/subagents/post-exec-reviewer.md)). Does the PR resolve
  the *clarified-scope paragraph*, not a related case? Green tests and an unresolved issue can
  coexist.
- **Disposition sweep** (criterion 14). Every item flagged out-of-scope gets **exactly one**
  of: **(a)** file an issue, **(b)** don't defer — do it now or in a *named* upcoming PR,
  **(c)** drop with reasoning. No fourth, limbo option. Captured in the PR description **and**
  a separate chat message, so the maintainer can override per item. Before filing under (a),
  run the tracker search criterion 14 describes.
- **Unanswered-question sweep** (criterion 20). Every question you put to the maintainer
  carries a dated disposition by now, and the ones ending unanswered go in the same chat
  message as the disposition sweep.
- **Re-derive every claim a command settles at the final commit** (criterion 17) — as a
  checklist, not a glance, and a claim about what a test *covers* is on it beside the numbers.
  Review fixes land *after* the last review ran, so no reviewer has checked them yet.
- **Count the PR body** (criterion 18), and re-count after every edit to it.
- **Decide where each durable finding goes** (criterion 19): a check, a profile gotcha, a
  lesson, or **nothing** — which is the default. Prefer a check; a lesson is what you write
  when you *cannot* mechanize something.

Draft the body in the PR-description file
[references/execplan.md](references/execplan.md#artifact-names) names, under
`# Suggested title` / `# Suggested body`, rewritten to match the branch's *final* scope; pass
only the text under `# Suggested body` to `--body-file`. Then queue and artifact upkeep —
closed issues out of the queue doc, merged branches' `.plans/<branch>/` folders removed.

**Before pushing, get the PR draft reviewed.** Every cycle runs a short draft-review pass by a
fresh draft reviewer
([references/subagents/draft-reviewer.md](references/subagents/draft-reviewer.md))
over the PR-description draft: open each cited issue to verify its claim and status, check the
draft's claims against the branch diff, check
[§ Public text](references/git-and-pr.md#public-text), and — because round-1 reviewers do not
read `plan.md` or the issue — check **plan-vs-code correspondence and issue alignment**:
verify that the finished change resolves the clarified-scope paragraph and delivers what
`plan.md`'s `Purpose / Big Picture` promised (with any intentional gap or deviation recorded
in the `Decision Log` or `Surprises & Discoveries`) and introduces no unmentioned exports,
arguments, or dependencies. If any commit also landed after the last review pass touching
code, tests, package metadata (`R/`, `src/`, `tests/`, `NAMESPACE`, `DESCRIPTION`, or the
`.Rmd` source of a generated package), or user-facing docs (`NEWS.md`, `vignettes/`,
`man/*.Rd`) — excluding review-round `.R` comment-fix commits verified with
`check-comment-commit.R` — include that commit range (`<last-reviewed-sha>..HEAD`) in the same
pass and ask whether any change, or a copy elsewhere of a claim it modifies, crosses the bar
that
[its § Severity and prose bar](references/subagents/draft-reviewer.md#severity-and-prose-bar)
sets for that kind of text. Its output is the post-execution review's next `_v#`, answered as
stage 6 answers a round. If the plan or alignment check finds missing work, review the commits
that supply it as stage 8 reviews new code: a delta-only post-execution pass
(`post-exec-reviewer.md`, next `_v#`) plus the sentinel's post-implementation pass, with a
fresh 3-round cap. Then run the draft review once more. Otherwise, a fix for a Blocking
finding, or any change to package code or to an existing assertion, gets one more draft review
before the push, and only one. If that one finds more code problems, escalate the Blocking
ones to the maintainer and file or drop the rest. A test added for a Non-blocking item gets
none, and neither does a fix to text.

Then push and open the PR targeting `main`.

**If the profile's CI is not `none`**, watch it to completion — `gh pr checks <n> --watch`.
Under `gating`, green is the handoff condition; under `advisory`, report what failed and hand
off anyway, because holding there holds the PR against the profile.

A green local check is evidence about one platform, one R version, and one BLAS; CI is where
cross-platform numeric tolerance, locale-dependent
ordering, and oldrel syntax failures surface. Triage any red explicitly as *your change*,
*a known-flaky job*, or *pre-existing breakage on the base branch* — see
[references/cran-gate.md](references/cran-gate.md#continuous-integration).

Then hand off per the profile's **Governance** field. When handing off for review, **do not
say a posted review will wake this session automatically** — see
[references/harness-notes.md](references/harness-notes.md#known-harness-bugs--dated-verify-before-acting).

### 8. Answer the maintainer's review round

Under the default `solo-maintainer-reviews` the handoff is not the end: comments and requested
changes land on nearly every non-trivial PR, and the commits that answer them are written
*after* every review pass in this cycle has already run. Work them on the same branch:

- **Fetch the PR's comments directly when the maintainer returns to the PR** — run
  `gh pr view <n> --comments` (conversation comments and formal review summaries) and
  `gh api repos/{owner}/{repo}/pulls/<n>/comments` (inline diff review comments) rather than
  relying on automatic delivery (see
  [references/harness-notes.md](references/harness-notes.md#known-harness-bugs--dated-verify-before-acting)).
- **Address the comments there** — one commit per point, and say what you did on each thread,
  including the ones you are disagreeing with and why, in the form
  [§ Public text](references/git-and-pr.md#public-text) gives. Never a new branch, never a
  force-push over what the maintainer was reading.
- **Re-run the per-PR CRAN gate.** It does not downshift here either.
- **Re-derive every claim a command settles at the new final commit** (criterion 17).
  Everything in the PR body was measured at a commit that is no longer the tip; re-count the
  body itself (criterion 18) if you edited it, and correct any number that moved.
- **Apply [stage 6's comment-fix rules](#6-review-the-implementation)** when a review flags a
  comment or `@noRd` roxygen line: change only the flagged claim and its other copies
  (unrelated older nearby claims go to the tracking issue), delete before correcting, and
  verify review-round comment-only `.R` fix commits mechanically with
  `check-comment-commit.R`.
- **Then ask whether a fresh post-execution pass is owed.** The bar is what the new commits
  and PR edits touched:
  - **Code, tests, or package metadata** (`src/`, `NAMESPACE`, `DESCRIPTION`, the `.Rmd`
    source of a generated package, or any `R/` or `tests/` commit that adds or deletes a file,
    changes a non-`.R` file there, or makes `check-comment-commit.R` report executable code or
    `NAMESPACE`/Collate/eval tag changes)
    earn a fresh delta-only post-execution pass plus the sentinel's post-implementation pass,
    converging as stage 6 does (fresh 3-round cap per maintainer review round).
  - **Comment-only `.R` review-fix commits** applying what the review asked for and passing
    `check-comment-commit.R` earn **no** code or sentinel re-review (if the PR body was not
    edited either, no subagent round is owed at all).
  - **User-facing prose commits** (`NEWS.md`, `vignettes/`, `man/*.Rd`, or help-text-only
    roxygen edits in `R/` — with or without regenerated `man/*.Rd` — whose AST and
    `NAMESPACE`/Collate tags are unchanged, so `check-comment-commit.R` reports only
    documented roxygen help text and/or `man/*.Rd`) **or PR-body edits** do not earn a full
    pass; they get stage 7's short draft review
    ([references/subagents/draft-reviewer.md](references/subagents/draft-reviewer.md)) before
    the push.
  When the new commits answer a claim that has now been corrected more than once, the round to
  ask for is [the narrow one stage 6 describes](#6-review-the-implementation), not another
  full pass.
- **Hand back again rather than merging** — still without promising automatic wakeup; a review
  round does not change the Governance field.

---

## Working cadence

- **Planning is the maintainer's to close.** In a "what should I work on next?"
  discussion, converge on the plan and let them make the **explicit pick** before you
  touch code. Don't start implementing mid-discussion.
- **Once a target is picked, keep going until an unmerged PR blocks you.** Don't pause for a
  go-ahead between phases or PRs. Take each one end to end — implement → gate → review → open
  PR — committing and pushing to its branch on green **without** asking (staging only the
  relevant files). Start a phase that needs nothing from an open PR on its own branch from
  `main`. When the next phase depends on an unmerged PR, **stop and hand off** rather than
  stacking branches unasked. Stack only when the maintainer explicitly asks, following
  [references/git-and-pr.md](references/git-and-pr.md#gotchas-learned-the-hard-way).

---

## Downshifting

A lighter cycle for a genuinely small or dev-tooling PR comes at one of the two bars the
governing rules at the top of this file set — reduced depth, or not running the stage at
all — and conflating them is how the gates get skipped. Neither bar is cleared by the table
below: `ask to drop` marks a request you may make, not permission already granted.

**Either way, record it in the ExecPlan's `Decision Log` with the date** — which stage, which
of the bars above, and for a drop, the maintainer's yes. The draft reviewer checks that a
thinned or dropped stage was authorized, and it reads the log rather than the chat the
announcement happened in; without an entry there it cannot tell an authorized drop from a
stage nobody ran.

| Change | Plan review | Sentinel | Implementation | Post-exec review | CRAN gate |
|---|---|---|---|---|---|
| Trivial one-liner: no math, no exports, no S3 contracts, no error handling | ask to drop | ask to drop; else post only | inline | **always** | **always** |
| Small fix (≤ 10 lines) touching behavior | yes | post only | inline | **always** | **always** |
| Anything else | yes | yes (×2) | inline (subagent opt-in) | **always** | **always** |

**The CRAN gate and the post-execution review never downshift, and there is no lighter
version to ask for.** The post-exec pass reads the actual diff rather than the plan; the
sentinel is the only other pass that does, so once the maintainer grants the trivial row's
drop, the post-exec pass is the only look anyone takes at what landed.

---

## Where things live

| Path | Lifetime | Tracked? | Contents |
|---|---|---|---|
| `.workflow/PROFILE.md` | persistent | gitignored | this repo's facts: commands, authority, conventions, gotchas |
| `.workflow/*.md` (other) | persistent | gitignored | repo-local prioritization / queue / project notes |
| `.plans/<branch>/` | per-branch | gitignored | ExecPlan, review rounds, PR-description draft — [execplan.md](references/execplan.md#artifact-names) names each one |
| `.plans/<branch>/scratch/` | per-branch | gitignored | one subdirectory per subagent, each deleting only its own — never in `R/` or `tests/` |
| `.plans/code-review-<date>/` | per-review | gitignored | periodic-review agent reports; keep the latest, prune the rest |
| `.plans/code-review-<date>/scratch/` | per-review | gitignored | one subdirectory per lens agent, each deleting only its own — never in `R/` or `tests/` |
| `.plans/follow-ups/` | until filed | gitignored | issue drafts awaiting filing — delete each once its issue exists |
| `AGENTS.md` / `CLAUDE.md` | persistent | **tracked, or gitignored** — see below | repo entry point; points here and at the profile |

Branch `feat/s3-class-16` → folder `.plans/feat-s3-class-16/` (slashes become dashes).

**`.workflow/` and `.plans/` are gitignored, so nothing in them has a history.** Copy
`.workflow/PROFILE.md` somewhere safe before anything that removes ignored files, such as
`git clean -x`: a deletion there is permanent.

**Whether `AGENTS.md` / `CLAUDE.md` is tracked is the repo's choice, so read the repo's
`.gitignore` before you decide which rule applies to an edit** — `references/adoption.md`,
search it for `Whether that file is tracked is the repo's choice`. Editing a tracked one is a
branch and a PR like any other tracked file.

**On `main`.** This skill writes `main` throughout for the default branch, because that is
what most R packages use. **Wherever it appears in a command, substitute the profile's
actual default branch** — `master` and `devel` are both common, and Bioconductor's model
depends on it.

Keep every persistent doc in a **single present-tense state**. Don't bolt on dated
"refreshed YYYY-MM-DD" sections — they go stale immediately and force the reader to
reconcile old body against patch. A past PR that anchors a principle gets folded into
the prose ("PR #47 illustrates Tier 0…"). "What's currently in flight" belongs in the
issue tracker, not in a process doc.

---

## Reference map

| Read this, or run it | When |
|---|---|
| **[references/scope-clarification.md](references/scope-clarification.md)** | Turning an underspecified issue into a confirmed scope paragraph, before any plan exists |
| **[references/execplan.md](references/execplan.md)** | Drafting or revising an ExecPlan; checking acceptance criteria |
| **[references/cran-gate.md](references/cran-gate.md)** | The R edit/test loop, the per-PR gate, formatting, CI, test discipline, export discipline, decoding R errors, code-vs-spec drift |
| **[references/git-and-pr.md](references/git-and-pr.md)** | Branching, committing, NEWS conventions, PR description style, stacked PRs, branch-protection contexts, git foot-guns, what Governance changes |
| **[references/subagents/plan-reviewer.md](references/subagents/plan-reviewer.md)** | Briefing the pre-implementation plan reviewer |
| **[references/subagents/implementer.md](references/subagents/implementer.md)** | Opt-in delegated implementation (and the comment rules for stage 4) |
| **[references/subagents/sentinel.md](references/subagents/sentinel.md)** | Briefing the drift sentinel (both passes) |
| **[references/subagents/first-round-reviewer.md](references/subagents/first-round-reviewer.md)** | Briefing the parallel round-1 post-execution reviewers (stage 6 round 1) |
| **[references/subagents/post-exec-reviewer.md](references/subagents/post-exec-reviewer.md)** | Briefing the post-execution reviewer for stage 6 delta rounds 2–3 and stage 8 code/test/metadata review rounds |
| **[references/subagents/draft-reviewer.md](references/subagents/draft-reviewer.md)** | Briefing the draft reviewer for stage 7's mandatory draft review and stage 8 prose/PR-body-only review rounds |
| **[guides/periodic-review.md](guides/periodic-review.md)** | Running the quarterly codebase sweep — occasional, opt-in |
| **[guides/litr.md](guides/litr.md)** | Only if the package is built from a source document rather than `R/` |
| **[guides/blas-failures.md](guides/blas-failures.md)** | CRAN reports a failure on an alternative BLAS, or before submitting a package whose tests compare separately computed results |
| **[references/object-systems.md](references/object-systems.md)** | Any work touching classes, methods, dispatch, or validators — S3, S4, R6, or S7 |
| **[references/harness-notes.md](references/harness-notes.md)** | Once per session, before spawning any subagent — how your harness spawns them, the absolute-path rule, and the known harness bugs |
| **[references/lessons.md](references/lessons.md)** | Something surprising just happened; or pre-empting known failure modes in a plan |
| **[references/adoption.md](references/adoption.md)** | Setting the skill up in a new package — deriving the profile field by field |
| **[templates/PROFILE.md](templates/PROFILE.md)** | The profile form itself |
| **[scripts/check-profile.R](scripts/check-profile.R)** — *run it, don't read it* | Checking a filled-in profile against the current template — every session, as the last act of Step 0, and again at adoption once the profile is filled in |
| **[scripts/check-response.R](scripts/check-response.R)** — *run it, don't read it* | Checking that a response file names every numbered item in its findings file — after writing every response, before the next round or the push |
| **[scripts/check-comment-commit.R](scripts/check-comment-commit.R)** — *run it, don't read it* | Verifying that a review-round comment-fix commit keeps identical AST and touches no documented help text or namespace tags — in place of a subagent code pass |

---

## Bootstrapping a repo

If the current R package repo has no `.workflow/PROFILE.md`, **follow
[references/adoption.md](references/adoption.md)** — search it for `bootstrap-repo.sh`. It
owns the scaffold command together with the tracked files that command edits and the commit
the maintainer has to land, a per-field table of the command that derives each profile answer a
command can settle, the rule that anything you couldn't derive gets marked as inherited rather
than stated, and a first-run verification pass to do before any real cycle. Several of this
workflow's serious failures came from a profile that was wrong; deriving it is the job, and
guessing at it is the failure.

---

## Hard prohibitions

- **Never commit directly to the default branch.** Every change goes through a branch and
  a PR — even a one-liner. Whether you may *merge* that PR is the profile's **Governance**
  field; when it is silent, you may not.
- **Never hand-edit generated files** — `man/*.Rd` and `NAMESPACE` come from roxygen;
  in a litr package, the entire built package directory and site come from the source
  `.Rmd`. Edit the source and re-run the generator.
- **Never change the repo's formatting regime as a side effect of another change**, and
  never install or upgrade a formatter without an explicit yes. A whitespace-only reformat is
  its own deliberate PR, or it doesn't happen.
- **Never claim tests pass from an empty failure-grep, and never from a missing summary line
  either.** (Why a missing line is a finding, and what to read instead, are in § Test
  discipline in `cran-gate.md`.)
- **Never let a deferred item end the cycle without an (a)/(b)/(c) disposition.**
- **Never introduce a new dependency casually.** CRAN reviewers scrutinize them; adding
  one is a decision to confirm with the maintainer, not a convenience.
- **Never add to the public API "just in case."** For a CRAN package, an export is a
  one-way door.
- **Never name a private person or quote private correspondence in public text.** Issues, PRs,
  comments, commit messages and tracked files are public under the maintainer's name, and an
  edit does not undo a slip. The rule is in
  [references/git-and-pr.md](references/git-and-pr.md#public-text).
