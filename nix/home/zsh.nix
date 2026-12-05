{
  config,
  lib,
  pkgs,
  ...
}:

let
  # Byte-compile every zsh script in a tree (what `make zwc` does for p10k).
  # zsh uses file.zwc when it is not older than file; in the store both have
  # mtime 1, so it is used as long as the running zsh has the same version as
  # pkgs.zsh (otherwise zsh silently falls back to the source).
  compileZsh =
    name: src:
    pkgs.runCommand name { nativeBuildInputs = [ pkgs.zsh ]; } ''
      cp -rL ${src} $out
      chmod -R u+w $out
      find $out -type f \( -name '*.zsh' -o -name '*.zsh-theme' \) -print0 |
        while IFS= read -r -d "" f; do
          zsh -fc 'emulate zsh -o no_aliases && zcompile -R -- "$1"' _ "$f"
        done
    '';

  # Output of `<tool> init/hook zsh`, generated at build time so startup never
  # forks these tools. Rebuilt whenever a tool's package changes.
  generated = pkgs.runCommand "zsh-generated-init" { } ''
    mkdir $out
    # dircolors only prints when $TERM matches its database.
    TERM=xterm-256color ${pkgs.coreutils}/bin/dircolors -b > $out/dircolors.zsh
    ${config.programs.direnv.package}/bin/direnv hook zsh > $out/direnv-hook.zsh
    ${pkgs.zoxide}/bin/zoxide init zsh > $out/zoxide.zsh
  '';

  # The repo's zsh/ directory plus the generated files, compiled.
  zcfg = compileZsh "zsh-config" (
    pkgs.symlinkJoin {
      name = "zsh-config-src";
      paths = [
        ../../zsh
        generated
      ];
    }
  );

  p10k = compileZsh "powerlevel10k-compiled" "${pkgs.zsh-powerlevel10k}/share/zsh-powerlevel10k";
  zshHighlighting = compileZsh "zsh-syntax-highlighting-compiled" "${pkgs.zsh-syntax-highlighting}/share/zsh-syntax-highlighting";

  # Untracked files with secrets or machine-local settings. Plain strings, not
  # Nix paths, so they are read at shell startup and never copied to the store.
  localFiles = [
    "$HOME/.ai.env"
    "$HOME/.gemini_api.zsh"
    "$ZDOTDIR/local.zsh"
  ];
in
{
  options.adhi.zsh.platformInit = lib.mkOption {
    type = lib.types.lines;
    default = "";
    description = "Platform-specific .zshrc lines, run after the shared config.";
  };

  config = {
    home.sessionVariables.EDITOR = "nvim";
    home.sessionPath = [
      "$HOME/.local/bin"
      "$HOME/.cargo/bin" # `cargo install` binaries (toolchains come from rustup)
      "$HOME/.bun/bin" # `bun install -g` binaries
    ];

    # direnv itself + nix-direnv's direnvrc; the zsh hook is sourced from the
    # build-time file above (enableZshIntegration would eval `direnv hook zsh`
    # on every startup).
    programs.direnv = {
      enable = true;
      nix-direnv.enable = true;
      enableZshIntegration = false;
    };

    programs.zsh = {
      enable = true;
      dotDir = "${config.xdg.configHome}/zsh";
      # compinit is gated in base.zsh (HM's default reruns it on every start).
      enableCompletion = false;

      history = {
        path = "${config.home.homeDirectory}/.zsh_history";
        size = 50000;
        save = 10000;
        extended = true;
        expireDuplicatesFirst = true;
        ignoreDups = true;
        ignoreSpace = true;
        share = true;
      };

      shellAliases = {
        ls = "eza --color=always --group-directories-first";
        lg = "lazygit";
        oc = "opencode";
        help = "gh copilot suggest";
        cac = "cloudflared access curl";
        p1 = "ping 1.1.1.1";
        c = "cargo";
        cb = "cargo build";
        cr = "cargo run";
        ct = "cargo test";
        cbr = "cargo build --release";
        ctr = "cargo test --release";
        crr = "cargo run --release";
        cch = "cargo check";
      };

      initContent = lib.mkMerge [
        # p10k instant prompt: must stay first; nothing above may read input.
        (lib.mkOrder 100 ''
          if [[ -r "''${XDG_CACHE_HOME:-$HOME/.cache}/p10k-instant-prompt-''${(%):-%n}.zsh" ]]; then
            source "''${XDG_CACHE_HOME:-$HOME/.cache}/p10k-instant-prompt-''${(%):-%n}.zsh"
          fi
        '')

        (lib.mkOrder 1000 ''
          typeset -g ZCFG=${zcfg}
          fpath=($ZCFG/completions $fpath)

          source $ZCFG/dircolors.zsh
          source $ZCFG/base.zsh
          source $ZCFG/git.zsh

          source ${p10k}/powerlevel10k.zsh-theme
          source $ZCFG/p10k.zsh
          # The sourced config is read-only; `p10k configure` writes here
          # instead (copy the result to zsh/p10k.zsh in the dotfiles repo).
          typeset -g POWERLEVEL9K_CONFIG_FILE=$ZDOTDIR/.p10k.zsh
          source $ZCFG/p10k-langver.zsh
          source $ZCFG/p10k-cloud.zsh

          export GPG_TTY=$TTY
          [[ -n $KITTY_WINDOW_ID ]] && alias ssh='kitty +kitten ssh'
        '')

        (lib.mkOrder 1050 config.adhi.zsh.platformInit)

        (lib.mkOrder 1150 ''
          source $ZCFG/zoxide.zsh
          source $ZCFG/direnv-hook.zsh
          [[ ! -r $HOME/.opam/opam-init/init.zsh ]] || source $HOME/.opam/opam-init/init.zsh >/dev/null 2>&1
          # Skip the opam/direnv forks on prompts where they can't change anything.
          source $ZCFG/prompt-hooks.zsh

          for _f in ${lib.concatStringsSep " " (map (f: ''"${f}"'') localFiles)}; do
            [[ -r $_f ]] && source $_f
          done
          unset _f
        '')

        # Highlighting last, after all widgets exist; then defer it off the
        # keystroke path.
        (lib.mkOrder 1250 ''
          source ${zshHighlighting}/zsh-syntax-highlighting.zsh
          source $ZCFG/zsh-hl-defer.zsh
        '')
      ];
    };
  };
}
