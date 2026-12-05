# Linux-only interactive bits (sourced by nix/home/linux.nix).

function clipcopy { wl-copy "$@" }

# CPU count without forking nproc.
() { local -a cpus=(/sys/devices/system/cpu/cpu<->(N/)); export MAKEFLAGS="--jobs=${#cpus}" }

alias ns=niri-session
alias iwc="iwctl station wlan0 connect"
alias iwd="iwctl station wlan0 disconnect"
alias iwdc="iwctl station wlan0 disconnect"
alias iws="iwctl station wlan0 scan on"
alias iwg="iwctl station wlan0 get-networks"
