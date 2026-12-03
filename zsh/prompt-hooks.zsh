# Gates for per-prompt hooks that fork. Both ran a process before every prompt,
# delaying input after each command by ~45ms (opam) and ~10ms (direnv).
# Source after opam's init.zsh and the direnv hook.

zmodload -F zsh/stat b:zstat

# --- opam -------------------------------------------------------------------
# opam's hook runs `opam env` every prompt. Its output only changes with
# $OPAMSWITCH, a local _opam switch at/above $PWD, the selected global switch
# (~/.opam/config) or the switch's environment file, so fingerprint those.
typeset -g _opam_env_fp=

function _opam_env_fingerprint {
  local root=${OPAMROOT:-$HOME/.opam} d=$PWD loc=
  while [[ $d != / ]]; do
    [[ -d $d/_opam ]] && { loc=$d; break }
    d=${d:h}
  done
  local -a cfg env
  zstat -A cfg +mtime -- $root/config 2>/dev/null
  zstat -A env +mtime -- ${OPAM_SWITCH_PREFIX:-/nonexistent}/.opam-switch/environment 2>/dev/null
  REPLY="$OPAMSWITCH|$loc|$cfg[1]|$env[1]"
}

# On the first prompt, trust an inherited environment (e.g. from the session)
# if it points at the configured global switch and its bin dir is on PATH;
# otherwise run opam once. (OPAM_LAST_ENV can't be used to detect staleness:
# `opam env --readonly` never refreshes it.)
function _opam_env_inherited_ok {
  local root=${OPAMROOT:-$HOME/.opam} sw
  [[ $REPLY == '||'* ]] || return 1     # no $OPAMSWITCH, no local _opam switch
  [[ -n $OPAM_SWITCH_PREFIX && ":$PATH:" == *":$OPAM_SWITCH_PREFIX/bin:"* ]] || return 1
  [[ -r $root/config ]] || return 1
  sw=${${(M)${(f)"$(<$root/config)"}:#switch: *}#switch: }
  sw=${(Q)sw}
  [[ $sw == /* ]] && sw=$sw/_opam || sw=$root/$sw
  [[ $sw == $OPAM_SWITCH_PREFIX ]]
}

function _opam_env_gate {
  emulate -L zsh
  local REPLY
  _opam_env_fingerprint
  [[ $REPLY == $_opam_env_fp ]] && return
  if [[ -z $_opam_env_fp ]] && _opam_env_inherited_ok; then
    _opam_env_fp=$REPLY
    return
  fi
  eval "$(opam env --shell=zsh --readonly 2>/dev/null <&-)"
  _opam_env_fingerprint   # OPAM_SWITCH_PREFIX may have changed
  _opam_env_fp=$REPLY
}

if (( ${+functions[_opam_env_hook]} )); then
  precmd_functions=(${precmd_functions:#_opam_env_hook} _opam_env_gate)
fi

# --- direnv -----------------------------------------------------------------
# Only ask direnv when it has something to do: an env is loaded (it may need
# reloading or unloading) or an .envrc exists at/above $PWD.
function _direnv_gate {
  if [[ -z ${DIRENV_DIR-}${DIRENV_DIFF-} ]]; then
    local d=$PWD
    until [[ -e $d/.envrc ]]; do
      [[ $d == / ]] && return
      d=${d:h}
    done
  fi
  _direnv_hook
}

if (( ${+functions[_direnv_hook]} )); then
  precmd_functions=(${precmd_functions/#%_direnv_hook/_direnv_gate})
  chpwd_functions=(${chpwd_functions/#%_direnv_hook/_direnv_gate})
fi
