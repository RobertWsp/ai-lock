#!/usr/bin/env bash
set -euo pipefail

# ============================================================================
# ai-lock installer
#
# Installs per-project, per-tool lock system to prevent multiple AI sessions
# from running heavy operations simultaneously.
#
# Usage: curl -fsSL https://raw.githubusercontent.com/RobertWsp/ai-lock/main/install.sh | bash
#    or: git clone https://github.com/RobertWsp/ai-lock && cd ai-lock && ./install.sh
# ============================================================================

INSTALL_DIR="$HOME/bin"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"

# Tools to create symlinks for (direct interception via _ai-wrapped)
DIRECT_TOOLS=(vitest jest pytest ruff biome ty tsc mypy eslint)

# Package manager wrappers (smart subcommand interception)
PKG_WRAPPERS=(bun bunx npm npx uv)

echo "ai-lock installer"
echo "=================="
echo ""

# --- Pre-flight checks ---
if [[ "$(uname)" != "Linux" ]]; then
  echo "ERROR: ai-lock requires Linux (uses flock + /proc)." >&2
  exit 1
fi

if ! command -v flock &>/dev/null; then
  echo "ERROR: flock not found. Install util-linux." >&2
  exit 1
fi

# --- Create install directory ---
mkdir -p "$INSTALL_DIR"
echo "[1/5] Install directory: $INSTALL_DIR"

# --- Copy core scripts ---
cp "$SCRIPT_DIR/bin/ai-lock" "$INSTALL_DIR/ai-lock"
cp "$SCRIPT_DIR/bin/_ai-wrapped" "$INSTALL_DIR/_ai-wrapped"
chmod +x "$INSTALL_DIR/ai-lock" "$INSTALL_DIR/_ai-wrapped"
echo "[2/5] Core scripts installed (ai-lock, _ai-wrapped)"

# --- Copy package manager wrappers ---
for wrapper in "${PKG_WRAPPERS[@]}"; do
  if [[ -f "$SCRIPT_DIR/bin/wrappers/$wrapper" ]]; then
    cp "$SCRIPT_DIR/bin/wrappers/$wrapper" "$INSTALL_DIR/$wrapper"
    chmod +x "$INSTALL_DIR/$wrapper"
  fi
done
echo "[3/5] Package manager wrappers installed (${PKG_WRAPPERS[*]})"

# --- Create symlinks for direct tools ---
for tool in "${DIRECT_TOOLS[@]}"; do
  ln -sf _ai-wrapped "$INSTALL_DIR/$tool"
done
echo "[4/5] Tool symlinks created (${DIRECT_TOOLS[*]})"

# --- Configure PATH ---
PATH_LINE='export PATH="$HOME/bin:$PATH"'
PATH_COMMENT='# ai-lock: MUST be first in PATH to intercept test/lint/typecheck commands'

add_to_shell_config() {
  local config_file="$1"
  if [[ -f "$config_file" ]]; then
    if ! grep -qF 'ai-lock' "$config_file"; then
      echo "" >> "$config_file"
      echo "$PATH_COMMENT" >> "$config_file"
      echo "$PATH_LINE" >> "$config_file"
      echo "  Added to $config_file"
    else
      echo "  Already in $config_file (skipped)"
    fi
  fi
}

echo "[5/5] Configuring PATH..."
add_to_shell_config "$HOME/.zshrc"
add_to_shell_config "$HOME/.bashrc"

# --- Verify ---
echo ""
echo "Installation complete!"
echo ""
echo "To activate now:  source ~/.zshrc  (or open a new terminal)"
echo ""
echo "Verify with:      which ruff   # should show $INSTALL_DIR/ruff"
echo "                  ruff --version  # should run without lock message"
echo "                  ruff check .    # should show TEST_LOCK_ACQUIRED"
