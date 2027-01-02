# Evaluation checks over a throwaway macOS home-manager config: the two roles evaluate with a
# fixture of every option that has no default, and the off switches remove all of it.
#
# `server`, `client` and `home-manager` are ARGUMENTS (flake.nix passes them), so a leaf never
# reaches upward. Each check's assertions run at EVALUATION, so CI's
# `nix flake check --all-systems --no-build` exercises them on linux runners too.
{
  lib,
  pkgs,
  home-manager,
  server,
  client,
  trash-guides,
}:
let
  # A fixture home. home.homeDirectory must be absolute; one binding keeps the literal single.
  homeDir = "/Users/tester";
  fixture = {
    home.username = "tester";
    home.homeDirectory = homeDir;
    home.stateVersion = "24.05";
    services.torrent.server = {
      pingKeyWrapper = "/fixture/bin/secret exec PING_KEY=fixture-ping-key --";
      lane = {
        port = 1080;
        kind = "socks5-udp";
      };
      library.trashGuides = "${trash-guides}";
    };
    # services.torrent.client.pluginDir stays at its default, this lego's own plugin tree.
  };
  # The server role asserts the app versions torrent-leak-proof measured, and this flake's
  # nixpkgs can run ahead of the consumer's. These checks prove the module's wiring, not the leak
  # proof, so the fixture pins those versions as evaluation-only stand-ins (nothing here builds
  # them). The real guard still fires in the consumer, against the consumer's own nixpkgs.
  measured = pkgs.extend (
    _: prev: {
      jackett = prev.jackett.overrideAttrs (_: {
        version = "0.25.143";
        __intentionallyOverridingVersion = true;
      });
    }
  );
  hmWith =
    extra:
    (home-manager.lib.homeManagerConfiguration {
      pkgs = measured;
      modules = [
        server
        client
        fixture
        extra
      ];
    }).config;

  agentNames = [
    "qbittorrent-nox"
    "torrent-policy"
    "prowlarr"
    "radarr"
    "sonarr"
    "jackett"
  ];
  pkgPrefixes = [
    "qbittorrent"
    "torrent-"
    "recyclarr"
  ];
  pick = h: {
    agents = lib.filter (n: lib.elem n agentNames) (lib.attrNames h.launchd.agents);
    packages = lib.filter (n: lib.any (p: lib.hasPrefix p n) pkgPrefixes) (
      map (p: p.pname or p.name or "") h.home.packages
    );
    configs = lib.filter (n: lib.hasPrefix "torrent-ops/" n || lib.hasInfix "recyclarr" n) (
      lib.attrNames h.xdg.configFile
    );
  };
  # library.enable stays ON in every fixture: the server's own switch must gate the library too.
  roles = r: {
    services.torrent.server.enable = r.server;
    services.torrent.server.library.enable = true;
    services.torrent.client.enable = r.client;
  };
  onHome = hmWith (roles {
    server = true;
    client = true;
  });
  on = pick onHome;
  off = pick (
    hmWith (roles {
      server = false;
      client = false;
    })
  );
  clientOnly = pick (
    hmWith (roles {
      server = false;
      client = true;
    })
  );
  total = s: lib.length (s.agents ++ s.packages ++ s.configs);
in
{
  # Both roles on, as a home-manager config: checks/torrent-ops.nix reads the client's seed from it.
  inherit onHome;

  # Both roles on: every agent, and each role's own contribution, so the off switch cannot pass
  # vacuously and neither role can go missing behind the other.
  module =
    assert lib.assertMsg (
      lib.sort lib.lessThan on.agents == lib.sort lib.lessThan agentNames
      && lib.elem "torrent-ops" on.packages
      && lib.elem "torrent-ops/config.json" on.configs
      && lib.any (lib.hasInfix "recyclarr") on.configs
    ) "torrent-module: the ON fixture lacks a role's contribution: ${builtins.toJSON on}";
    pkgs.runCommand "torrent-module" { } ''
      echo 'torrent on: ${toString (lib.length on.agents)} agents, ${toString (lib.length on.packages)} packages, ${toString (lib.length on.configs)} configs' > $out
    '';

  offSwitch =
    assert lib.assertMsg (
      total off == 0
    ) "torrent-off-switch: both roles off still contribute ${builtins.toJSON off}";
    assert lib.assertMsg
      (
        clientOnly.agents == [ ]
        && clientOnly.packages == [ "torrent-ops" ]
        && clientOnly.configs == [ "torrent-ops/config.json" ]
      )
      "torrent-off-switch: the client role alone should give only the CLI and its config: ${builtins.toJSON clientOnly}";
    pkgs.runCommand "torrent-off-switch" { } ''
      echo 'torrent off: 0 agents, 0 packages, 0 seeded configs; the client alone gives its CLI and config' > $out
    '';
}
