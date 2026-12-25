---
name: lint
description: Use when the owner says "lint" or asks to check the health of the wiki. Checks for broken [[wikilinks]], orphan pages, pages missing from index.md, and malformed YAML frontmatter.
---

# Lint

1. **Scan all Markdown files in `wiki/`** plus `index.md` and `log.md` (do not edit anything in `raw/`).
2. **Check four things:**
   - **Broken `[[wikilinks]]`**: every `[[path|alias]]` or `[[path]]` points to an existing note in `wiki/` (ignoring template placeholders inside code blocks).
   - **Orphan pages**: pages in `wiki/` that have no inbound `[[wikilinks]]` from another wiki page or `index.md`.
   - **Missing from `index.md`**: pages in `wiki/` that are not listed in `index.md`.
   - **Malformed YAML frontmatter**: missing `---` fences or missing required keys (`title`, `type`, `aliases`, `tags`, `created`, `updated`, `sources`), or invalid `type` (must be `concept`, `entity`, `source`, or `synthesis`).
3. **Report clearly** in plain words with a short list of issues (or "Everything looks healthy!").
4. **Wait for approval before fixing**, then apply approved fixes and add `## [YYYY-MM-DD] lint | <summary>` at the top of `log.md`.
