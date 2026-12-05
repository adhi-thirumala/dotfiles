# Shell basics previously provided by oh-my-zsh's lib/*.zsh, without the
# framework: same options, completion styles, key bindings and aliases, but
# no update check, compaudit, compdump metadata pass, or startup forks.
# Sourced from the Home Manager-generated .zshrc (nix/home/zsh.nix), which
# sets LS_COLORS (build-time dircolors) and fpath before this runs.

ZSH_CACHE_DIR=${XDG_CACHE_HOME:-$HOME/.cache}/zsh
[[ -d $ZSH_CACHE_DIR ]] || mkdir -p $ZSH_CACHE_DIR

# --- completion system ------------------------------------------------------
# Full compinit (rescans fpath) only when fpath changed since the dump was
# written; otherwise trust the dump. "Changed" = a dir resolves to a different
# path (a home-manager switch swaps /nix/store paths, whose mtimes are all 1)
# or a mutable dir is newer than the dump (a distro package added a file).
autoload -Uz compinit
() {
  local dump=$ZSH_CACHE_DIR/zcompdump-$ZSH_VERSION d key=
  for d in $fpath; do
    [[ -d $d ]] && key+=${d:A}:
  done
  if [[ -s $dump && -r $dump.fpath && "$(<$dump.fpath)" == $key ]]; then
    for d in $fpath; do
      [[ $d -nt $dump ]] && { compinit -i -d $dump; touch $dump; break }
    done
    (( $+functions[compdef] )) || compinit -C -d $dump
  else
    compinit -i -d $dump
    print -r -- $key >| $dump.fpath
  fi
  [[ $dump.zwc -nt $dump ]] || zcompile -R -- $dump 2>/dev/null
}
autoload -U +X bashcompinit && bashcompinit

WORDCHARS=''
unsetopt menu_complete flowcontrol
setopt auto_menu complete_in_word always_to_end

zmodload -i zsh/complist
bindkey -M menuselect '^o' accept-and-infer-next-history
zstyle ':completion:*:*:*:*:*' menu select
zstyle ':completion:*' matcher-list 'm:{[:lower:][:upper:]}={[:upper:][:lower:]}' 'r:|=*' 'l:|=* r:|=*'
zstyle ':completion:*' special-dirs true
zstyle ':completion:*:*:kill:*:processes' list-colors '=(#b) #([0-9]#) ([0-9a-z-]#)*=01;34=0=01'
zstyle ':completion:*:*:*:*:processes' command "ps -u $USERNAME -o pid,user,comm -w -w"
zstyle ':completion:*:cd:*' tag-order local-directories directory-stack path-directories
zstyle ':completion:*' use-cache yes
zstyle ':completion:*' cache-path $ZSH_CACHE_DIR
zstyle ':completion:*:*:*:users' ignored-patterns \
        adm amanda apache at avahi avahi-autoipd beaglidx bin cacti canna \
        clamav daemon dbus distcache dnsmasq dovecot fax ftp games gdm \
        gkrellmd gopher hacluster haldaemon halt hsqldb ident junkbust kdm \
        ldap lp mail mailman mailnull man messagebus mldonkey mysql nagios \
        named netdump news nfsnobody nobody nscd ntp nut nx obsrun openvpn \
        operator pcap polkitd postfix postgres privoxy pulse pvm quagga radvd \
        rpc rpcuser rpm rtkit scard shutdown squid sshd statd svn sync tftp \
        usbmux uucp vcsa wwwrun xfs '_*'
zstyle '*' single-ignored show

[[ -z $LS_COLORS ]] || zstyle ':completion:*' list-colors "${(s.:.)LS_COLORS}"

# --- history ----------------------------------------------------------------
# HISTFILE/HISTSIZE and the dedup/share options come from programs.zsh.history.
setopt hist_verify
alias history='fc -l 1'

# --- directories ------------------------------------------------------------
setopt auto_cd auto_pushd pushd_ignore_dups pushdminus
alias -g ...='../..' ....='../../..' .....='../../../..' ......='../../../../..'
alias -- -='cd -'
for _i in {1..9}; do alias $_i="cd -$_i"; done; unset _i
alias md='mkdir -p' rd=rmdir
alias lsa='ls -lah' l='ls -lah' ll='ls -lh' la='ls -lAh'
function d() {
  if [[ -n $1 ]]; then dirs "$@"; else dirs -v | head -n 10; fi
}
compdef _dirs d

