---
name: review-lessons
description: Checklist of mistakes that PR review bots (Claude, Cursor Bugbot) caught in our code and we fixed - UI waits/assertions, error contracts, timeouts/constants, concurrency, untrusted input, stale docs/PR text, layering, PR hygiene. Use when writing or changing code before commit/push, self-reviewing a diff, preparing a PR, or triaging PR review comments.
---

# Review lessons

Run through the sections relevant to the diff before committing or pushing.

Derived from PR review-bot findings (Claude, Cursor Bugbot) that were verified and fixed.

## 1. UI waits and assertions (Playwright)
- Never assume a list/table is non-empty. A wait for "first row" must have an empty-state path, or the get-or-create fixture can never create.
- `networkidle`, a title, or a count label is not proof data loaded. Gate on the data: wait for the list API response, read the item count from it, then wait for exactly that many rows.
- An absence check ("row gone", "removed") needs a positive load signal first, otherwise an unloaded table passes.
- A wait whose condition can already be true before the action (re-applied update, stale label) checks nothing. Pick a signal that only the new event produces.
- Polling predicates must return falsy on "not there yet", not raise; an exception escapes the poll loop and kills the retry.
- Response predicates: match method + path (strip query string), and nothing else. Assert `response.ok` AFTER matching, so a 4xx/5xx fails with its status instead of a 60s timeout.
- Text assertions are exact: `to_have_text` / word-boundary regex for numbers, never `to_contain_text("10")` (matches 100).
- Scope locators by accessible name (`get_by_role("dialog", name=...)`), not a bare role or `.first`.

## 2. Errors and contracts
- A client returns its own error type for every failure: map 4xx/5xx, missing fields (`KeyError`), wrong JSON shape (non-dict / non-list / `null`), and transport exceptions (`requests.RequestException`) to the module's error. Never report success on a non-2xx.
- Map exceptions narrowly: only the one that really means "restarting/retry" gets that meaning; SSL/proxy errors raise.
- Validate before you mutate state; don't use `assert` for runtime checks (skipped under `-O`).
- On an unsupported input, fail loudly instead of a silent fallback, silent rounding, or a guessed default.
- Error messages name the real field and the real cause (wrong-field blame and "invalid base64" for a missing `@` both got flagged).
- Cleanup/teardown loops: snapshot + clear the collection first, close each item in its own try/except + log, so one failure doesn't leak the rest.
- Keep `try` blocks around the risky call only; resolve attributes/targets before the `try`.
- When parsing device/command output fails, raise with a slice of the raw output, so diagnostics aren't lost.
- Log partial failures (a step that left state half-changed).

## 3. Timeouts and constants
- Every blocking call (SSH command, HTTP request, subprocess) gets an explicit timeout; check what `None` means in the callee.
- Poll loops: cap each attempt's timeout at the remaining deadline.
- One fact = one constant. When two places need the same timeout/interval, share or alias it; don't copy the number.
- Don't reuse a constant whose name means something else (an apply-poll interval reused for reboot); add a properly named one.

## 4. Concurrency (mock services, threads)
- Check-then-act must hold the lock across the whole operation, or claim a flag under the same lock.
- After reset/stop, an in-flight background worker must not write back into the new state: give it an "orphaned" check, or replace the object instead of clearing it in place. Add a regression test for the race.

## 5. Untrusted input
- Quote anything going into a shell (`shlex.quote`), especially with sudo/`rm -rf`; if the API can't quote, say "trusted constant paths only" in the docstring.
- URL-encode path segments (`quote(x, safe="/")`), the same way in all methods.
- HTTP sessions for internal/device traffic: `trust_env = False`, so CI proxy env vars don't hijack them.
- Validate formatted inputs (dates, separators) that get embedded in encoded strings.

## 6. Docs, comments, PR text match the code
- After every behaviour change, re-read the docstring, comments, README and workflow descriptions that touch it. Stale text was the most common fixed finding.
- Docstrings: real parameter names, a `Raises:` line for each raised error, and no claim the code doesn't keep ("never fails a test", "drop and reopen").
- Base/generic classes describe themselves generically; transport-specific detail stays in the transport.
- No dated or run-specific notes in code ("dev run, Nov 2026").
- When a refactor moves code, move its comment onto the line it describes.
- Update the PR description after each push that changes behaviour; drop stale auto-generated summaries; never leave it empty or truncated.

## 7. Structure and dependencies
- Lower layers never import higher or concrete layers; inject the concrete class from the caller (e.g. pass the concrete connection class into the generic lib).
- No import cycles that "work because of import order": move the shared constant down to the lowest module.
- Import from where a symbol is defined; no convenience re-exports via `__all__`/`__init__`.
- Default argument values match the annotated type.
- Dedupe by the underlying identity (the fixture it resolves to), not by the alias name.

## 8. PR scope and hygiene
- No unrelated changes in a PR (e.g. lowering `requires-python`). If one is needed, it gets its own PR.
- Changed `pyproject.toml` dependencies -> regenerate and commit `uv.lock` in the same PR.
- Stacked PRs: add a symbol in the PR that first uses it, so no PR in the stack ships dead code.
- Reworked tests keep the old negative coverage (e.g. the "Type is required" path); add boundary-value tests for encoders/parsers.
- CI `workflow_dispatch` defaults must work as a one-click run; keep coupled config (section id + project) in one place.

## 9. Handling review comments
- Verify each finding against the code before fixing; about 1 in 3 were false positives or already handled.
- The bot's suggested code is a hint, not the fix. In ~10 cases a better fix was used (no `.first`, no swallow-and-log, no `**kwargs` override break, no "row or No data" race).
