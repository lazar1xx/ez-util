# Files Claude Code sets up itself

These files change how Claude behaves or what GitHub runs, so the unpack step does not create them. The lead creates each one with its normal file tool, under this session's own permissions.

**If a file is refused, stop trying that file.** Do not save it another way. Tell the owner which file it was and what it is for, then use the fallback below.

| File | What it is for | If refused |
| --- | --- | --- |
| `.github/workflows/tests.yml` | Runs every check on two Windows machines | **Tell the owner straight away.** He can add it on GitHub: Add file, Create new file, type the name, paste the text. Without it nothing is tested on Windows, so mark every Windows check "not tested". |
| `.github/workflows/release-preview.yml` | Lets the owner publish a preview with one tap, later | Leave it for the morning |
| `CLAUDE.md` | Makes every new session read the rules | Every brief starts with "Read docs/TEAM.md, Project rules" |
| `.claude/agents/*.md` | Saves the eight roles | Paste the role from `docs/TEAM.md` into the agent's instructions |

## CLAUDE.md

```markdown
# Easy Util

A free, open source Windows 11 app that cleans up any PC and gets it ready for gaming.

Before anything else, read "Project rules" in docs/TEAM.md and follow them. Then read PROGRESS.md.

| Need | Read |
| --- | --- |
| Final choices | docs/DECISIONS.md |
| Tasks and testing | docs/BUILD-PLAN.md |
| Look and motion | docs/DESIGN.md, design/mockup.html |
| Exact settings | config/*.json, docs/SETTINGS.md |
| Known traps | docs/GOTCHAS.md |
| Test results and sources | docs/RESEARCH.md |
| How cloud sessions behave | docs/SESSION-NOTES.md |

Read only what your task needs.

- Work on the branch claude/easy-util-build. Only the lead commits. Update PROGRESS.md in the same commit as the work.
- Code runs in Windows PowerShell 5.1. Scripts, XAML and JSON stay plain ASCII.
- Before a push: pwsh -NoProfile -File tests/run.ps1 -Out /tmp/out
- After a push: tools/ci-results.sh
```

## .claude/agents

One file for each role in `docs/TEAM.md`, named after the role. The text below the front matter is the role's paragraph, plus its "Owns" and "Reads" lines. Start every one with: "Follow Project rules in docs/TEAM.md."

For the roles that build (engine-builder, ui-builder, windows-specialist, test-engineer):

```markdown
---
name: engine-builder
description: Builds the engine of Easy Util - applying changes, Windows defaults, restore point, background jobs and the build script.
model: sonnet
disallowedTools: Agent
maxTurns: 80
---
```

For safety-reviewer and design-reviewer, which never edit:

```markdown
---
name: safety-reviewer
description: Tries to prove a change unsafe before a phase closes. Read only.
model: inherit
disallowedTools: Agent, Edit, Write, NotebookEdit
maxTurns: 40
---
```

design-reviewer uses the same lines with `model: sonnet`. fact-checker and improver use `model: sonnet`, `disallowedTools: Agent` and `maxTurns: 40`.

## .github/workflows/tests.yml

```yaml
# Runs every check on real Windows machines, then saves the report and the
# screenshots to a branch, so a cloud session can read them with plain git.
name: tests
on:
  push:
    branches: [main, 'claude/**']
  workflow_dispatch:
permissions:
  contents: write
concurrency:
  group: tests-${{ github.ref }}
  cancel-in-progress: true
jobs:
  windows:
    strategy:
      fail-fast: false
      matrix:
        include:
          - { os: windows-latest, name: server }
          - { os: windows-11-arm, name: win11 }
    runs-on: ${{ matrix.os }}
    timeout-minutes: 30
    steps:
      - uses: actions/checkout@v4
      - name: Run every check in Windows PowerShell 5.1
        id: tests
        continue-on-error: true
        shell: cmd
        run: powershell -NoProfile -ExecutionPolicy Bypass -File tests\run.ps1 -Out out
      - name: Save the report and screenshots to a branch
        if: always()
        shell: bash
        env:
          GH_TOKEN: ${{ github.token }}
        run: |
          mkdir -p out && cd out
          echo "$GITHUB_SHA" > commit.txt
          echo "${{ steps.tests.outcome }}" > result.txt
          rm -rf .git && git init -q
          git checkout -q -b "ci-results-${{ matrix.name }}"
          git config user.name "easy-util-ci"
          git config user.email "ci@users.noreply.github.com"
          git add -A && git commit -qm "Results for $GITHUB_SHA"
          git push -qf "https://x-access-token:${GH_TOKEN}@github.com/${GITHUB_REPOSITORY}.git" "ci-results-${{ matrix.name }}"
      - name: Fail the run if a check failed
        if: steps.tests.outcome != 'success'
        shell: bash
        run: |
          cat out/report.txt
          exit 1
```

This workflow has not run yet. If the first run fails because of the workflow itself, fix it before anything else. Check that `actions/checkout` is on its current version.

## .github/workflows/release-preview.yml

```yaml
# The owner starts this by hand: GitHub, Actions, release-preview, Run workflow.
# Agents never start it.
name: release-preview
on:
  workflow_dispatch:
    inputs:
      tag:
        description: 'Version, such as v0.1.0-preview'
        required: true
permissions:
  contents: write
jobs:
  release:
    runs-on: windows-latest
    steps:
      - uses: actions/checkout@v4
      - name: Build the single script
        shell: cmd
        run: powershell -NoProfile -ExecutionPolicy Bypass -File build.ps1
      - name: Publish it as a preview
        shell: bash
        env:
          GH_TOKEN: ${{ github.token }}
          TAG: ${{ inputs.tag }}
        run: gh release create "$TAG" dist/easy-util.ps1 --prerelease --target "$GITHUB_SHA" --title "Easy Util $TAG" --generate-notes
```

A preview does not count as GitHub's "latest" release, so the README's command must point at the exact version: `releases/download/<tag>/easy-util.ps1`.
