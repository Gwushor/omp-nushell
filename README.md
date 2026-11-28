# omp-nushell

Nushell agent skill for [OMP](https://github.com/can1357/oh-my-pi) (`omp`):
makes the agent use idiomatic Nushell for everyday shell execution and data
inspection — not only when editing `.nu` files.

Adapted from the Nushell agent skill in
[nushell/nu_scripts](https://github.com/nushell/nu_scripts/tree/main/skills/nushell)
(MIT) to OMP's actual execution mechanism, and regression-tested on the
supported Nu version.

## How Nu actually runs in OMP (verified facts)

There is **no native Nu backend in OMP**. Findings from the OMP sources
(`docs/tools/bash.md`, `docs/bash-tool-runtime.md`, `docs/tools/eval.md`,
`docs/skills.md`, `docs/settings.md`, `packages/coding-agent/src/discovery/builtin.ts`):

- The `eval` tool runs only `py` and `js` backends — no Nu cell runtime.
- The `bash` tool runs plain commands in the **embedded POSIX brush shell**
  (bash-compatible), regardless of `shellPath`. Nu is therefore executed as an
  **external program**: `nu -c '<code>'` or `nu /path/script.nu`.
- `shellPath` selects the external shell only for named services, terminals,
  and user `!` commands. Setting it to `/usr/bin/nu` does not change how the
  model runs Nu through the bash tool.
- Bash-tool output contract: stdout and stderr are **merged** into one result;
  a non-zero exit is reported as an error ending with
  `Command exited with code <n>` (`details.exitCode` carries the code).
- Nothing persists across tool calls: each `nu -c` is a fresh process. There
  is no REPL session, no `$history`, no MCP `print` capture quirk — those were
  MCP-server properties of the source skill and are deliberately **not**
  assumed here.

So the skill's execution rules describe `nu -c`/`nu script.nu` through the OMP
`bash` tool, with file-based state passing between calls.

## Install into OMP

OMP discovers skills as `<skills-root>/<skill-name>/SKILL.md` (one level under
the root, non-recursive). Native roots (from `discovery/builtin.ts`):

- user level: `~/.omp/agent/skills/`
- project level: `.omp/skills/` in the working directory or any ancestor
- or any directory listed in `skills.customDirectories`

```sh
# user-level install
mkdir -p ~/.omp/agent/skills/nushell
cp -r SKILL.md references ~/.omp/agent/skills/nushell/
```

The frontmatter `name` + `description` feed the system prompt; the reference
files are loaded on demand through the `read` tool as
`skill://nushell/references/<file>`. `tests/` is not needed at runtime.

## Layout

| Path | Role |
|------|------|
| `SKILL.md` | Always-loaded execution rules: how Nu runs in OMP, output/error contract, critical syntax traps |
| `references/commands.md` | Command tables + `where` edge cases |
| `references/types-and-syntax.md` | Types, strings, operators, variables, control flow |
| `references/data-analysis.md` | Format conversion, HTTP, SQLite, Polars, aggregation |
| `references/advanced.md` | Custom commands, modules, error handling, externals, jobs, env |
| `references/bash-equivalents.md` | Bash→Nu translation with semantics notes |
| `tests/run.sh` | Regression tests for the error classes in SKILL.md |

## Attribution and license

MIT — see `LICENSE`. The skill text is adapted from `nushell/nu_scripts`
(`skills/nushell`), MIT License, Copyright (c) Nushell contributors. A few
verified gotcha notes were informed by
[YPares/agent-skills](https://github.com/YPares/agent-skills) `nushell-usage`
(MIT, targets Nu ≥ 0.117): `filter` removal in 0.117, `each` on single records,
`group-by --to-table --prune`, `record where`/`record apply`, `each
--keep-empty`/`--flatten`, and row-condition vs closure `where` forms. Each
such claim was re-verified on this machine's Nu before being included.

## What was adapted (and why)

- **MCP execution path → OMP bash tool.** The source assumed an MCP server
  (`mcp__nushell__evaluate`) with persistent REPL state, `$history`, and
  `print` output loss in stdio mode. OMP has no such server: rules now cover
  `nu -c '...'` / `nu script.nu`, one-shot state, file-based persistence, and
  the merged stdout/stderr + `Command exited with code <n>` contract.
- **`http-transport.md` omitted.** It documents MCP stdio vs HTTP transport
  (parameter renames, envelopes, `-32603` bodies) — meaningless without an MCP
  Nu server in OMP. The `http get`/`http post` commands themselves are covered
  in `references/data-analysis.md`.
- **Error/conditional semantics fixed for Nu 0.117.** A failing external
  command aborts the script and propagates the exit code (like `set -e`), so
  `cmd1; cmd2` is a true `&&` equivalent for externals only in that light, and
  `cmd1; cmd2` is *not* "always both" — `try { cmd1 } catch {}; cmd2` is.
  `cmd1 || cmd2` → `try { cmd1 } catch { cmd2 }` was confirmed to work because
  external failure raises a catchable error. Also documented: `| complete` for
  non-failing capture.
- **0.117 corrections to source examples:** `str upcase` → `str uppercase`
  (deprecated in 0.114); `mkdir` has no `-p` (parents are automatic); `[] |
  first`/`[] | last` return `null`, not `[]`; `into record` examples rewritten
  (single-row table / list of records); `filter` removed in 0.117 (`where`
  only); `2>&1` → `o+e>|` (`out+err>` long form).
- **`$in`/`where` traps kept and extended** with the working single-`$in`
  closure form `where {$in.a > 1 and $in.b > 2}` and `== false` negation.
- **Shell-quoting guidance** for the bash tool's outer POSIX shell (single
  quotes, heredoc/script files for multi-line).

## What was verified

- Nu on this machine: `/usr/bin/nu` **0.117.0** (checked via `nu --version`).
- Every example that the regression suite covers, plus every adapted claim
  listed above, was executed on 0.117.0 (`o+e>`/`out+err>` forms, `try`/
  `complete` on failing externals, `job` subcommands, `format date`,
  `record where`, `where modified older-than`, `each --keep-empty`,
  `group-by --to-table --prune`, `[{a: 1} {b: 2}] | into record`).
- `tests/run.sh` — 10 cases over the 4 error classes: bash-syntax leakage (6
  cases), closure mutation, `$in` rebinding in `where`, filtering expressions
  (2 cases). Each case proves the mistake is caught (non-zero exit or silent
  wrong output) and the fix passes.

```sh
tests/run.sh            # or NU=/path/to/nu tests/run.sh
```
