---
title: "Quick-Start Guide"
type: synthesis
aliases:
  - "Getting Started"
  - "How to Use This Wiki"
tags:
  - guide
  - moc
created: {{TODAY}}
updated: {{TODAY}}
sources: []
---

# Quick-Start Guide

Welcome to your personal **LLM Wiki** — a folder of plain Markdown notes that your AI helper (Claude or Antigravity) writes, links, and keeps up to date for you.

## 1. How `CLAUDE.md` (and `AGENTS.md`) works
- `CLAUDE.md` imports **`AGENTS.md`**, which is your AI helper's **rulebook**. It tells the AI how to organize folders, format pages, link notes, and stay safe.
- You never have to edit it by hand. Anytime you want to change how your wiki behaves, just tell your AI:
  - *"Add a rule to CLAUDE.md that all summaries should start with 3 bullet points."*
  - *"Add a rule to CLAUDE.md to always include a checklist at the end of SOP pages."*
- Antigravity reads the exact same rules via `GEMINI.md`.

## 2. Keywords you can use
- **`ingest <file or topic>`** — Add new knowledge in two safe steps:
  - Tip: on the LLM Wiki Home screen, press **`i`** and **drag any file into the window** — LLM Wiki copies it safely into `raw/notes/` or `raw/assets/` (without moving your original) and shows a reminder on Home. Adding, pulling, or pushing a project also saves a snapshot to `raw/repos/` automatically.
  - Every time Claude or Antigravity starts inside this wiki, it checks `log.md` and `raw/` for waiting items automatically!
  1. Your AI reads the file, shares **3–5 key takeaways**, and proposes which wiki pages to create or update. It waits for your OK.
  2. Once you approve, it writes the pages, updates `index.md`, and logs the change in `log.md`.
- **`query <question>`** — Search and synthesize from what you already know:
  - Example: *"query how did we fix the login error?"*
  - Example: *"query summarize how my website is organized."*
  - Your AI reads `index.md` first, opens the relevant pages, and answers with `[[wikilinks]]`. If the answer is useful to keep, it will offer to save it in `wiki/syntheses/`.
- **`lint`** — Health check your wiki:
  - Example: *"lint"*
  - Checks for broken `[[wikilinks]]`, orphan pages nothing links to, pages missing from `index.md`, and malformed YAML frontmatter.

## 3. Best things to save
- **Processes & SOPs** — Step-by-step checklists you repeat (deploys, backups, monthly tasks).
- **Project notes** — What each project does, how its folders fit together, and decisions you made.
- **Bugs & errors (biggest time-saver!)** — Whenever you spend time fixing a tricky bug or error, ask your AI to save the root cause, exact fix, and commands. Next time it happens, your AI finds the answer in `[[syntheses/problems-and-fixes|Problems and fixes]]` automatically instead of solving it from scratch.
- **Raw material** — Drop PDFs, articles, transcripts, or pasted notes into `raw/notes/` and images into `raw/assets/`. Those files are never edited or deleted.

## 4. Connecting GitHub, safe test copies & other tools
- Everything in this folder is just **plain Markdown files**, tracked locally with Git so mistakes can always be undone.
- You can connect this wiki folder to a **private GitHub repository** for automatic backup and version history.
- For code projects, open any project in LLM Wiki to see if you are **behind** (need to pull) or **ahead** (need to push), **review changes** (line-by-line or in **VS Code**), and **make a safe test copy** (branch) before trying big edits.
- If you connect **Claude** to GitHub so it makes changes for you, just press **`g` (Get latest)** to pull them in, and ask your AI to **`ingest`** past problems, bugs, or recurring ideas so you never have to rehash them.
- See [[concepts/safe-test-copies-and-github-workflow|Safe Test Copies and GitHub Workflow]] for the full plain-English cheat sheet.

## 5. Viewing it in Obsidian
- Install **[Obsidian](https://obsidian.md)** (free) and choose **"Open folder as vault"**, pointing it at this wiki folder.
- You can browse every page visually, click `[[wikilinks]]`, and open **Graph View** to see how your ideas connect — while your AI helper does all the writing and filing.