# --- misc -------------------------------------------------------------------
autoload -Uz is-at-least bracketed-paste-magic url-quote-magic
zle -N bracketed-paste bracketed-paste-magic
zle -N self-insert url-quote-magic
setopt multios long_list_jobs interactivecomments prompt_subst
: ${PAGER:=less} ${LESS:=-R}
export PAGER LESS
alias _='sudo '
alias grep='grep --color=auto --exclude-dir={.bzr,CVS,.git,.hg,.svn,.idea,.tox,.venv,venv}'
alias egrep='grep -E' fgrep='grep -F'
function diff { command diff --color "$@" }

# --- key bindings (emacs) ---------------------------------------------------
# Keep the terminal in application mode while zle is active, so $terminfo
# key sequences are the ones the terminal actually sends.
if (( ${+terminfo[smkx]} && ${+terminfo[rmkx]} )); then
  function zle-line-init { echoti smkx }
  function zle-line-finish { echoti rmkx }
  zle -N zle-line-init
  zle -N zle-line-finish
fi

bindkey -e
autoload -U up-line-or-beginning-search down-line-or-beginning-search edit-command-line
zle -N up-line-or-beginning-search
zle -N down-line-or-beginning-search
zle -N edit-command-line

() {
  local m
  for m in emacs viins vicmd; do
    [[ -n ${terminfo[kpp]} ]]   && bindkey -M $m ${terminfo[kpp]} up-line-or-history
    [[ -n ${terminfo[knp]} ]]   && bindkey -M $m ${terminfo[knp]} down-line-or-history
    bindkey -M $m '^[[A' up-line-or-beginning-search
    [[ -n ${terminfo[kcuu1]} ]] && bindkey -M $m ${terminfo[kcuu1]} up-line-or-beginning-search
    bindkey -M $m '^[[B' down-line-or-beginning-search
    [[ -n ${terminfo[kcud1]} ]] && bindkey -M $m ${terminfo[kcud1]} down-line-or-beginning-search
    [[ -n ${terminfo[khome]} ]] && bindkey -M $m ${terminfo[khome]} beginning-of-line
    [[ -n ${terminfo[kend]} ]]  && bindkey -M $m ${terminfo[kend]} end-of-line
    [[ -n ${terminfo[kcbt]} ]]  && bindkey -M $m ${terminfo[kcbt]} reverse-menu-complete
    bindkey -M $m '^?' backward-delete-char
    if [[ -n ${terminfo[kdch1]} ]]; then
      bindkey -M $m ${terminfo[kdch1]} delete-char
    else
      bindkey -M $m '^[[3~' delete-char
      bindkey -M $m '^[3;5~' delete-char
    fi
    bindkey -M $m '^[[3;5~' kill-word
    bindkey -M $m '^[[1;5C' forward-word
    bindkey -M $m '^[[1;5D' backward-word
  done
}
bindkey '\ew' kill-region
bindkey -s '\el' '^q ls\n'
bindkey '^r' history-incremental-search-backward
bindkey ' ' magic-space
bindkey '\C-x\C-e' edit-command-line
bindkey '^[m' copy-prev-shell-word

# --- terminal title + cwd reporting ------------------------------------------
# Title: "user@host:dir" at the prompt, the running command while it runs.
# OSC 7 tells the terminal the cwd (new tabs/splits open there).
case $TERM in
  xterm*|tmux*|screen*|alacritty*|foot*|wezterm*|rxvt*|konsole*|st*|contour*)
    function _title_precmd { print -Pn '\e]2;%n@%m:%~\a' }
    function _title_preexec {
      emulate -L zsh
      print -n "\e]2;${${1//[[:cntrl:]]/}[1,100]}\a"
    }
    function _osc7_cwd {
      emulate -L zsh -o extended_glob -o no_multibyte
      print -n "\e]7;file://$HOST${PWD//(#m)[^A-Za-z0-9\/._~-]/%${(l:2::0:)$(( [##16] #MATCH ))}}\e\\"
    }
    autoload -Uz add-zsh-hook
    add-zsh-hook precmd _title_precmd
    add-zsh-hook preexec _title_preexec
    add-zsh-hook precmd _osc7_cwd
    ;;
esac
