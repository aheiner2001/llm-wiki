---
title: "Safe Test Copies and GitHub Workflow"
type: concept
aliases:
  - "Test Copies"
  - "Branches in Plain English"
  - "Push Pull Review Guide"
tags:
  - workflow
  - git
  - github
  - claude
created: {{TODAY}}
updated: {{TODAY}}
sources:
  - "[[syntheses/quick-start-guide|Quick-Start Guide]]"
---

# Safe Test Copies and GitHub Workflow

**In one line:** Plain-English guide to checking ahead/behind status, making safe test copies (branches), reviewing changes in VS Code, pushing/pulling, and working with Claude + GitHub.

## Everyday words (no developer jargon needed)
| What LLM Wiki says | Developer word | What it actually does |
|---|---|---|
| **Behind / new change(s) to pull** | `behind` | Someone (or Claude via GitHub) uploaded newer work online that isn't on this computer yet. |
| **Ahead / saved change(s) to push** | `ahead` | You have saved work on this computer that hasn't been uploaded online yet. |
| **Get latest (pull)** | `git pull` | Downloads the newer online changes into your project folder. |
| **Send my changes (push)** | `git commit` + `git push` | Saves your local edits with a short note and uploads them online. |
| **Review my changes** | `git diff` | Shows exactly which files and lines changed before you push (or opens **VS Code**). |
| **Make a test copy** | `git checkout -b` (branch) | Creates a safe side copy to experiment on without touching the **main** version. |
| **Switch copies** | `git checkout` | Jumps between `main` and your test copies. |

## Recommended daily flow with Claude & GitHub
1. **Start from the wiki** — Press **`c`** (Claude Desktop) or **`a`** (Antigravity) right from the LLM Wiki Home screen so the AI sees your rules, past bug fixes, and project notes first.
2. **Pull before starting** — Open your project (type its number) and press **`g`** (`Get latest`) if it shows **behind**.
3. **Make a test copy for risky changes** — Press **`t`** (`Make a test copy`) and give it a plain name like `"try new layout"`.
4. **Let Claude help (locally or through GitHub)** — If Claude makes edits through GitHub, press **`g`** (`Get latest`) in LLM Wiki to pull them down. If Claude edits locally, press **`d`** (`Review my changes`) or **`v`** (`Open in VS Code`) to inspect what changed.
5. **Send your changes when happy** — Press **`c`** (`Send my changes`), type a short note describing what you changed, and confirm. Even a brand-new test copy can be uploaded online automatically.
6. **Save lessons to the wiki** — Anytime a bug gets solved or you have an idea you don't want to rehash, ask your AI to **`ingest`** it into `wiki/` (and log bugs in `[[syntheses/problems-and-fixes|Problems and fixes]]`).

## Related
- Parent guide: [[syntheses/quick-start-guide|Quick-Start Guide]]
- Troubleshooting log: [[syntheses/problems-and-fixes|Problems and fixes]]

## Where it came from
- Verified: Matches the exact menu options and behavior built into `LLMWiki.ps1`.
- Assumed: None.
