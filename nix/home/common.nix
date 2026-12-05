{ pkgs, ... }:

{
  imports = [
    ./zsh.nix
    ./kitty.nix
    ./packages.nix
  ];

  home.username = "adhi";
  home.stateVersion = "24.11";

  xdg.enable = true;
  programs.home-manager.enable = true;
}
