# Enable Powerlevel10k instant prompt. Should stay close to the top of this file.
# Initialization code that may require console input (password prompts, [y/n]
# confirmations, etc.) must go above this block; everything else may go below.
if [[ -r "${XDG_CACHE_HOME:-$HOME/.cache}/p10k-instant-prompt-${(%):-%n}.zsh" ]]; then
  source "${XDG_CACHE_HOME:-$HOME/.cache}/p10k-instant-prompt-${(%):-%n}.zsh"
fi

# Plugins (third-party git checkouts) live in XDG data, config in $ZDOTDIR.
ZSH_PLUGINS=${XDG_DATA_HOME:-$HOME/.local/share}/zsh/plugins

# Local completions (autoloaded on first Tab instead of parsed at startup).
fpath=($ZDOTDIR/completions $fpath)

(( $+functions[_zst_mark] )) && _zst_mark 'zshrc: before base'
# Options, completion, key bindings and aliases formerly from oh-my-zsh.
source $ZDOTDIR/base.zsh
source $ZDOTDIR/git.zsh
source $ZSH_PLUGINS/powerlevel10k/powerlevel10k.zsh-theme
(( $+functions[_zst_mark] )) && _zst_mark 'zshrc: after base+theme'

export EDITOR='nvim'
# To customize prompt, run `p10k configure` or edit $ZDOTDIR/.p10k.zsh.
[[ ! -f $ZDOTDIR/.p10k.zsh ]] || source $ZDOTDIR/.p10k.zsh
source $ZDOTDIR/p10k-langver.zsh
source $ZDOTDIR/p10k-cloud.zsh
(( $+functions[_zst_mark] )) && _zst_mark 'zshrc: after p10k config'

source $ZSH_PLUGINS/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh
source $ZDOTDIR/zsh-hl-defer.zsh
(( $+functions[_zst_mark] )) && _zst_mark 'zshrc: after syntax-highlighting'

export PATH=$HOME/.local/bin:$PATH
alias help='gh copilot suggest'


# BEGIN opam configuration
# This is useful if you're using opam as it adds:
#   - the correct directories to the PATH
#   - auto-completion for the opam binary
# This section can be safely removed at any time if needed.
[[ ! -r '/home/adhi/.opam/opam-init/init.zsh' ]] || source '/home/adhi/.opam/opam-init/init.zsh' > /dev/null 2> /dev/null
(( $+functions[_zst_mark] )) && _zst_mark 'zshrc: after opam'
# END opam configuration
#
# GEMINI API KEY CONFIG FOR AIDER
source ~/.gemini_api.zsh
export PATH=$PATH:/home/adhi/.nix-profile/bin
export GPG_TTY=$TTY


# opencode
export PATH=/home/adhi/.opencode/bin:$PATH
alias ls='exa --color=always --group-directories-first'
# shellcheck shell=bash

# =============================================================================
#
# Utility functions for zoxide.
#

# pwd based on the value of _ZO_RESOLVE_SYMLINKS.
function __zoxide_pwd() {
    \builtin pwd -L
}

# cd + custom logic based on the value of _ZO_ECHO.
function __zoxide_cd() {
    # shellcheck disable=SC2164
    \builtin cd -- "$@"
}

# =============================================================================
#
# Hook configuration for zoxide.
#

# Hook to add new entries to the database.
function __zoxide_hook() {
    # shellcheck disable=SC2312
    \command zoxide add -- "$(__zoxide_pwd)"
}

# Initialize hook.
\builtin typeset -ga precmd_functions
\builtin typeset -ga chpwd_functions
# shellcheck disable=SC2034,SC2296
precmd_functions=("${(@)precmd_functions:#__zoxide_hook}")
# shellcheck disable=SC2034,SC2296
chpwd_functions=("${(@)chpwd_functions:#__zoxide_hook}")
chpwd_functions+=(__zoxide_hook)

# Report common issues.
function __zoxide_doctor() {
    [[ ${_ZO_DOCTOR:-1} -ne 0 ]] || return 0
    [[ ${chpwd_functions[(Ie)__zoxide_hook]:-} -eq 0 ]] || return 0

    _ZO_DOCTOR=0
    \builtin printf '%s\n' \
        'zoxide: detected a possible configuration issue.' \
        'Please ensure that zoxide is initialized right at the end of your shell configuration file (usually ~/.zshrc).' \
        '' \
        'If the issue persists, consider filing an issue at:' \
        'https://github.com/ajeetdsouza/zoxide/issues' \
        '' \
        'Disable this message by setting _ZO_DOCTOR=0.' \
        '' >&2
}

# =============================================================================
#
# When using zoxide with --no-cmd, alias these internal functions as desired.
#

# Jump to a directory using only keywords.
function __zoxide_z() {
    __zoxide_doctor
    if [[ "$#" -eq 0 ]]; then
        __zoxide_cd ~
    elif [[ "$#" -eq 1 ]] && { [[ -d "$1" ]] || [[ "$1" = '-' ]] || [[ "$1" =~ ^[-+][0-9]$ ]]; }; then
        __zoxide_cd "$1"
    elif [[ "$#" -eq 2 ]] && [[ "$1" = "--" ]]; then
        __zoxide_cd "$2"
    else
        \builtin local result
        # shellcheck disable=SC2312
        result="$(\command zoxide query --exclude "$(__zoxide_pwd)" -- "$@")" && __zoxide_cd "${result}"
    fi
}

