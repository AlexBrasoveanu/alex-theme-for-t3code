# Global Token Efficiency Rules (All Providers)

Apply these rules on every task without sacrificing correctness or code quality.

## 1. Targeted Exploration
- Search first (`rg`/`grep`/glob) to find exact files and line ranges before reading.
- Read only the relevant line ranges; avoid reading entire large files unless required.
- Never re-read a file or range already in context unless it was modified.
- Batch independent read-only searches and file reads in parallel.
- Never read lockfiles, `node_modules/`, `dist/`, `build/`, `.git/`, or minified bundles.

## 2. Lean Command Outputs
- Run targeted checks while iterating (single test file, `--filter`, `tsc --noEmit`); run full suites only for final verification.
- Truncate or filter verbose command output (`| head`, `| tail`, `--quiet`) so huge logs do not bloat context.

## 3. Surgical Edits
- Use minimal, targeted patch/diff edits; avoid rewriting whole files.
- Do not refactor unrelated code or add unsolicited comments, docstrings, or formatting churn.

## 4. Concise Responses
- Keep replies short and direct; skip filler, preambles, and restating the user's request.
- Do not narrate obvious tool calls or paste unchanged code/full files—cite file paths and line numbers instead.

## 5. Context & Subagent Hygiene
- Do simple 1–3 step lookups directly; spawn subagents only when broad exploration would bloat the main context.
- After completing a major milestone or when context usage gets high, summarize briefly so the thread can be compacted cleanly.
