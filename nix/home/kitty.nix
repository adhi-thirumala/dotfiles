{
  config,
  lib,
  pkgs,
  ...
}:

let
  # Fonts kitty needs: the face itself, Nerd Font symbols, emoji, CJK fallback.
  kittyFonts = with pkgs; [
    googlesans-code
    nerd-fonts.symbols-only
    noto-fonts-color-emoji
    noto-fonts-cjk-sans
    dejavu_fonts
  ];

  # A fontconfig that sees only those fonts, with Nix's rendering rules but
  # no user/system font dirs or user config (50-user, 51-local): a big font
  # collection there adds seconds to every fresh kitty start.
  trimmedFontsConf = pkgs.runCommand "kitty-fonts.conf" { } ''
    {
      echo '<?xml version="1.0"?>'
      echo '<!DOCTYPE fontconfig SYSTEM "urn:fontconfig:fonts.dtd">'
      echo '<fontconfig>'
      for f in ${pkgs.fontconfig.out}/etc/fonts/conf.d/*.conf; do
        case ''${f##*/} in 50-user.conf|51-local.conf) continue ;; esac
        echo "  <include>$f</include>"
      done
      for d in ${lib.concatMapStringsSep " " (p: "${p}/share/fonts") kittyFonts}; do
        echo "  <dir>$d</dir>"
      done
      echo '  <cachedir prefix="xdg">fontconfig</cachedir>'
      echo '</fontconfig>'
    } > $out
  '';

  # Linux launcher: trimmed fontconfig, and Nix's kitty only once the host
  # exposes GPU drivers to Nix programs (/run/opengl-driver, created by the
  # one-time `sudo non-nixos-gpu-setup` that home-manager switch prints).
  # Until then fall back to the distro's kitty so the terminal keeps working.
  wrappedKitty = pkgs.symlinkJoin {
    name = "kitty-linux-launcher";
    paths = [ pkgs.kitty ];
    postBuild = ''
      rm $out/bin/kitty
      cat > $out/bin/kitty <<'EOF'
      #!${pkgs.runtimeShell}
      export FONTCONFIG_FILE=${trimmedFontsConf}
      if [ ! -e /run/opengl-driver ] && [ -x /usr/bin/kitty ]; then
        exec /usr/bin/kitty "$@"
      fi
      exec ${pkgs.kitty}/bin/kitty "$@"
      EOF
      chmod +x $out/bin/kitty
    '';
  };
in
{
  options.adhi.kitty.linuxLauncher = lib.mkOption {
    type = lib.types.bool;
    default = false;
    description = "Use the Linux kitty launcher (trimmed fontconfig, host-kitty fallback).";
  };

  config = {
    home.packages = kittyFonts;

    programs.kitty = {
      enable = true;
      package = if config.adhi.kitty.linuxLauncher then wrappedKitty else pkgs.kitty;
      # kitty injects its zsh integration itself (it hands ZDOTDIR back to
      # ~/.zshenv); HM's no-rc mode would add sourcing lines to .zshrc.
      shellIntegration.mode = null;
      # kitty.conf has `env FONTCONFIG_FILE`, so programs started in kitty
      # don't inherit the trimmed fontconfig.
      extraConfig = builtins.readFile ../../kitty/kitty.conf;
    };

    xdg.configFile."kitty/current-theme.conf".source = ../../kitty/current-theme.conf;
  };
}
