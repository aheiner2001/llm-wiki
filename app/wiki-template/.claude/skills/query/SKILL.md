---
name: query
description: Use when the owner says "query <question>" or asks a question about their wiki/projects. Reads index.md first, synthesizes an answer with [[wikilinks]], and offers to save substantial answers to wiki/syntheses/.
---

# Query

1. **Start at `index.md`.** Scan every section to find relevant pages before guessing or searching elsewhere.
2. **Read the relevant pages** in `wiki/` (and check `wiki/syntheses/problems-and-fixes.md` for bug/error questions). Check `raw/` only if a wiki page lacks needed detail.
3. **Synthesize a clear, plain-word answer** citing pages with Obsidian-style piped `[[wikilinks]]` (for example, `[[concepts/example|Example]]`). Clearly mark verified facts vs. guesses.
4. **Offer to save substantial answers.** If the answer pulls together multiple pages or would be useful later, offer to save it as a new page in `wiki/syntheses/`, add it to `index.md`, and add a `## [YYYY-MM-DD] query | <title>` entry at the top of `log.md`.
