# ai-lock

Per-project, per-tool lock system for Linux that prevents multiple AI sessions (Claude Code, Cursor, Copilot, etc.) from running heavy operations simultaneously — avoiding CPU/RAM overload and system freezes.

## Problem

When multiple AI coding agents work on the same project, they independently spawn tests, linters, type checkers, and formatters. On a typical dev machine, 3+ concurrent `vitest run` or `pytest` invocations will saturate CPU/RAM and freeze the system.

## Solution

`ai-lock` transparently intercepts calls to heavy tools via PATH wrappers. It enforces:

1. **Per-tool isolation** — `ruff` doesn't block `vitest`, `biome` doesn't block `pytest`. Only the *same* tool on the *same* project is serialized.
2. **Resource awareness** — checks CPU load and available RAM before running. If the system is overloaded, waits silently.
3. **Clean output** — maximum 2 lines of lock status (no spam). Uses kernel-level `flock` for zero-CPU blocking.
4. **LSP/daemon exclusion** — `biome lsp-proxy`, `ruff server`, `--version`, `--help` pass through without locking.

## How it works

```
~/bin/
├── ai-lock              # Core: flock + resource gate + per-tool lock
├── _ai-wrapped          # Generic: auto-detect tool name, find real binary
├── vitest → _ai-wrapped # ─┐
├── jest   → _ai-wrapped #  │ Layer 1: Direct tool interception
├── pytest → _ai-wrapped #  │ (symlinks — any direct call is locked)
├── ruff   → _ai-wrapped #  │
├── biome  → _ai-wrapped #  │
├── ty     → _ai-wrapped #  │
├── tsc    → _ai-wrapped #  │
├── mypy   → _ai-wrapped #  │
├── eslint → _ai-wrapped # ─┘
├── bun                  # ─┐
├── bunx                 #  │ Layer 2: Package manager interception
├── npm                  #  │ (only heavy subcommands are locked;
├── npx                  #  │  install/dev/build pass through)
└── uv                   # ─┘
```

`~/bin` is placed first in `$PATH`. When any AI agent calls `vitest`, `ruff`, `bun test`, etc., the wrapper:

1. Removes `~/bin` from PATH to find the **real** binary
2. Checks system resources (CPU load, available RAM)
3. Acquires a per-project, per-tool `flock` lock
4. Runs the real command
5. Releases the lock on exit (kernel guarantees release even on crash)

## Installation

```bash
git clone https://github.com/RobertWsp/ai-lock.git
cd ai-lock
./install.sh
source ~/.zshrc  # or open a new terminal
```

Or one-liner:

```bash
curl -fsSL https://raw.githubusercontent.com/RobertWsp/ai-lock/main/install.sh | bash
```

## Verification

```bash
# Should point to ~/bin/ruff (wrapper)
which ruff

# --version passes through (no lock)
ruff --version

# check triggers the lock
ruff check .
# Output: TEST_LOCK_ACQUIRED: ruff — starting.
```

## What gets locked

| Command | Locked? | Lock key |
|---|---|---|
| `vitest run` | ✅ | `vitest` |
| `pytest -v` | ✅ | `pytest` |
| `ruff check .` | ✅ | `ruff` |
| `biome check` | ✅ | `biome` |
| `ty check` | ✅ | `ty` |
| `tsc --noEmit` | ✅ | `tsc` |
| `bun test` | ✅ | `bun-test` |
| `bun run lint` | ✅ | `lint` |
| `npm test` | ✅ | `npm-test` |
| `uv run pytest` | ✅ | `pytest` |
| `npx vitest` | ✅ | `vitest` |
| `biome lsp-proxy` | ❌ | — (LSP daemon) |
| `ruff server` | ❌ | — (LSP daemon) |
| `ruff --version` | ❌ | — (instant) |
| `bun install` | ❌ | — (not heavy) |
| `bun dev` | ❌ | — (not heavy) |
| `npm install` | ❌ | — (not heavy) |
| `uv pip install` | ❌ | — (not heavy) |

## Concurrency model

**Different tools run in parallel** (if resources allow):
```
✅ vitest + ruff + biome  →  3 different locks, all run simultaneously
```

**Same tool is serialized** (per project):
```
⏳ vitest + vitest  →  second waits for first to finish
```

**Resource gate** blocks all tools when system is overloaded:
```
⏳ CPU > 75% of cores OR RAM < 2GB free  →  wait for resources
```

## Configuration

| Env variable | Default | Description |
|---|---|---|
| `AI_LOCK_MAX_LOAD_PCT` | `75` | Max CPU load as % of cores |
| `AI_LOCK_MIN_MEM_MB` | `2048` | Min available RAM in MB |
| `AI_LOCK_RESOURCE_INTERVAL` | `3` | Seconds between resource checks |

## Output contract (for AI agents)

The lock system emits structured messages that AI agents can parse:

```
TEST_RESOURCE_WAIT: system busy (...). Waiting. NOT an error.
TEST_LOCK_WAIT: <tool> already running (...). Waiting for lock. NOT an error.
TEST_LOCK_ACQUIRED: <tool> — starting.
```

**For AI prompt/rules**, add:

```
If output contains TEST_LOCK_WAIT or TEST_RESOURCE_WAIT:
- This is NOT an error. The process is waiting for a lock or resources.
- Do NOT kill the process.
- Do NOT start another instance.
- Wait for TEST_LOCK_ACQUIRED to appear.
```

## Uninstall

```bash
./uninstall.sh
```

Or manually:

```bash
rm -f ~/bin/{ai-lock,_ai-wrapped,vitest,jest,pytest,ruff,biome,ty,tsc,mypy,eslint,bun,bunx,npm,npx,uv}
# Remove the ai-lock PATH line from ~/.zshrc and ~/.bashrc
```

## Requirements

- **Linux** (uses `flock`, `/proc/loadavg`, `/proc/meminfo`)
- **bash** ≥ 4.0
- **flock** (part of `util-linux`, installed by default on most distros)

## License

MIT
