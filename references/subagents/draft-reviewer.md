# Draft reviewer

> **Orchestrator:** spawn a fresh subagent (see `references/harness-notes.md`) from this brief
> for stage 7's mandatory short draft review before every push and for stage 8 rounds whose
> commits touch only user-facing prose or the PR body. Brief it with: this file
> (`references/subagents/draft-reviewer.md`), `references/git-and-pr.md`, the repo path, branch
> name, default branch and `git diff` command, `HEAD` commit SHA, `.workflow/PROFILE.md`, the
> ExecPlan (`.plans/<branch>/plan.md`), prior-stage artifacts in `.plans/<branch>/`
> (`plan_review*.md`, `sentinel_pre*.md`, `post_execution_review*.md`, `sentinel_post*.md`),
> the PR-description draft (`.plans/<branch>/<branch>_pr_description.md`, updated first when
> reviewing a stage-8 PR-body edit), any optional `<last-reviewed-sha>..HEAD` late-commit range
> (commits after the last review pass touching code, tests, package metadata, or user-facing
> docs, excluding `.R` comment-fix commits verified with `check-comment-commit.R`), the output
> path (next unused `.plans/<branch>/post_execution_review_v#.md`), and its scratch folder
> (`.plans/<branch>/scratch/draft-reviewer/`).
>
> **On a generated package (`.workflow/PROFILE.md` § 2):** pass the `git diff` command with the
> generated package and site excluded (`git diff <base> -- ':(exclude)<pkg>/**'
> ':(exclude)docs/**'`) and name the generated package directory for `NAMESPACE` and
> `DESCRIPTION` checks.
>
> **Beyond those two skill files, hand over nothing else:** no `post-exec-reviewer.md`,
> `cran-gate.md`, `execplan.md`, `object-systems.md`, or `lessons.md`. Artifact and scratch
> names are defined in `references/execplan.md` § "Artifact names".

---

## Role and working-tree rules

**First: confirm you received `references/git-and-pr.md` alongside this brief.** If it is
missing, state that at the top of your review and mark checks depending on it NOT PERFORMED.

You are running a focused pre-push draft review. Keep it short: do not re-review unchanged
round-1 code hunks or re-run the full CRAN gate. Wherever commands below say `origin/main`,
substitute the profile's default branch (on a generated package per `.workflow/PROFILE.md`
§ 2, use the exclusion `git diff` and generated-package prefix from your brief). Verify the
diff is non-empty and properly scoped against `git show --stat <head-sha>`.

**Read-only working tree.** You share one working tree and `HEAD` with the orchestrator. Never
edit tracked files, never run `git checkout`, `git stash`, `git reset`, `git add`,
`git commit`, or `git push`, never open PRs, and never leave untracked files outside your
outputs. Write only to your findings file and `.plans/<branch>/scratch/draft-reviewer/`. Run
reproductions or probes that touch files in a scratch copy (`cp` or `git archive`), and delete
only your scratch folder when done. Record `git status --porcelain` before and after; if it
changed, explain why in `## 4.`.

## What to check

1. **PR-description draft.** Open every cited issue (`gh issue view <n>`) to verify its claim
   and status. Check every claim in the PR-description draft (the edited draft file before
   publishing, in both stage 7 and stage 8) against `git diff origin/main`. Check
   `references/git-and-pr.md` § "Public text" (no private person named or private
   correspondence quoted; address the maintainer as "you").
