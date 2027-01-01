{
  description = "qBittorrent + *arr media stack and torrent-ops as a lego";

  inputs = {
    repo-kit.url = "github:ismailkattakath/repo-kit";
    # One nixpkgs and one flake-parts for the whole fleet: follow the kit's.
    nixpkgs.follows = "repo-kit/nixpkgs";
    flake-parts.follows = "repo-kit/flake-parts";
    # Only the checks use these: a throwaway home-manager config, and a TRaSH guides tree for
    # its fixture (a consumer sets services.torrent.server.library.trashGuides to its own pin).
    home-manager.url = "github:nix-community/home-manager";
    home-manager.inputs.nixpkgs.follows = "nixpkgs";
    trash-guides = {
      url = "github:TRaSH-Guides/Guides";
      flake = false;
    };
  };

  outputs =
    inputs@{
      flake-parts,
      repo-kit,
      home-manager,
      trash-guides,
      ...
    }:
    flake-parts.lib.mkFlake { inherit inputs; } (
      { lib, ... }:
      {
        imports = [ repo-kit.flakeModules.default ];

        # The two roles, home-manager modules, each a PLAIN PATH: a flake-parts
        # `flake.modules.*` deferredModule reorders definitions and changes the consumer's
        # system derivation (measured in nix-config). They use the consumer's pkgs; this
        # flake's nixpkgs only builds the checks.
        # - server: qbittorrent-nox, Prowlarr, the library apps and the policy agent
        #   (services.torrent.server), macOS launchd agents.
        # - client: the torrent-ops CLI on PATH and its seeded config (services.torrent.client).
        flake.homeModules.server = ./modules/home/server.nix;
        flake.homeModules.client = ./modules/home/client.nix;

        repoKit = {
          name = "nix-torrent";
          license = {
            spdx = "MIT";
            year = "2027";
            holder = "Ismail Kattakath";
          };
          # .github/dependabot.yml is on by default; add ecosystems or directories through
          # repoKit.dependabot's other options BEFORE `nix run .#write-files`.
          gitignore.enable = true;
          # .claude/settings.json with the fleet's attribution block; add keys via claude.settings.
          claude.enable = true;
          # The repo-shape check: CLAUDE.md, the attribution block, LICENSE, the shared CI jobs
          # in .github/workflows, and kattakath/.github pins no more than one release behind.
          shape.enable = true;
          # The thin callers stay as `init` copied them: permissions, triggers, guards and secrets
          # match repo-kit's template; pins, comments and per-repo inputs may differ.
          shape.callers = [
            "arm-dependabot.yml"
            "status-labels.yml"
            "update-flake-lock.yml"
          ];
        };

        perSystem =
          { pkgs, ... }:
          let
            py =
              name: args:
              pkgs.runCommand name { nativeBuildInputs = [ pkgs.python3 ]; } ''
                python3 -I ${args} > "$out" || { cat "$out"; exit 1; }
                cat "$out"
              '';
            evalChecks = import ./checks/module-evaluations.nix {
              inherit
                lib
                pkgs
                home-manager
                trash-guides
                ;
              server = ./modules/home/server.nix;
              client = ./modules/home/client.nix;
            };
          in
          {
            repoKit = {
              devPackages = [ pkgs.git ];
              requiredBins = [ "git" ];
            };

            checks = {
              # The scripts' own tests, as nix-config ran them before the lift.
              torrent-policy-render = py "torrent-policy-render" "${./packages/torrent-policy-render-test.py} ${./packages/torrent-policy-render.py}";
              torrent-library-setup = py "torrent-library-setup" "${./packages/torrent-library-setup-test.py} ${./packages/torrent-library-setup.py} ${./packages/torrent-stack-check.py}";
            }
            # The roles are launchd agents: macOS only. Their assertions run at evaluation, so
            # CI's all-systems evaluation covers them on linux runners.
            // lib.optionalAttrs pkgs.stdenv.hostPlatform.isDarwin {
              torrent-module = evalChecks.module;
              torrent-off-switch = evalChecks.offSwitch;
            };
          };
      }
    );
}
