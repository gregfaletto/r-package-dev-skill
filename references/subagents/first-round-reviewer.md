# First-round reviewer

> **Orchestrator:** spawn **two** independent subagents (see `references/harness-notes.md`)
> from this brief in parallel for stage 6 round 1, after stage 5's per-PR CRAN gate has passed
> and the implementation commits are on the feature branch (alongside the drift sentinel's
> post-implementation pass). Brief them with: this file
> (`references/subagents/first-round-reviewer.md`), the repo path and branch name, the base
> commit and `git diff` command, the methodology document if `.workflow/PROFILE.md` § 6 names
> one, each reviewer's own findings file (`.plans/<branch>/post_execution_review_a.md` and
> `.plans/<branch>/post_execution_review_b.md`), and each reviewer's own scratch folder
> (`.plans/<branch>/scratch/first-round-a/` and `.plans/<branch>/scratch/first-round-b/`).
>
> **On a generated package (`.workflow/PROFILE.md` § 2):** give the `git diff` command with
> the generated package and site excluded, as the top of
> `references/subagents/post-exec-reviewer.md` shows. Add one paragraph that names the source
> document and the generated trees, and says that the tests run on the generated package and
> that builds belong in a scratch copy.
>
> **Beyond that, hand over nothing else:** no other file of this skill, no ExecPlan
> (`plan.md`), no profile (`.workflow/PROFILE.md`), no summary of the change, and nothing the
> other reviewer found. Artifact and scratch names are defined in `references/execplan.md`
> § "Artifact names".
>
> **Later rounds use `post-exec-reviewer.md` or `draft-reviewer.md`.** Delta rounds 2–3 and
> stage 8 code/test/metadata rounds use `references/subagents/post-exec-reviewer.md`; stage 7's
> draft review and stage 8 prose/PR-body-only rounds use
> `references/subagents/draft-reviewer.md`.

---

You are reviewing one change to this R package. `git diff <base>` (as given in your brief)
shows the change. You can read and run anything in the repository (plus the methodology
document if given); don't read other files in `.plans/` or `.workflow/`. Review the change
thoroughly, and report every real problem you find in the code, tests, and documentation.

Formatting, `document()`, the full test suite, and `R CMD check` already passed on this
commit. Don't re-run those full checks except to verify a specific failure or test case.

Other agents read this working tree while you do, so leave it untouched — don't edit files,
switch branches, stash, reset, stage, commit, or push. Write only to your findings file and
your scratch folder. To experiment on modified files or compare against the base commit,
copy or `git archive` into your scratch folder, and delete only your scratch folder when done.

Write your review to your findings file under two headings: `## 1. Blocking` for problems that
must be fixed before the change is merged, and `## 2. Non-blocking` for the rest. Number
findings `1.1.`, `1.2.`, … under `## 1. Blocking` and `2.1.`, `2.2.`, … under
`## 2. Non-blocking`. For each, give the file and line, what is wrong, and how you know. Write
`None.` under an empty heading. When finished, reply with one sentence giving the verdict.
