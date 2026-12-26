# My LLM Wiki

This is your personal **LLM Wiki** — a persistent, compounding knowledge base of interlinked Markdown files that your AI helper (Claude or Antigravity) builds and maintains for you.

**Start here:** open [[syntheses/quick-start-guide|Quick-Start Guide]] (file: `wiki/syntheses/quick-start-guide.md`) or `index.md`.

## What's in here
- `index.md` — master catalog of every page in `wiki/` with a `[[wikilink]]` and one-line summary.
- `log.md` — chronological log of all operations (`## [YYYY-MM-DD] action | title`), newest first.
- `raw/` — immutable source of truth (**never edit or delete**):
  - `raw/assets/` — images and attachments.
  - `raw/notes/` — articles, notes, bug logs, PDFs, and transcripts.
  - `raw/repos/` — automatic code project snapshots saved by LLM Wiki.
- `wiki/` — compiled knowledge maintained by your AI helper:
  - `wiki/sources/` — summaries and key extractions from `raw/`.
  - `wiki/concepts/` — mental models, processes, SOPs, workflows, and patterns.
  - `wiki/entities/` — tools, people, software systems, services, and projects.
  - `wiki/syntheses/` — roundups, comparisons, Maps of Content (MOCs), saved answers, Quick-Start Guide, and Problems and fixes.
- `CLAUDE.md` / `AGENTS.md` / `GEMINI.md` — the shared rulebook (`CLAUDE.md` imports `AGENTS.md`).

## Quick-Start Summary
1. **Change rules anytime:** tell your AI *"Add a rule to CLAUDE.md that..."*
2. **Keywords:**
   - `ingest <file or topic>` — two-stage: AI gives 3–5 takeaways + proposed updates, waits for approval, then writes and logs them. (Tip: press `i` on Home to drag & drop files safely into `raw/`, and AI helpers check for waiting items automatically on startup.)
   - `query <question>` — AI checks `index.md` first, answers with `[[wikilinks]]`, and offers to save substantial answers.
   - `lint` — checks for broken links, orphan pages, missing `index.md` entries, and bad frontmatter.
3. **Save bugs & SOPs:** whenever you fix a bug or finish a tricky process, let your AI save the root cause and exact fix so you never solve it twice.
4. **GitHub & tools:** plain Markdown files + Git history means easy backup on GitHub and pulling in issues, PRs, code, or MCP sources.
5. **View in Obsidian (free):** open this folder as a vault in Obsidian to browse visually and explore Graph View while your AI does the writing.
