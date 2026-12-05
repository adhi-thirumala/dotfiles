# powerlevel10k segment `langver`: node/go/python/java/php/ruby versions, shown
# only inside a project of that language, without blocking the prompt.
#
# - Project detection runs on cd: stats marker files (package.json, go.mod, ...)
#   in $PWD and its parents, stopping below $HOME.
# - Versions are cached per (language, resolved binary, binary mtime) in
#   ~/.cache/zsh/langver.zsh, shared by all shells; a cached version is shown
#   with zero forks. An unknown one runs `<tool> --version` in the background
#   and the prompt is redrawn when it finishes.
# Enable by adding `langver` to POWERLEVEL9K_*_PROMPT_ELEMENTS.

zmodload -F zsh/stat b:zstat
zmodload -F zsh/system b:sysread

typeset -ga _lv_order=(node go python java php ruby)
typeset -gA _lv_markers=(
  node   'package.json'
  go     'go.mod'
  python 'pyproject.toml uv.lock .python-version requirements.txt setup.py Pipfile'
  java   'pom.xml build.gradle build.gradle.kts settings.gradle settings.gradle.kts build.sbt'
  php    'composer.json'
  ruby   'Gemfile'
)
typeset -gA _lv_cmd=(
  node   'node --version'
  go     'go version'
  python 'python3 --version'
  java   'java -fullversion'
  php    'php --version'
  ruby   'ruby --version'
)
# Extended regex; the first group is the version.
typeset -gA _lv_pat=(
  node   'v([0-9][^[:space:]]*)'
  go     'go([0-9][0-9.]*)'
  python 'Python ([0-9][^[:space:]]*)'
  java   '"([0-9][^"+-]*)'
  php    'PHP ([0-9][0-9.]*)'
  ruby   'ruby ([0-9][0-9.]*)'
)
# background foreground icon; colors match the stock p10k *_version segments.
typeset -gA _lv_style=(
  node   '2 7 NODE_ICON'
  go     '2 255 GO_ICON'
  python '4 0 PYTHON_ICON'
  java   '7 1 JAVA_ICON'
  php    '5 0 PHP_ICON'
  ruby   '1 0 RUBY_ICON'
)

typeset -ga _lv_active          # languages with a project marker at/above $PWD
typeset -gA _lv_ver             # "<lang> <binary>:<mtime>" -> version ('' = unparseable)
typeset -gA _lv_text            # lang -> version shown now; read at prompt render time
typeset -gA _lv_inflight _lv_fd_key _lv_fd_lang _lv_fd_out
typeset -g  _lv_file=${XDG_CACHE_HOME:-$HOME/.cache}/zsh/langver.zsh
[[ -r $_lv_file ]] && source $_lv_file

function _lv_scan {
  emulate -L zsh
  _lv_active=()
  local lang d m
  for lang in $_lv_order; do
    d=$PWD
    while [[ $d != / && $d != $HOME ]]; do
      for m in ${=_lv_markers[$lang]}; do
        if [[ -e $d/$m ]]; then
          _lv_active+=$lang
          continue 3
        fi
      done
      d=${d:h}
    done
  done
}

function _lv_save {
  emulate -L zsh
  local -A mine=("${(@kv)_lv_ver}")
  [[ -r $_lv_file ]] && source $_lv_file   # merge entries other shells added
  _lv_ver+=("${(@kv)mine}")
  local tmp=$_lv_file.$$
  print -r -- "typeset -gA _lv_ver=( ${(@qkv)_lv_ver} )" >| $tmp && mv -f -- $tmp $_lv_file
}

function _lv_fetch {  # lang key
  (( $+_lv_inflight[$2] )) && return
  local fd
  exec {fd}< <(${=_lv_cmd[$1]} </dev/null 2>&1)
  _lv_inflight[$2]=1 _lv_fd_key[$fd]=$2 _lv_fd_lang[$fd]=$1 _lv_fd_out[$fd]=
  zle -F -w $fd _lv_done
}

function _lv_done {  # fd (zle -F widget); called whenever the fd is readable
  emulate -L zsh
  local fd=$1 chunk k
  local -i rc
  # Take only what's available so a slow tool can never stall typing;
  # finish on EOF (5) or error; 4 = nothing available yet, keep watching.
  while true; do
    sysread -i $fd -s 4096 -t 0 chunk
    rc=$?
    (( rc == 0 )) || break
    _lv_fd_out[$fd]+=$chunk
  done
  (( rc == 4 )) && return 0
  local lang=$_lv_fd_lang[$fd] key=$_lv_fd_key[$fd] out=$_lv_fd_out[$fd]
  zle -F $fd
  exec {fd}<&-
  unset "_lv_fd_key[$fd]" "_lv_fd_lang[$fd]" "_lv_fd_out[$fd]" "_lv_inflight[$key]"
  local ver=
  [[ $out =~ $_lv_pat[$lang] ]] && ver=$match[1]
  # Drop entries for older builds of the same binary.
  for k in ${(k)_lv_ver}; do
    [[ $k == "${key%:*}:"* ]] && unset "_lv_ver[$k]"
  done
  _lv_ver[$key]=$ver
  _lv_save
  if [[ -n $ver && $_lv_text[$lang] != $ver ]]; then
    _lv_text[$lang]=$ver
    zle reset-prompt
  fi
}
zle -N _lv_done

function prompt_langver {
  local lang bin key
  local -a mtime style
  for lang in $_lv_active; do
    bin=$commands[${_lv_cmd[$lang]%% *}]
    [[ -n $bin ]] || continue
    bin=${bin:A}
    zstat -A mtime +mtime -- $bin 2>/dev/null || continue
    key="$lang $bin:$mtime[1]"
    if (( $+_lv_ver[$key] )); then
      _lv_text[$lang]=$_lv_ver[$key]
    else
      _lv_text[$lang]=
      _lv_fetch $lang $key
    fi
    style=(${=_lv_style[$lang]})
    p10k segment -s ${(U)lang} -b $style[1] -f $style[2] -r -i $style[3] \
      -c "\${_lv_text[$lang]}" -e -t "\${_lv_text[$lang]//\%/%%}"
  done
}

autoload -Uz add-zsh-hook
add-zsh-hook chpwd _lv_scan
_lv_scan
