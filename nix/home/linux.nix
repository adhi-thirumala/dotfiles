{ config, ... }:

{
  home.homeDirectory = "/home/adhi";

  # Non-NixOS distro integration: XDG_DATA_DIRS, terminfo, and GPU drivers for
  # Nix-built GUI apps (kitty). The first `home-manager switch` prints a
  # one-time `sudo .../non-nixos-gpu-setup` command if the host isn't set up.
  targets.genericLinux.enable = true;

  xdg.systemDirs.data = [
    "/var/lib/flatpak/exports/share",
    "${config.xdg.dataHome}/flatpak/exports/share",
  ];

  # Make the fonts installed here visible to the distro's apps too.
  fonts.fontconfig.enable = true;

  adhi.kitty.linuxLauncher = true;

  home.sessionVariables = {
    GTK_THEME = "Adwaita:dark";
    GTK2_RC_FILES = "/usr/share/themes/Adwaita-Dark/gtk-2.0/gtkrc";
    _JAVA_AWT_WM_NONREPARENTING = "1"; # Java GUIs under niri (Wayland)
  };

  home.sessionPath = [
    "${config.xdg.configHome}/scripts"
    "${config.xdg.configHome}/private-scripts"
    "${config.xdg.dataHome}/JetBrains/Toolbox/scripts"
    "${config.xdg.dataHome}/gem/ruby/3.4.0/bin"
    "$HOME/cerebras/cs_sdk"
  ];


  adhi.zsh.platformInit = ''
    source $ZCFG/linux.zsh
  '';
}
