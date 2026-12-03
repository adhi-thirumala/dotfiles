# zsh reads only this file from $HOME; everything else lives in ~/.config/zsh.
export ZDOTDIR=${XDG_CONFIG_HOME:-$HOME/.config}/zsh
[[ -o interactive && -r $ZDOTDIR/startup-trace.zsh ]] && source $ZDOTDIR/startup-trace.zsh  # TEMP startup trace
. "$HOME/.cargo/env"
export GTK_THEME=Adwaita:dark
export GTK2_RC_FILES="/usr/share/themes/Adwaita-Dark/gtk-2.0/gtkrc"
export PATH=$PATH:/home/adhi/.config/scripts
export PATH=$PATH:/home/adhi/.local/share/gem/ruby/3.4.0/bin
