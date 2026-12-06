{
  description = "adhi's shell + terminal setup (Home Manager, Linux and macOS)";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";
    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    { nixpkgs, home-manager, ... }:
    let
      mkHome =
        system: modules:
        home-manager.lib.homeManagerConfiguration {
          pkgs = import nixpkgs {
            inherit system;
            config.allowUnfreePredicate = pkg: builtins.elem (nixpkgs.lib.getName pkg) [ "terraform" ];
          };
          modules = [ ./nix/home/common.nix ] ++ modules;
        };
    in
    {
      # nix run home-manager -- switch --flake ~/dotfiles#adhi@linux   (any distro, x86_64)
      # nix run home-manager -- switch --flake ~/dotfiles#adhi@mac     (Apple silicon)
      homeConfigurations = {
        "adhi@linux" = mkHome "x86_64-linux" [ ./nix/home/linux.nix ];
        "adhi@mac" = mkHome "aarch64-darwin" [ ./nix/home/darwin.nix ];
        "adhi@adhiframework13" = mkHome "x86_64-linux" [ ./nix/home/linux.nix ];
      };
    };
}
