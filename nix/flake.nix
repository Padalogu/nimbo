{
  description = "Nimbo — Motor declarativo en Rust (0 crates externos) y Wayland Desktop Shell (Quickshell + Hyprland Lua)";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
  };

  outputs =
    { self, nixpkgs }:
    let
      inherit (nixpkgs) lib;
      supportedSystems = [
        "x86_64-linux"
        "aarch64-linux"
      ];
      forAllSystems = lib.genAttrs supportedSystems;

      cargoMeta = builtins.fromTOML (builtins.readFile ../Cargo.toml);

      mkNimbo =
        pkgs:
        pkgs.rustPlatform.buildRustPackage {
          pname = cargoMeta.package.name;
          version = cargoMeta.package.version;
          src = pkgs.lib.cleanSource ../.;
          cargoLock = {
            lockFile = ../Cargo.lock;
          };
          meta = with pkgs.lib; {
            description = cargoMeta.package.description;
            license = licenses.mit;
            platforms = platforms.linux;
            mainProgram = "nimbo";
          };
        };
    in
    {
      packages = forAllSystems (
        system:
        let
          pkgs = nixpkgs.legacyPackages.${system};
          nimboPkg = mkNimbo pkgs;
        in
        {
          nimbo = nimboPkg;
          default = nimboPkg;
        }
      );

      overlays.default = final: _prev: {
        nimbo = mkNimbo final;
      };

      homeManagerModules = {
        nimbo = import ./hm-module.nix;
        default = self.homeManagerModules.nimbo;
      };
    };
}