# Jump to a directory using interactive search.
function __zoxide_zi() {
    __zoxide_doctor
    \builtin local result
    result="$(\command zoxide query --interactive -- "$@")" && __zoxide_cd "${result}"
}

# =============================================================================
#
# Commands for zoxide. Disable these using --no-cmd.
#

function z() {
    __zoxide_z "$@"
}

function zi() {
    __zoxide_zi "$@"
}

# Completions.
if [[ -o zle ]]; then
    __zoxide_result=''

    function __zoxide_z_complete() {
        # Only show completions when the cursor is at the end of the line.
        # shellcheck disable=SC2154
        [[ "${#words[@]}" -eq "${CURRENT}" ]] || return 0

        if [[ "${#words[@]}" -eq 2 ]]; then
            # Show completions for local directories.
            _cd -/

        elif [[ "${words[-1]}" == '' ]]; then
            # Show completions for Space-Tab.
            # shellcheck disable=SC2086
            __zoxide_result="$(\command zoxide query --exclude "$(__zoxide_pwd || \builtin true)" --interactive -- ${words[2,-1]})" || __zoxide_result=''

            # Set a result to ensure completion doesn't re-run
            compadd -Q ""

            # Bind '\e[0n' to helper function.
            \builtin bindkey '\e[0n' '__zoxide_z_complete_helper'
            # Sends query device status code, which results in a '\e[0n' being sent to console input.
            \builtin printf '\e[5n'

            # Report that the completion was successful, so that we don't fall back
            # to another completion function.
            return 0
        fi
    }

    function __zoxide_z_complete_helper() {
        if [[ -n "${__zoxide_result}" ]]; then
            # shellcheck disable=SC2034,SC2296
            BUFFER="z ${(q-)__zoxide_result}"
            __zoxide_result=''
            \builtin zle reset-prompt
            \builtin zle accept-line
        else
            \builtin zle reset-prompt
        fi
    }
    \builtin zle -N __zoxide_z_complete_helper

    [[ "${+functions[compdef]}" -ne 0 ]] && \compdef __zoxide_z_complete z
fi

# =============================================================================
#
# To initialize zoxide, add this to your shell configuration file (usually ~/.zshrc):
#
# eval "$(zoxide init zsh)"
#
#
#
export PATH=$PATH:/home/adhi/.local/share/JetBrains/Toolbox/scripts

export PATH=$PATH:/home/adhi/.config/private-scripts/

alias ssh='kitty +kitten ssh'
export PATH="/home/adhi/.bun/bin:$PATH"
alias lg=lazygit
alias ns==niri-session
() { local -a cpus=(/sys/devices/system/cpu/cpu<->(N/)); export MAKEFLAGS="--jobs=${#cpus}"; }
alias c=cargo
alias cb="cargo build"
alias cr="cargo run"
alias ct="cargo test"
alias cbr="cargo build --release"
alias ctr="cargo test --release"
alias crr="cargo run --release"
alias cch="cargo check"
alias oc=opencode
alias iwc="iwctl station wlan0 connect"
alias iwdc="iwctl station wlan0 disconnect"
alias iws="iwctl station wlan0 scan on"
alias iwg="iwctl station wlan0 get-networks"
alias iwd="iwctl station wlan0 disconnect"
alias cac="cloudflared access curl"
alias p1="ping 1.1.1.1"
# Cache `direnv hook zsh`; regenerated when the direnv binary changes.
() {
  local f=${XDG_CACHE_HOME:-$HOME/.cache}/zsh/direnv-hook.zsh
  if [[ ! -s $f || $commands[direnv] -nt $f ]]; then
    mkdir -p ${f:h} && direnv hook zsh >| $f
  fi
  source $f
}
# Skip the opam/direnv forks on prompts where they can't change anything.
source $ZDOTDIR/prompt-hooks.zsh
typeset -U path fpath
source ~/.ai.env
# Keep large sourced files byte-compiled; zsh loads file.zwc when it is newer
# than file. Recompiles after edits/updates take effect from the next shell.
() {
  local f
  for f in $ZDOTDIR/{.p10k,base,git}.zsh $ZSH_PLUGINS/zsh-syntax-highlighting/{zsh-syntax-highlighting.zsh,highlighters/*/*.zsh}(N); do
    [[ $f.zwc -nt $f ]] || zcompile -R -- $f 2>/dev/null
  done
}
# TEMP startup trace (see $ZDOTDIR/startup-trace.zsh)
if (( $+functions[_zst_mark] )); then
  _zst_mark 'zshrc: end'
  precmd_functions=(_zst_precmd $precmd_functions)
  autoload -Uz add-zle-hook-widget && add-zle-hook-widget line-init _zst_done
fi
export GPG_TTY=$(tty)



# Added by Antigravity CLI installer
export PATH="/home/adhi/.local/bin:$PATH"
