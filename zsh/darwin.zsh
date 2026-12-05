# macOS-only interactive bits (sourced by nix/home/darwin.nix).
# MAKEFLAGS is set once per login in .zprofile (needs a sysctl fork).

function clipcopy { pbcopy "$@" }
