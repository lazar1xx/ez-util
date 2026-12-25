# How cloud sessions behave

Checked against Claude Code's documentation on December 24, 2026.

## Usage limits

- A cloud session shares the plan's usage limits with everything else on the account. Agents working at the same time use it up faster.
- When a limit is reached, Claude Code normally waits and carries on after the reset, up to three times in a row. The documentation does not promise this for every kind of cloud session. **So work as if the session can stop at any moment.**
- Finish one task, commit, push, update `PROGRESS.md`, then start the next. Never leave more than one task's work unpushed.

## If the session stops

- The machine pauses after a few idle minutes and can be replaced later. Anything not pushed is lost, and running agents stop.
- A new session starts from GitHub, reads `PROGRESS.md`, and continues from the first task that is not done.
- At the start, a session writes its own ID and the time on the `Active session` line in `PROGRESS.md` and pushes that. `echo $CLAUDE_CODE_REMOTE_SESSION_ID` gives the ID. Update the time with every commit.
- Before every commit, run `git pull --rebase`. If the `Active session` line now names a different session, stop: another session has taken over.

## GitHub

- The branch is `claude/easy-util-build`. Pushes go to branches only. Tags and branch deletions are refused.
- `gh pr` and `gh issue` do not work here. Use the built-in GitHub tools, or `gh api repos/{owner}/{repo}/...`.
- Test results come back on the branches `ci-results-server`, `ci-results-win11` and `ci-results-server22`. `tools/ci-results.sh` waits for them and prints them.
- Standard runs are free on public repositories. The `windows-11-arm` machine works only while the repository is public.

## Network and tools

- The default network level reaches GitHub, package registries and `packages.microsoft.com`. Many other sites are refused from the shell. Use the web search and fetch tools for reading.
- PowerShell is not installed at first. `tools/setup-cloud.sh` adds it, with Pester. It worked on a Linux machine like this one on December 24, 2026.
- `tools/shoot-mockup.sh` uses the installed Chrome to picture every approved screen.
- A command may run for 10 minutes at most in the foreground.

## When something is refused

If a tool, command or file is refused by a rule, do not look for a way around it. Note it in `PROGRESS.md`, do something else, and tell the owner exactly what was refused and what it was for.

## Agents

- Use ordinary agents (subagents). The separate "agent teams" feature is experimental, costs more, and its members do not wait and continue by themselves after a limit.
- Give each agent a name when you start it, so agents can message each other.
