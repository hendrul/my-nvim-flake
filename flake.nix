{
  description = "Run LazyVim with a separate Neovim profile for each lazy-lock.json";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";
    # The Intel Mac package set is separate from current nixpkgs.
    nixpkgsIntel.url = "github:NixOS/nixpkgs/nixpkgs-26.05-darwin";
    nvimConfig = {
      url = "github:hendrul/lazyvim-config/hendrul-main-lockfiles";
      flake = false;
    };
  };

  outputs =
    { nixpkgs, nixpkgsIntel, nvimConfig, ... }:
    let
      forSystems = nixpkgs.lib.genAttrs [
        "aarch64-darwin"
        "x86_64-darwin"
        "aarch64-linux"
        "x86_64-linux"
      ];

      lock = "${nvimConfig}/lazy-lock.json";
      profile =
        if builtins.pathExists lock then
          "nvim-${builtins.hashFile "sha256" lock}"
        else
          "nvim-src-${builtins.hashString "sha256" (toString nvimConfig.outPath)}";
    in
    {
      packages = forSystems (
        system:
        let
          source = if system == "x86_64-darwin" then nixpkgsIntel else nixpkgs;
          pkgs = source.legacyPackages.${system};
        in
        {
          default = pkgs.writeShellApplication {
            name = "nvim";
            runtimeInputs = with pkgs; [ coreutils diffutils gitMinimal jq ripgrep fd tree-sitter ];
            text = ''
              config="${nvimConfig}"
              editor="${pkgs.neovim-unwrapped}/bin/nvim"
              export NVIM_APPNAME="${profile}"
              ${builtins.readFile ./launch.sh}
            '';
          };
        }
      );
    };
}
