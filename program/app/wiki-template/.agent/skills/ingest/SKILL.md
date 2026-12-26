---
name: ingest
description: Use when the owner says "ingest", "update the wiki", or adds new material to raw/. Runs a two-stage ingest: takeaways and proposed updates first, then writes pages, index.md, and log.md after approval.
---

# Ingest (Two-Stage)

Follow `AGENTS.md` for frontmatter, hub-and-spoke `[[wikilinks]]`, safety, and no secrets.

## Stage 1 — Read & Propose (WAIT for approval)
1. **Find what's new.** Read the top of `log.md`. Look for any `drop |` or `llm-wiki |` entries **above** the newest `## [YYYY-MM-DD] ingest |` entry, plus the requested file/topic or newer files in `raw/notes/`, `raw/assets/`, and `raw/repos/*/`.
2. **Read each source.**
   - For a project snapshot: README, recent changes, file types, and file list.
   - For a note/article/bug log/transcript: the full text (save raw pasted content into `raw/notes/` first if it isn't already in `raw/`).
3. **Share 3–5 key takeaways** in plain words.
4. **Propose updates** — list which pages to create or update across:
   - `wiki/sources/` (summary of the raw item)
   - `wiki/concepts/` (processes, SOPs, patterns, troubleshooting steps)
   - `wiki/entities/` (tools, people, systems, `project-<name>.md` hubs — always **outside** `<!-- auto:start -->` ... `<!-- auto:end -->`)
   - `wiki/syntheses/` (MOCs or `problems-and-fixes.md` if a bug/fix was solved)
5. **Stop and ask for approval** before creating or editing wiki pages.

## Stage 2 — Write, Catalog & Log (after approval)
1. Write or update the approved pages using `templates/page-template.md` YAML frontmatter (`title`, `type`, `aliases`, `tags`, `created`, `updated`, `sources` using `[[sources/source-slug|Source Note Title]]`).
2. Use Obsidian-style piped `[[wikilinks]]` linking atomic notes up to their parent MOC/hub and down to root concepts (don't over-link unrelated siblings).
3. Add any new pages to `index.md` with a `[[wikilink]]` and one-line summary.
4. Add one entry at the top of `log.md`:
   `## [YYYY-MM-DD] ingest | <title>` with a bullet per page created or updated.
5. Tell the owner in 2–3 plain sentences what was added and where. Never edit or delete files in `raw/`. Never write secrets.
