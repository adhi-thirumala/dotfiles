# Deferred zsh-syntax-highlighting: keystrokes are drawn immediately and the
# highlighter (~8ms for a 100-char line) runs once zle is idle, then redraws.
# While keys are queued (fast typing, paste) it waits for the burst to end.
# Source right after zsh-syntax-highlighting.zsh (needs zsh >= 5.9, where it
# hooks zle-line-pre-redraw via add-zle-hook-widget). The final highlight on
# Enter (zle-line-finish) stays synchronous so accepted lines keep colors.

(( ${+functions[_zsh_highlight__zle-line-pre-redraw]} )) || return

# zle -F on /dev/null fires as soon as zle next waits for input, i.e. right
# after the current keystroke has been displayed.
exec {_hl_idle_fd}</dev/null
typeset -gi _hl_armed=0

function _hl_pre_redraw {
  (( _hl_armed )) && return
  [[ $BUFFER == ${_ZSH_HIGHLIGHT_PRIOR_BUFFER-} && $CURSOR == ${_ZSH_HIGHLIGHT_PRIOR_CURSOR-} ]] && return
  _hl_armed=1
  zle -F -w $_hl_idle_fd _hl_run
}

function _hl_run {
  zle -F $_hl_idle_fd
  _hl_armed=0
  # More input queued: the redraw after it re-arms us.
  (( PENDING || KEYS_QUEUED_COUNT )) && return
  true && _zsh_highlight
  zle -R
}
zle -N _hl_run

add-zle-hook-widget -d zle-line-pre-redraw _zsh_highlight__zle-line-pre-redraw
add-zle-hook-widget zle-line-pre-redraw _hl_pre_redraw