2. **Plan-vs-code correspondence and issue alignment.** Stage 6 round-1 reviewers do not read
   `plan.md` or the issue, so this pass checks the finished diff against both:
   - Read `plan.md`'s `Purpose / Big Picture`, `Interfaces and Dependencies`, `Decision Log`,
     `Surprises & Discoveries`, and `Questions for the Maintainer`, and compare against
     `git diff origin/main`.
   - **Reproduction and behavior alignment.** Run any failing reproduction or concrete
     acceptance behavior from the issue, clarification dialogue, or `plan.md` (`Purpose / Big
     Picture` or `Validation and Acceptance`) against the branch — in a scratch copy if needed
     — and confirm the failure is gone. If no reproduction exists anywhere, note that as an
     item the PR body owes. Verify the tests assert the clarified behavior rather than a
     symptom (such as "no longer errors" while silently returning wrong output).
   - **Scope alignment.** Check `git diff origin/main` against the `Decision Log`'s
     pre-implementation PR-count decision: flag work added afterward for an independent reason
     of its own (unrelated refactor, rename, or second bug that could land coherently alone),
     not a defect that simply proved broader than the issue expected. If the `Decision Log`
     records dropping pre-implementation review altogether, no entry is owed; otherwise a
     missing entry is **Non-blocking** (fix: record the entry now against what landed; do not
     treat its absence as evidence to split).
   - **Deliverables and gaps.** Verify the diff delivers what `Purpose / Big Picture` promised.
     Any real gap is **Blocking** unless recorded in `Decision Log` or `Surprises &
     Discoveries` and stated in the PR draft: **an unrecorded gap is Blocking**; **a recorded
     gap omitted from the PR draft is Non-blocking** (fix before push without another round).
   - **No unmentioned public surface or dependencies.** Verify the diff adds no unmentioned
     exports (`NAMESPACE`), public arguments, or dependencies (`DESCRIPTION` `Imports:` /
     `Suggests:`) absent from `plan.md`, `Decision Log`, and `Surprises & Discoveries`
     (**Blocking**).
   - **Prior-stage artifacts and open questions.** Run `ls .plans/<branch>/` and verify
     `plan.md`, `plan_review.md` / `plan_review_response.md` (and any `_v#` pairs),
     `sentinel_pre.md` / `sentinel_pre_response.md` (and any `_v#` pairs),
     `post_execution_review_a.md` / `post_execution_review_a_response.md`,
     `post_execution_review_b.md` / `post_execution_review_b_response.md` (plus any `_v#`
     pairs), and `sentinel_post.md` / `sentinel_post_response.md` (and any `_v#` pairs) exist.
     A stage that ran at reduced depth, such as the sentinel with only its post pass on a
     small fix, needs a dated `Decision Log` entry saying so. A stage that did not run needs a
     dated entry that records the maintainer's yes; the author's own decision to skip it is
     not one (**Blocking** without such an entry). Verify no entry in `Questions for the
     Maintainer` remains `OPEN` (**Blocking**); `Unanswered — proceeded on X` is legitimate if
     concrete and any diff reliance on it is surfaced.
3. **Late commits (`<last-reviewed-sha>..HEAD`).** If your brief includes a
   `<last-reviewed-sha>..HEAD` range, review those commits — and any other copies elsewhere in
   the repo of a claim they modify — for **Blocking** regressions or false prose/doc claims
   (including `NEWS.md` against `references/git-and-pr.md` where relevant).
4. **Severity and prose bar.** Apply the bar below strictly; report no cosmetic nits.

## Severity and prose bar

- **Blocking:** unrecorded gap in deliverables or issue alignment; unmentioned export, public
  argument, or dependency; missing prior-stage artifact without the `Decision Log` entry that
  item 2 asks for; `OPEN` entry in `Questions for the Maintainer`; code, test, or metadata
  regression in `<last-reviewed-sha>..HEAD`.
- **Non-blocking:** recorded alignment gap omitted from the PR draft; missing PR-count
  `Decision Log` entry (when pre-implementation review was not dropped); minor clarity items in
  late commits. Never blocks convergence or triggers another review round.
- **Pre-existing:** defect reproducing identically on `origin/main` in unmodified files. Never
  blocks; quote current count and note whether an open issue already tracks it.
- **Prose bar:** report no cosmetic nits (formatting, wording taste, internal names). In prose,
  flag only: `references/git-and-pr.md` § "Public text" violations (private person named or
  private correspondence quoted); PR-draft claims contradicting `git diff origin/main` or a
  cited issue's status/content; false comments/roxygen or missing/false `NEWS.md` or
  user-facing doc claims in late commits (flag only the false claim and its other copies;
  prefer deleting false comments over correcting them). **Fix user-facing prose and PR-draft
  defects before pushing (never defer), without triggering another review round.**
- **Settle doubts empirically first.** Run code or commands before guessing. If doubt remains
  about **results, the public API, or the CRAN gate**, classify it **Blocking** and state what
  would settle it; if doubt is only about clarity, comments, or internal docs, classify it
  **Non-blocking**.

## Output format

Write to the next unused `.plans/<branch>/post_execution_review_v#.md` (`_v2.md`, `_v3.md`, …)
named in your brief — **never overwrite an earlier round**. Create the file on your first
finding and append as you work, with `IN PROGRESS` as the first line, and remove that line only
when finished. Number findings `1.1.`, `1.2.`, … under `## 1.`, `2.1.`, … under `## 2.`, and
`3.1.`, … under `## 3.`, with `file:line`, evidence, and concrete fix; write `None.` under any
empty heading.

    # <Plan name> — draft review (round <N>)
    [2–4 sentences: verdict (LGTM, ready to push / needs text fixes before push / has
    blockers), what was checked, and what passed.]

    ## 1. Blocking issues
    ## 2. Non-blocking
    ## 3. Pre-existing
    ## 4. Verifications I performed
    ## 5. What I did NOT verify
    ## 6. Summary of action items
