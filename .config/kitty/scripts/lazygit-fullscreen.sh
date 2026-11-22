#!/bin/zsh

export LG_CONFIG_FILE="$HOME/.config/lazygit/config.yaml"
export PATH="/opt/homebrew/bin:$PATH"

# Save the current layout of the focused tab
CURRENT_LAYOUT=$(kitty @ ls | jq -r '.[].tabs[] | select(.is_focused) | .layout')

# Switch to stack layout so lazygit fills the entire Kitty tab
kitty @ goto-layout stack

# Run lazygit
/opt/homebrew/bin/lazygit

# Restore the original layout when lazygit exits
kitty @ goto-layout "$CURRENT_LAYOUT"
