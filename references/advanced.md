# Nushell Advanced Patterns

## Custom Commands with Full Signatures

```nu
def search [
    pattern: string           # required positional
    path?: string             # optional positional
    --case-sensitive(-c)      # boolean flag (defaults false)
    --max-depth(-d): int      # flag with value
    ...extra: string          # rest params
]: nothing -> list<string> {
    # implementation
}
```

### Pipeline Input/Output Types

```nu
def "str stats" []: string -> record {
    let input = $in
    {length: ($input | str length), words: ($input | split words | length)}
}

# Multiple input types
def process []: [string -> record, list -> table] { ... }
```

Prefer pipeline input (`$in` + type signature) over positional parameters for
the data being transformed; keep configuration in parameters. `$in` is NOT
interchangeable with parameters: `do $fn $arg` binds a positional, `$value |
do $fn` supplies pipeline input.

### Environment-Modifying Commands

```nu
def --env goto [dir: string] {
    cd $dir
    $env.LAST_DIR = (pwd)
}
```

### Wrapped External Commands

```nu
def --wrapped mygrep [...rest] {
    ^grep --color=always ...$rest
}
```

## Modules

```nu
module utils {
    export def double [x: number] { $x * 2 }
    export def triple [x: number] { $x * 3 }
    export-env { $env.UTILS_LOADED = true }
}

use utils double         # import specific command
use utils *              # import all exports
use utils []             # import only environment
```

## Generate (Stateful Sequences)

Closure comes first, initial value second. Returns `{out: value, next: state}`.
Omit `next` to stop.

```nu
# Fibonacci
generate {|fib| {out: $fib.0, next: [$fib.1, ($fib.0 + $fib.1)]}} [0, 1] | first 10

# Counter
generate {|i| if $i <= 5 { {out: $i, next: ($i + 1)} }} 0

# With input stream (two-arg closure)
1..5 | generate {|e, sum=0| let sum = $e + $sum; {out: $sum, next: $sum}}
```

For stateful streams (paginated API responses), `generate` beats accumulating a
mutable list in a loop. Piping the generator into downstream commands keeps it
streaming; binding it with `let` collects everything immediately.

## Functional Alternatives to Mutable State

Closures cannot capture `mut` variables - this is a compile error, so every
accumulator pattern must be functional:

```nu
# Instead of: mut sum = 0; for x in list { $sum += $x }
[1 2 3 4 5] | reduce {|it, acc| $acc + $it}

# With initial value
[2 3 4 5] | reduce --fold 1 {|it, acc| $acc * $it}

# Instead of: mut results = []; for x in list { $results = ($results | append (f $x)) }
$list | each {|x| process $x}

# Instead of: while with mutation
generate {|state| if $state.done { null } else { {out: $state.val, next: (advance $state)} }} $initial
```

## Error Handling

```nu
# Basic try/catch
try { open nonexistent.json } catch {|e| $"Failed: ($e.msg)" }

# With finally (v0.111.0+)
try { do-work } catch {|e| log-error $e.msg } finally { cleanup }

# Custom errors
error make {msg: "Value must be non-negative"}
error make {msg: "Bad value", label: {text: "here", span: (metadata $value).span}}
```

## External Commands

**A failing external command aborts the rest of the script** and propagates its
exit code (verified on 0.117.0). `try`/`complete` are the ways to keep going:

```nu
^external_cmd args              # explicit external invocation
ls | to text | ^grep pattern    # pipe structured data to external
^cmd arg1 arg2 o+e>| str trim   # capture stdout+stderr merged

# aborts the script if grep finds nothing (exit 1)! use when that is intended
^grep -q pattern file.txt

# keep going after failure: catch the error
try { ^grep -q pattern file.txt } catch { print "no match" }

# or capture everything without failing
let r = (^cmd | complete)       # {exit_code, stdout, stderr}
if $r.exit_code == 0 { $r.stdout } else { print $"failed: ($r.stderr)" }

$env.LAST_EXIT_CODE             # last exit code (inside try/complete flows)

# External output to structured data
^git log --oneline -5 | lines | parse "{hash} {message}"

# Pipe structured data to external
{data: "value"} | to json | ^curl -X POST -d @- https://api.example.com
```

## Background Jobs

```nu
job spawn { long_running_cmd }                    # returns job ID
job spawn --tag "server" { uvicorn main:app }     # with description
job list                                          # list running jobs
job kill $id                                      # terminate job

# Getting results back via mailbox (main thread = job 0)
job spawn { expensive_calc | job send 0 }; job recv
job spawn { cmd | job send 0 --tag 1 }; job recv --tag 1  # filtered
job recv --timeout 5sec                           # with timeout
```

**Key rules:** `job recv` reads from the current job's mailbox only (no job ID
arg). Background jobs send to main with `job send 0`. Use `--tag` for filtering.

Jobs live inside one Nu process. In OMP, one-shot `nu -c` calls exit right
after the last statement - for work that must outlive the call, use OMP's own
background execution (the bash tool's `async`/service modes) instead of `job
spawn`.

## Environment & Configuration

```nu
$env.PATH                      # PATH (list with ENV_CONVERSIONS, string otherwise)
$env.Path                      # PATH on Windows
$env.PATH = ($env.PATH | append "/new/path")
$env.MY_VAR = "value"
$env.MY_VAR? | default "fallback"  # safe access with default
hide-env MY_VAR                # unset variable

# Configuration
$env.config.show_banner = false    # set individual config values
$nu.default-config-dir             # config directory path
$nu.home-dir                       # home directory
config nu                          # edit config in $EDITOR (interactive)
```

Environment changes do not survive the `nu -c` call - export what the next
call needs via files or by setting it in the OMP bash tool's command text.

## Invoking Nu from OMP's bash tool

```nu
# Simple command - single quotes around the whole snippet
nu -c 'ls | where size > 1mb | to json'

# String interpolation (outer single quotes avoid $ conflicts with the outer shell)
nu -c 'let x = 42; $"answer: ($x)"'

# Multi-statement one-liner
nu -c 'let data = (open file.json); $data | get field'
```

For anything multi-line, write a `.nu` file first (OMP `write` tool or a
heredoc), then run `nu /path/script.nu` - cleaner than quoting. The outer
wrapper must use single quotes since Nushell uses `$` for variables and
backticks/globs would be expanded by the outer POSIX shell.
