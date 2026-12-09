{
  description = "Murmure — private on-device dictation (voiced daemon + zero-GTK LeanUI.Kit murmure-settings)";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    lean-ui = {
      url = "github:Th0rgal/lean-ui/a51a8b7bc635ab4f5a3a163dbc6cf30b7d50c7fa";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = { self, nixpkgs, lean-ui }:
    let
      systems = [ "x86_64-linux" "aarch64-linux" ];
      forAllSystems = f: nixpkgs.lib.genAttrs systems (system: f nixpkgs.legacyPackages.${system});
    in {
      packages = forAllSystems (pkgs:
        let
          murmure-settings = pkgs.callPackage ./nix/package.nix {
            lean-ui-src = lean-ui;
          };
        in {
          inherit murmure-settings;
          default = murmure-settings;
        });
    };
}
