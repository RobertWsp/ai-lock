#!/usr/bin/env bash
set -euo pipefail

# ============================================================================
# ai-lock uninstaller — removes all wrappers and PATH config
# ============================================================================

INSTALL_DIR="$HOME/bin"

DIRECT_TOOLS=(vitest jest pytest ruff biome ty tsc mypy eslint)
PKG_WRAPPERS=(bun bunx npm npx uv)
CORE_FILES=(ai-lock _ai-wrapped)

echo "ai-lock uninstaller"
echo "===================="
echo ""

# --- Remove files ---
for f in "${CORE_FILES[@]}" "${PKG_WRAPPERS[@]}"; do
  if [[ -f "$INSTALL_DIR/$f" ]]; then
    rm -f "$INSTALL_DIR/$f"
    echo "  Removed: $INSTALL_DIR/$f"
  fi
done

for tool in "${DIRECT_TOOLS[@]}"; do
  if [[ -L "$INSTALL_DIR/$tool" ]]; then
    rm -f "$INSTALL_DIR/$tool"
    echo "  Removed: $INSTALL_DIR/$tool (symlink)"
  fi
done

# --- Remove PATH config ---
for config in "$HOME/.zshrc" "$HOME/.bashrc"; do
  if [[ -f "$config" ]] && grep -qF 'ai-lock' "$config"; then
    sed -i '/ai-lock/d' "$config"
    echo "  Cleaned: $config"
  fi
done

# --- Cleanup lock files ---
rm -f "${XDG_RUNTIME_DIR:-/tmp}"/ai-lock-*.lock "${XDG_RUNTIME_DIR:-/tmp}"/ai-lock-*.holder 2>/dev/null
echo "  Cleaned: lock files"

echo ""
echo "Uninstall complete. Open a new terminal to apply."
