---
name: address-pr-comments
description: >-
  Find unresolved GitHub PR review comments via the gh CLI, address each one
  (fix the code or, if a fix isn't appropriate, reply explaining why), then
  resolve every thread, posting without asking for approval. Use when the user
  asks to address, fix, or resolve PR/review comments, or invokes
  /address-pr-comments.
disable-model-invocation: true
---

# Address PR Comments

Use ONLY the `gh` CLI for every GitHub operation in this skill (fetching, replying, resolving). Do not use any GitHub MCP server or editor GitHub extension tools: they can't see private repos that `gh` can.

**Running this skill is the user's approval to post replies and resolve review threads on this PR.**
Don't show drafts, ask for confirmation, or stop partway to check in. The one exception: if you
loaded this skill without the user asking you to address PR comments, ask before posting or
resolving anything.

## Definition of done

The run is not finished until all of these are true:

1. Every review thread on the PR is resolved, confirmed by querying GitHub again (Step 7), not
   from memory.
2. Every thread you didn't fix has a reply explaining why.
3. If you changed any file, you did the `local-code-review` pass (Step 5).

After Step 2, create a todo list (with your todo tool if you have one, otherwise a markdown
checklist in chat): one item per unresolved thread, then "run tests and lint", "local-code-review",
"reply to and resolve threads", and "verify no unresolved threads remain". Keep these items until
they're done. If other instructions you follow during the run (such as `local-code-review`) ask for
a todo list, add to this one instead of replacing it.

## Step 1: Identify the PR

- If a PR number/URL is given, use it. Otherwise resolve the current branch's PR:

```bash
gh pr view --json number,title,url
```

## Step 2: Fetch unresolved review threads

The REST API (`gh api repos/{owner}/{repo}/pulls/{number}/comments`) does not expose resolution
state — use the GraphQL API instead. `--paginate` fetches every page, so no thread is missed:

```bash
gh api graphql --paginate -f owner='<owner>' -f repo='<repo>' -F number=<number> -f query='
query($owner: String!, $repo: String!, $number: Int!, $endCursor: String) {
  repository(owner: $owner, name: $repo) {
    pullRequest(number: $number) {
      reviewThreads(first: 100, after: $endCursor) {
        pageInfo { hasNextPage endCursor }
        nodes {
          id
          isResolved
          path
          line
          comments(first: 20) {
            nodes { id databaseId author { login } body path diffHunk }
          }
        }
      }
    }
  }
}
'
```

Filter to `isResolved: false` nodes. Each thread's `id` (e.g. `PRRT_...`) is needed to resolve it
later; the `databaseId` of its first comment is needed to reply. If there are many threads, save the
JSON to a temp file and read it rather than parsing inline.

## Step 3: Address each unresolved thread

For every unresolved thread, read the file/line referenced and understand the reviewer's concern
before touching anything — some bots (e.g. optibot) restate stale line numbers after later
commits shift the diff, so verify against the current file contents, not just the diff hunk.

Then decide, per thread:

- **Fix it** — the concern is valid and in-scope. Make the minimal code change that addresses it.
  Update/add specs covering the change. Prefer matching existing patterns in the surrounding code
  over inventing new ones.
- **Reply instead** — the concern is a false positive, already handled by the current code, a
  question, out of scope, a deliberate tradeoff, something that needs a decision you can't make, or
  you disagree. Write a short reply explaining why; you'll post it in Step 6. Say only what's true:
  don't claim a fix you didn't make or promise follow-up work nobody agreed to.

Don't batch unrelated fixes into one giant diff-reading pass; address threads one at a time so each
fix can be tied back to its thread.

## Step 4: Verify fixes

Before resolving anything, run the affected tests and linter for changed files (see the repo's own
skills for the exact test/lint commands, e.g. `soraban-running-rspecs` / `soraban-running-rubocop`
in this repo, or the project's standard test runner otherwise). Fix any failures before proceeding.

## Step 5: Review the changes

**This step is required whenever Step 3 changed any file.** Skip it only if Step 3 changed no files (every thread got a comment-only reply). Do not start Step 6 until this step is done. Checking your own diff from memory doesn't count: open the review instructions with your file-reading tool, even if you think you know what they say.

`local-code-review` can only be started by the user as a slash command, so it won't show up in your list of available skills and you can't invoke it as a tool. Instead, read its instructions from `~/.cursor/skills/local-code-review/SKILL.md` and follow them yourself, from its mandatory `git diff HEAD` first step through applying the appropriate fixes. If that file doesn't exist, review `git diff HEAD` yourself for correctness, security, clarity, reuse, and consistency, using its priority emojis (🟣 SHOULD FIX, 🔴 HIGH, 🟡 MEDIUM, 🟢 LOW).

Output the review report in chat, fix any valid findings, and re-run the affected tests/lint from Step 4 before moving on.

The review report, including its Conclusion and Suggested Follow-ups, is **not** the end of this run. Continue to Step 6 in the same turn.

## Step 6: Reply to and resolve every thread

Do this now, without asking first. Every unresolved thread gets resolved:

- **Fixed:** resolve it, no reply needed.
- **Not fixed:** post your reply, then resolve it. If an earlier run already posted a reply that
  still applies, don't post it again; just resolve.

Post a reply on the thread's first comment:

```bash
gh api repos/<owner>/<repo>/pulls/<number>/comments/<databaseId>/replies -X POST \
  -f body="<explanation of why this isn't being fixed>"
```

Resolve a thread:

```bash
gh api graphql -f query='
mutation {
  resolveReviewThread(input: {threadId: "<PRRT_thread_id>"}) {
    thread { id isResolved }
  }
}
'
```

Multiple threads can be resolved in one GraphQL call by aliasing each mutation (`t1: resolveReviewThread(...) { ... }`, `t2: ...`).

## Step 7: Verify nothing is left unresolved

Always run this, even if every mutation appeared to succeed:

```bash
gh api graphql --paginate -f owner='<owner>' -f repo='<repo>' -F number=<number> -f query='
query($owner: String!, $repo: String!, $number: Int!, $endCursor: String) {
  repository(owner: $owner, name: $repo) {
    pullRequest(number: $number) {
      reviewThreads(first: 100, after: $endCursor) {
        pageInfo { hasNextPage endCursor }
        nodes { id isResolved path line }
      }
    }
  }
}
' --jq '.data.repository.pullRequest.reviewThreads.nodes[] | select(.isResolved == false)'
```

No output means you're done. If it prints any thread, handle it (a thread added during the run
starts at Step 3) and run the check again. If a reply or resolve call keeps failing (for example,
you lack permission), report the thread and the error instead of saying the run is complete.

## Step 8: Summarize

Report back:

- Per thread: what was fixed (with file/line references), or the reply you posted, so the user can
  follow up or unresolve it
- What tests/lint were run
- What the `local-code-review` pass found and fixed (or, if it was skipped, why)
- The result of the Step 7 check
- If you changed files that aren't committed and pushed, say so: the threads are resolved, but the
  PR doesn't have the fixes yet
