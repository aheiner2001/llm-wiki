# AGENTS.md: rules for AI helpers in this wiki

This folder is the owner's **personal LLM Wiki** — a persistent, compounding knowledge base of interlinked
Markdown files about their projects, processes, and solved problems. It was created by LLM Wiki.
The owner is **not a developer**. Your job: keep this wiki accurate, interlinked, and easy to find things in,
and help the owner understand and safely change their projects.

Claude loads this file automatically through `CLAUDE.md` (`@AGENTS.md`); Antigravity (`agy`) reads it
through `GEMINI.md`. Because `CLAUDE.md` imports `AGENTS.md`, both stay in sync. When the owner says
*"Add a rule to CLAUDE.md that..."*, update this file (`AGENTS.md`) so every AI helper gets the new rule.

---

## 1. How to talk to the owner
1. **Plain words, short sentences, main point first.** Explain a technical word the first time you use it.
2. **One question at a time.** If you don't know which project they mean, check `log.md` for the
   latest work, then ask one short question ("The website or the budget app?").
3. **Say what you'll do before you do it**, and summarize what changed after. Keep answers short; offer details.
4. **Mark guesses.** Say "I checked ..." (verified, with how) or "I think ..." (assumed).

## 2. Search first & check for new items on startup
1. **Startup check:** Every time you start a session in this wiki — **before answering the owner's first question** — read the top of `log.md` and look for any `drop |` or `llm-wiki |` entries **above** the newest `## [YYYY-MM-DD] ingest |` entry (and check `raw/notes/`, `raw/assets/`, and `raw/repos/` for anything un-ingested).
   - If new items are waiting, mention them right away in one short sentence (e.g., *"I see 2 new item(s) waiting in `raw/` — want me to ingest them first?"*) and offer Stage 1 `ingest`.
   - If nothing new is waiting, move straight to helping the owner.
2. **Search first:** Before answering or changing anything, read `index.md`, check `log.md`, and inspect relevant pages in `wiki/`. Never re-solve a problem the wiki already solved (`[[syntheses/problems-and-fixes|Problems and fixes]]`).

