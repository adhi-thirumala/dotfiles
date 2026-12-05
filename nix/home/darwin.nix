{ config, lib, ... }:

{
  home.homeDirectory = "/Users/adhi";

  home.sessionPath = [
    "$HOME/Library/Application Support/JetBrains/Toolbox/scripts"
  ];

  programs.zsh.profileExtra = ''
    # /etc/zprofile runs path_helper, which moves the system dirs in front of
    # Nix's; put the user and Nix dirs back first (typeset -U drops repeats).
    path=(
      ${lib.concatStringsSep " " (map (p: ''"${p}"'') config.home.sessionPath)}
      ${config.home.profileDirectory}/bin
      /nix/var/nix/profiles/default/bin
      $path
    )
    typeset -U path

    export MAKEFLAGS="--jobs=$(sysctl -n hw.ncpu)"
  '';

  adhi.zsh.platformInit = ''
    source $ZCFG/darwin.zsh
  '';
}
