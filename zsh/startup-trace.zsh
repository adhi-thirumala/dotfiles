# TEMPORARY diagnostic: catch intermittently slow interactive zsh startups.
# Sourced from ~/.zshenv. Every interactive shell appends one line to
# ~/.cache/zsh-startup/summary.log; shells slower than _zst_slow seconds (time
# from zsh start until the line editor accepts input) also write a full
# report (phase marks + zprof) to ~/.cache/zsh-startup/<time>-<pid>.log.
# Remove this file, the line in ~/.zshenv and the _zst_* lines in $ZDOTDIR/.zshrc when done.
[[ -o interactive ]] || return
zmodload zsh/datetime zsh/zprof
typeset -gF _zst_t0=$EPOCHREALTIME
typeset -gF _zst_slow=${ZST_SLOW:-0.8}
typeset -g  _zst_load0="$(</proc/loadavg)"
typeset -ga _zst_marks

_zst_mark() {
  local ms
  printf -v ms '%7.1f' $(( (EPOCHREALTIME - _zst_t0) * 1000 ))
  _zst_marks+=("${ms}ms  $1")
}

_zst_precmd() {
  _zst_mark 'first precmd (start of hooks)'
  precmd_functions=(${precmd_functions:#_zst_precmd})
}

_zst_done() {
  add-zle-hook-widget -d line-init _zst_done
  _zst_mark 'line editor ready'
  local -F total=$(( EPOCHREALTIME - _zst_t0 ))
  local d=${XDG_CACHE_HOME:-$HOME/.cache}/zsh-startup
  local stamp=$(strftime '%F %T' ${_zst_t0%.*})
  [[ -d $d ]] || mkdir -p $d
  printf '%s pid=%d total=%.3fs pane=%s pwd=%s load=%s\n' \
    $stamp $$ $total "${HERDR_PANE_ID:--}" $PWD "${_zst_load0% *}" >>| $d/summary.log
  if (( total > _zst_slow )); then
    {
      print "start=$stamp pid=$$ tty=$TTY pwd=$PWD pane=${HERDR_PANE_ID:--} total=${total}s"
      print "loadavg at start: $_zst_load0"
      print "loadavg at ready: $(</proc/loadavg)"
      print '\n== phases =='
      print -l $_zst_marks
      print '\n== zprof =='
      zprof
    } >| $d/$(strftime '%Y%m%d-%H%M%S' ${_zst_t0%.*})-$$.log
  fi
  zprof -c
  zmodload -u zsh/zprof 2>/dev/null
}
