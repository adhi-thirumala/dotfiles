{
  config,
  lib,
  pkgs,
  ...
}:

{
  options.adhi.toolchains.enable = lib.mkOption {
    type = lib.types.bool;
    default = true;
    description = ''
      Install language toolchains and cloud CLIs from Nix. On a distro that
      already provides them, these shadow the distro's copies (the Nix profile
      comes first on PATH); turn off to keep the distro's.
    '';
  };

  config.home.packages =
    with pkgs;
    [
      # What the shell config itself calls.
      eza
      zoxide
      git
      neovim # $EDITOR
      lazygit
      gh
      jq
      ripgrep
      fd
      bat
    ]
    ++ lib.optionals config.adhi.toolchains.enable [
      rustup
      opam
      nodejs
      bun
      go
      uv
      typst
      opencode

      awscli2
      google-cloud-sdk
      cloudflared
      terraform
    ];
}