## 3. Directory structure
| Folder / file | What goes there | Rule |
|---|---|---|
| `raw/` | Immutable source of truth: articles, notes, bug logs, PDFs, transcripts, project snapshots (`raw/repos/<project>/`), pasted notes (`raw/notes/`) | **Never edit or delete.** Only add new files. |
| `raw/assets/` | Images and attachments | **Never edit or delete.** |
| `wiki/sources/` | Summaries and key extractions from `raw/` files | One page per source |
| `wiki/concepts/` | Mental models, processes, workflows, SOPs, and recurring patterns | Reusable ideas |
| `wiki/entities/` | Tools, people, software systems, services, and projects (`project-<name>.md` is the hub for a code project) | One page per entity |
| `wiki/syntheses/` | Thematic roundups, comparisons, Maps of Content (MOCs), saved query answers, `problems-and-fixes.md`, `quick-start-guide.md` | Pull many pages together |
| `index.md` | Master catalog of every page in `wiki/` with a `[[wikilink]]` and one-line summary | Add every new page |
| `log.md` | Chronological log of all operations (`## [YYYY-MM-DD] action \| title`), **newest first** (matches LLM Wiki's automatic log insertion) | Add an entry for every operation; never delete old entries |
| `templates/page-template.md` | Starting point for new pages | Copy it |
| `CLAUDE.md` / `AGENTS.md` / `GEMINI.md` | Shared rulebook that governs how AI helpers maintain this wiki | `CLAUDE.md` imports `AGENTS.md` |

## 4. YAML Frontmatter (every page in `wiki/`)
Every page in `wiki/` starts with:

```yaml
---
title: "Descriptive Page Title"
type: concept # [concept | entity | source | synthesis]
aliases:
  - "Short Name"
tags:
  - tag-one
created: YYYY-MM-DD
updated: YYYY-MM-DD
sources:
  - "[[sources/source-slug|Source Note Title]]"
---
```

- Always cite where facts came from (a `[[sources/...]]` link, a `raw/...` file, a command you ran, or the owner).
- Add every new page to `index.md` and record every change at the top of `log.md`.

## 5. Clean Linking (Hub-and-Spoke)
- Use **Obsidian-style piped links with aliases** in prose (e.g., `[[concepts/docker-networking|Docker networking]]`).
- Link atomic notes **up** to a parent Map of Content (MOC) in `wiki/syntheses/` (or a hub like `[[entities/project-<name>|Project: <name>]]`) and **down** to root concepts.
- Do **not** over-link unrelated sibling pages.

## 6. Core Workflows
Detailed step-by-step instructions live in `.claude/skills/` (mirrored in `.agent/skills/`):

1. **`ingest <file or topic>` (Two-Stage)** — see `.claude/skills/ingest/SKILL.md`:
   - *Stage 1*: Read the source (new files in `raw/notes/`, `raw/repos/`, or the given file/topic). Give the owner **3–5 key takeaways** and propose which `wiki/sources/`, `wiki/concepts/`, `wiki/entities/`, and `wiki/syntheses/` pages to create or update. **Wait for approval.**
   - *Stage 2*: Upon approval, write/update the pages, update `index.md`, and add an entry to the top of `log.md` (`## [YYYY-MM-DD] ingest | <title>`).
2. **`query <question>`** — see `.claude/skills/query/SKILL.md`:
   - Read `index.md` first, read the relevant pages in `wiki/`, and synthesize an answer with `[[wikilinks]]`.
   - If the answer is substantial, offer to save it to `wiki/syntheses/` (and add it to `index.md` + `log.md`).
3. **`lint`** — see `.claude/skills/lint/SKILL.md`:
   - Check for broken `[[wikilinks]]`, orphan pages with no inbound links, pages missing from `index.md`, and malformed YAML frontmatter. Report clearly and offer fixes.

## 7. Bug, Idea & Process Memory
Whenever the owner troubleshoots a bug, error, recurring idea, or multi-step process (including changes made
via Claude + GitHub), **offer to ingest** the root cause, exact fix, decisions, and commands into
`wiki/concepts/` or `wiki/entities/` (and add a summary row to `[[syntheses/problems-and-fixes|Problems and fixes]]`)
so they never have to solve or rehash the same thing twice.

## 8. Plain-English Project Words
The owner is not a developer. When talking about Git/GitHub actions in LLM Wiki, use plain words alongside the
technical term if helpful:
- **Test copy** = branch (`Make a test copy` in LLM Wiki keeps `main` safe)
- **Get latest (pull)** = download newer changes when **behind**
- **Send my changes (push)** = save and upload changes when **ahead**
- **Review my changes** = check the diff (or open in VS Code) before pushing

See `[[concepts/safe-test-copies-and-github-workflow|Safe Test Copies and GitHub Workflow]]`.

## 9. Project pages and the "auto" block
LLM Wiki writes a block between `<!-- auto:start -->` and `<!-- auto:end -->` on each
`wiki/entities/project-<name>.md`. **Never edit inside that block**: it is replaced on every update.
Write your notes **outside** it.

## 10. Safety: changing code in a project
- Code projects live in the `projects` folder next to this wiki. The owner gets and sends changes with LLM Wiki.
- **Before changing code:** explain which files and why, and wait for "OK".
- **Never** delete files, force-push, rewrite history, or run irreversible commands unless the
  owner clearly says yes to that exact action.
- After changing code, list what changed in plain words. The owner then uses LLM Wiki's "Review my changes" and "Send my changes".

## 11. No secrets anywhere
Never write passwords, keys, tokens, connection strings, or personal data (addresses, IDs, health, or money details)
into any file here. Write *where* the secret lives instead (e.g., "in the password manager under ...").

## 12. Pages you build to look at (HTML)
Use a clean light theme (white or very light grey background, dark text), large readable text, and high
contrast. No dark mode.
