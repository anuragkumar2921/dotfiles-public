#!/bin/zsh

export LG_CONFIG_FILE="$HOME/.config/lazygit/config.yaml"
export PATH="/opt/homebrew/bin:$PATH"
# Non-interactive zsh skips .zshrc/env.zsh, so lazygit's editor would get the old config
export NVIM_APPNAME=nvim-native

# Save the current layout of the focused tab
CURRENT_LAYOUT=$(kitty @ ls | jq -r '.[].tabs[] | select(.is_focused) | .layout')

# Switch to stack layout so lazygit fills the entire Kitty tab. Skip it when
# already in stack (zoomed with prefix+m): switching to the same layout makes
# kitty remember stack as the previous layout, so prefix+m can't zoom out
if [[ "$CURRENT_LAYOUT" != "stack" ]]; then
  kitty @ goto-layout stack
fi

# Tell the tab bar to hide the zoom icon while lazygit is open. Set on this
# overlay window, so it goes away when lazygit closes.
kitty @ set-user-vars lazygit_fullscreen=1

# Run lazygit
/opt/homebrew/bin/lazygit

# Restore the original layout when lazygit exits
if [[ "$CURRENT_LAYOUT" != "stack" ]]; then
  kitty @ goto-layout "$CURRENT_LAYOUT"
fi
