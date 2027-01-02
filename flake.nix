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
    # The fleet's shared plugin code, which plugins/torrent-ops carries as vendored copies: a
    # plugin installs as its own subtree and cannot import a sibling. Unpinned, like nix-apify's
    # copy of this input: checks.plugin-lib-parity holds the copies byte-identical to the locked rev.
    plugin-lib = {
      url = "github:kattakath/plugin-lib";
      inputs.repo-kit.follows = "repo-kit";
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
          { pkgs, system, ... }:
          let
            marketplace = pkgs.callPackage ./packages/marketplace.nix { };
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
            torrentOps = import ./checks/torrent-ops.nix {
              inherit lib pkgs marketplace;
              pluginLib = inputs.plugin-lib.packages.${system}.default;
              inherit (evalChecks) onHome;
            };
          in
          {
            # The lego's Claude Code marketplace (torrent-ops), which a consumer registers as the
            # `nix-torrent` marketplace source (the name .claude-plugin/marketplace.json declares).
            packages.marketplace = marketplace;

            repoKit = {
              devPackages = [ pkgs.git ];
              requiredBins = [ "git" ];
            };

            checks = {
              # The scripts' own tests, as nix-config ran them before the lift.
              torrent-policy-render = py "torrent-policy-render" "${./packages/torrent-policy-render-test.py} ${./packages/torrent-policy-render.py}";
              torrent-library-setup = py "torrent-library-setup" "${./packages/torrent-library-setup-test.py} ${./packages/torrent-library-setup.py} ${./packages/torrent-stack-check.py}";
              # The policy agent's heartbeat: runitor gets the ping key, the job never does.
              torrent-policy-heartbeat-env = import ./checks/heartbeat.nix { inherit lib pkgs; };
              # The torrent-ops plugin (checks/torrent-ops.nix says what each one holds).
              torrent-ops-cases = torrentOps.cases;
              torrent-ops-on-path = torrentOps.on-path;
              inherit (torrentOps) plugin-lib-parity;
            }
            # plugin-lib's shared marketplace checks: agent-description size, requires-fleet,
            # hook matcher names (plugin-shape), and every declared dependency met in-tree at a
            # version its range accepts (plugin-deps; torrent-ops declares none today).
            // inputs.plugin-lib.lib.pluginChecks {
              inherit pkgs;
              root = marketplace;
            }
            # The roles are launchd agents: macOS only. Their assertions run at evaluation, so
            # CI's all-systems evaluation covers them on linux runners.
            // lib.optionalAttrs pkgs.stdenv.hostPlatform.isDarwin {
              torrent-module = evalChecks.module;
              torrent-off-switch = evalChecks.offSwitch;
              # The client role's seed only exists on darwin.
              torrent-ops-schema-parity = torrentOps.schema-parity;
            };
          };
      }
    );
}
