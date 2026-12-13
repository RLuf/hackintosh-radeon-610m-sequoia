#!/bin/bash
# SPDX-License-Identifier: GPL-2.0-only
# Copyright (C) 2026 Roger Luft <https://github.com/RLuf>
# Part of the Radeon 610M macOS port: https://github.com/RLuf/hackintosh-radeon-610m-sequoia
# Installs Claude Code (CLI) on macOS, to work directly on the machine, without a bridge.
# Uses the official installer, which writes the binary to ~/.local/bin/claude.
# Usage: bash instala-claude-mac.sh
set -u
curl -fsSL https://claude.ai/install.sh | bash 2>&1 | tail -15
if ! grep -q '.local/bin' "$HOME/.zshrc" 2>/dev/null; then
  echo 'export PATH="$HOME/.local/bin:$PATH"' >> "$HOME/.zshrc"
fi
ls -la "$HOME/.local/bin/claude" 2>&1
"$HOME/.local/bin/claude" --version 2>&1 | head -2
