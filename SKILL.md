---
name: nushell
description: Use when running or writing Nushell for everyday shell execution, data inspection, or structured-data work in OMP (JSON, YAML, TOML, CSV, SQLite, querying CLI output) - via the OMP bash tool (nu -c or nu script.nu), or when editing .nu files. Prefer over ad-hoc text pipelines whenever the data is structured.
---

# Using Nushell in OMP

Nushell is a structured-data shell: pipelines pass **tables, records, and
lists**, not text. Validated against `/usr/bin/nu` 0.117.0.

## How Nu runs in OMP (execution contract)

OMP has **no native Nu backend**. The `eval` tool runs only Python and
JavaScript. Nu always runs as an external process through the `bash` tool:

```nu
# one-shot, from the bash tool's command field
nu -c 'ls | where size > 1mb | to json'

# multi-line: write a script, then run it
nu /path/to/script.nu
```

Rules that follow from this contract:

- **One call = one fresh `nu` process.** Nothing persists: no REPL state, no
  variables, no `cd`, no `$env` changes, no `$history`. Persist across calls
  with files (`save` / `open`) or re-`source` a `.nu` file each call.
- **Output contract:** the bash tool merges stdout and stderr into one result;
  a non-zero exit is reported as an error ending with
  `Command exited with code <n>`. To capture an external command's streams
  instead of failing, use `| complete` (`{stdout, stderr, exit_code}`).
- **A failing external command aborts the rest of the script** (Nu 0.117:
  non-zero exit is a catchable error and propagates the exit code). This makes
  `cmd1; cmd2` behave like bash `cmd1 && cmd2` for externals. To continue after
  failure, wrap in `try { ... } catch { ... }` or use `| complete`.
- **Quote the wrapper with single quotes** in the bash tool: `nu -c '<code>'`.
  Nu uses `$` for variables; double quotes would be eaten by the outer shell.
- `shellPath: /usr/bin/nu` in OMP settings runs Nu only for named services,
  terminals and `!` commands - plain bash tool calls still run the embedded
  POSIX shell. Keep using `nu -c` in tool calls regardless.

## Critical syntax rules

**String interpolation uses parentheses, NOT curly braces:**

```nu
# WRONG:  $"hello {$name}"   (silently prints "hello {$name}")
# CORRECT: $"hello ($name)"
$"($env.HOME)/docs"    $"2 + 2 = (2 + 2)"    $"files: (ls | length)"
```

Gotcha: `"(text)"` errors - parens are evaluated as code. Escape literal
parens: `\(text\)`.

**No bash syntax** (each is a parse/runtime error in Nu):

| Bash-ism | Nu |
|----------|-----|
| `cmd1 && cmd2` | `cmd1; cmd2` (external failure aborts, see above) |
| `cmd1 \|\| cmd2` | `try { cmd1 } catch { cmd2 }` |
| `command 2>&1` | `command o+e>\| ...` (`out+err>` long form) |
| `$VAR` | `$env.VAR` |
| `$(command)` | `(command)` |
| `export FOO=bar` | `$env.FOO = "bar"` |

## Common mistakes

| Mistake | Fix |
|---------|-----|
| `$"hello {$name}"` | `$"hello ($name)"` |
| `command 2>&1` | `command o+e>\| ...` |
| `$HOME/path` | `$env.HOME` or `$"($env.HOME)/path"` |
| `export FOO=bar` | `$env.FOO = "bar"` |
| Mutating a `mut` in a closure | `reduce`, `generate`, or `each` (capture is a compile error) |
| `where ($in.a > 1) and ($in.b > 2)` | Second `$in` rebinds to the bool. Use bare cols: `where a > 1 and b > 2`, or a closure: `where {\|row\| $row.a > 1 and $row.b > 2}` |
| `where not ($in.col \| cmd)` | `not` unbinds `$in`. Use `where ($in.col \| cmd) == false` |
| `where col \| cmd` (no parens) | Parsed as two pipeline stages, silently wrong. Use `where ($in.col \| cmd)` |
| `filter {...}` | Removed in 0.117 (tries an external binary). Use `where` |

## When to use Nushell

**Always prefer Nushell for:**
- Structured data (JSON, YAML, TOML, CSV, Parquet, SQLite) - one `open`/`from`
  unifies all formats
- CLI tools with `--json` flags - `^gh pr list --json title,state | from json`
  makes the output queryable immediately (no `jq`/`grep` chains)
- Ad-hoc data inspection and exploration - faster than Python setup

**Use the plain POSIX shell only for:** bash-specific tooling, or one-liners
already written in bash syntax.

## References

Load on demand with the `read` tool (`skill://nushell/references/<file>`):

| File | Read when you need... |
|------|-----------------------|
| [commands.md](references/commands.md) | Command tables: filters, strings, conversions, filesystem, math, dates |
| [types-and-syntax.md](references/types-and-syntax.md) | Type system, strings, operators, variables, control flow, cell paths |
| [data-analysis.md](references/data-analysis.md) | Format conversion, HTTP, Polars, SQLite, aggregation patterns |
| [advanced.md](references/advanced.md) | Custom commands, modules, error handling, jobs, external commands, env |
| [bash-equivalents.md](references/bash-equivalents.md) | Bash-to-Nushell translation table with semantics notes |

Large outputs: `| to json` / `| to text` before returning; `ansi strip` to
remove color codes. Interactive help: `help <cmd>`; there is no REPL history
variable in one-shot runs.
