# Bash to Nushell Translation

Semantics checked against Nu 0.117.0. Where a literal-looking translation is
NOT semantically equivalent, the note says so.

## File and Directory Operations

| Bash | Nushell |
|------|---------|
| `ls` | `ls` |
| `ls -la` | `ls --long --all` or `ls -la` |
| `ls -d */` | `ls \| where type == dir` |
| `find . -name "*.rs"` | `glob **/*.rs` or `ls **/*.rs` |
| `mkdir -p path` | `mkdir path` (creates parents automatically; there is no `-p` flag) |
| `touch file` | `touch file` |
| `cp src dst` | `cp src dst` |
| `cp -r src dst` | `cp -r src dst` |
| `mv old new` | `mv old new` |
| `rm file` | `rm file` |
| `rm -rf dir` | `rm -r dir` |
| `cat file` | `open --raw file` |
| `head -5 file` | `open --raw file \| lines \| first 5` |
| `tail -5 file` | `open --raw file \| lines \| last 5` |
| `wc -l file` | `open --raw file \| lines \| length` |

Note: Nu's `find` is a value search command, not Unix `find` - use `^find` or
better `glob`/`ls` patterns.

## Output Redirection

| Bash | Nushell |
|------|---------|
| `> file` | `o> file` or `\| save file` |
| `>> file` | `o>> file` or `\| save --append file` |
| `> /dev/null` | `\| ignore` |
| `> /dev/null 2>&1` | `o+e>\| ignore` |
| `2>&1` | `o+e>\| ...` (`out+e>\|` / `out+err>` long forms) |
| `cmd \| tee log \| cmd2` | `cmd \| tee { save log } \| cmd2` |

## Text Processing

| Bash | Nushell |
|------|---------|
| `grep pattern` | `where $it =~ pattern` or `find pattern` |
| `grep -r pattern .` | `open --raw file \| lines \| where $it =~ pattern` |
| `sed 's/old/new/'` | `str replace 'old' 'new'` |
| `sed 's/old/new/g'` | `str replace --all 'old' 'new'` |
| `awk '{print $1}'` | `split column ' ' \| get column0` |
| `sort` | `sort` |
| `sort -u` | `sort \| uniq` |
| `uniq` | `uniq` |
| `cut -d: -f1` | `split column ':' \| get column0` |
| `tr '[:upper:]' '[:lower:]'` | `str lowercase` |

## Variables and Environment

| Bash | Nushell |
|------|---------|
| `VAR=value` | `let var = "value"` |
| `export VAR=value` | `$env.VAR = "value"` |
| `echo $VAR` | `$env.VAR` |
| `echo $HOME` | `$env.HOME` |
| `echo $PATH` | `$env.PATH` (list on macOS/Linux) |
| `echo $?` | `$env.LAST_EXIT_CODE` (see error semantics below) |
| `unset VAR` | `hide-env VAR` |
| `${VAR:-default}` | `$env.VAR? \| default "value"` |
| `export PATH=$PATH:/new` | `$env.PATH = ($env.PATH \| append "/new")` |
| `FOO=bar cmd` | `FOO=bar cmd` (same syntax) |

## Command Execution

| Bash | Nushell | Semantics |
|------|---------|-----------|
| `cmd1 && cmd2` | `cmd1; cmd2` | Equivalent on 0.117: a failing external aborts the script, so `cmd2` runs only when `cmd1` succeeded. To run both regardless: `try { cmd1 } catch {}; cmd2`. |
| `cmd1 \|\| cmd2` | `try { cmd1 } catch { cmd2 }` | Equivalent: external failure raises a catchable error. |
| `cmd1; cmd2` (always both) | `try { cmd1 } catch {}; cmd2` | Bare `;` on 0.117 does NOT run `cmd2` when `cmd1` fails. |
| `$(command)` | `(command)` | For externals: `(^command)`. |
| `` `command` `` | `(command)` | |
| `command &` | `job spawn { command }` | Only within one Nu process; in OMP use the bash tool's `async`/service modes for work that outlives the call. |
| `jobs` | `job list` | Same caveat. |
| `kill %1` | `job kill $id` | Same caveat. |
| `type cmd` | `which cmd` | |
| `man cmd` | `help cmd` | |
| `bash -c 'code'` | `nu -c 'code'` | |
| `source script.sh` | `source script.nu` | |

## Control Flow

| Bash | Nushell |
|------|---------|
| `if [ cond ]; then ... fi` | `if $cond { ... }` |
| `[ -f file ]` | `"file" \| path exists` |
| `[ -d dir ]` | `("dir" \| path exists) and ("dir" \| path type) == "dir"` |
| `for f in *.md; do echo $f; done` | `ls *.md \| each { $in.name }` |
| `for i in $(seq 1 10); do ...; done` | `for i in 1..10 { ... }` |
| `while read line; do ...; done < file` | `open file \| lines \| each {\|line\| ... }` |
| `case $x in ... esac` | `match $x { pattern => result, ... }` |

## Pipes and Subshells

| Bash | Nushell |
|------|---------|
| `cmd \| head -5` | `cmd \| first 5` |
| `cmd \| tail -5` | `cmd \| last 5` |
| `\` (line continuation) | wrap the expression in `( ... )` |
| `read var` | `let var = (input)` (interactive stdin only - not useful in one-shot `nu -c`) |

## Key Behavioral Differences

1. **Structured vs text**: Nushell pipelines pass tables/records, not text
   streams.
2. **Immutable by default**: `let` is immutable; use `mut` when needed (but
   `mut` cannot be captured by closures).
3. **No word splitting**: Nushell doesn't split variables on whitespace.
4. **No glob expansion in variables**: globs only expand in command position.
5. **Static parsing**: code is parsed before execution; no `eval` equivalent.
6. **Implicit return**: the last expression is the return value; no `echo`
   needed.
7. **`>` is comparison**: use `o>` or `save` for file redirection.
8. **External failure aborts** (0.117): a non-zero external exit is a
   catchable error that stops the script and propagates the exit code -
   bash's `set -e` behavior is the default. `try`/`complete` opt out.
9. **`echo` is not `print`**: `echo` returns values without printing in
   pipelines; use `print` for explicit output.

## History / interactive-only features

Bash history expansion (`!!`, `!$`, Ctrl+R) is REPL-only. One-shot `nu -c`
runs have no history variable and no interactive input - do not write
instructions that depend on them.
