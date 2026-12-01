{
  description = "Markdown article linting for boxfish-jp/docs";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

  outputs =
    { self, nixpkgs }:
    let
      systems = [
        "x86_64-linux"
        "aarch64-linux"
        "x86_64-darwin"
        "aarch64-darwin"
      ];
      forAllSystems =
        f:
        nixpkgs.lib.genAttrs systems (
          system: f nixpkgs.legacyPackages.${system}
        );
    in
    {
      devShells = forAllSystems (pkgs: {
        default = pkgs.mkShell {
          packages = [
            pkgs.nodejs_22
            pkgs.pnpm_10
          ];
          shellHook = ''
            # nixpkgs の pnpm を使い、package.json の pin を取得させない
            export npm_config_manage_package_manager_versions=false
          '';
        };
      });

      packages = forAllSystems (
        pkgs:
        let
          pname = "docs-textlint";
          version = (builtins.fromJSON (builtins.readFile ./package.json)).version;
          src = pkgs.lib.fileset.toSource {
            root = ./.;
            fileset = pkgs.lib.fileset.unions [
              ./package.json
              ./pnpm-lock.yaml
              ./.textlintrc.json
            ];
          };

          textlint = pkgs.stdenv.mkDerivation {
            inherit pname version src;
            nativeBuildInputs = [
              pkgs.pnpm_10
              pkgs.pnpmConfigHook
            ];
            pnpmDeps = pkgs.fetchPnpmDeps {
              inherit pname version src;
              pnpm = pkgs.pnpm_10;
              fetcherVersion = 5;
              hash = "sha256-drSM2Ca5ErWq0OK13gQSgbj8le7tao7jUTCJ2nVAUJ0=";
            };
            dontBuild = true;
            installPhase = ''
              mkdir -p "$out/lib"
              cp -r node_modules "$out/lib/node_modules"
              cp .textlintrc.json "$out/lib/.textlintrc.json"
            '';
          };
        in
        {
          inherit textlint;

          lint = pkgs.writeShellApplication {
            name = "docs-lint";
            runtimeInputs = [ pkgs.nodejs_22 ];
            text = ''
              if [ "$#" -gt 0 ]; then
                targets=("$@")
              else
                targets=("${self}/**/*.md")
              fi
              exec node "${textlint}/lib/node_modules/textlint/bin/textlint.js" \
                -c "${textlint}/lib/.textlintrc.json" \
                -- "''${targets[@]}"
            '';
          };
        }
      );
    };
}
