# The torrent-ops plugin's checks, moved here with the plugin (lego-flakes P2 T8):
# - cases: the plugin's own suites (tests/run.sh), as skills' validate.yml ran them.
# - plugin-lib-parity: the files it vendors from kattakath/plugin-lib equal the locked rev.
# - on-path: the client role puts the CLI wrapper on PATH, and the wrapper runs the plugin.
# - schema-parity: the client role's seeded config.json holds only real schema leaves.
# The schema is read from a PATH LITERAL (builtins.readFile ./…), never from a string into a
# copied tree: that would be import from derivation under `--no-build`.
{
  lib,
  pkgs,
  marketplace,
  pluginLib,
  onHome,
}:
let
  plugin = "${marketplace}/plugins/torrent-ops";
  # The files plugins/torrent-ops carries from kattakath/plugin-lib, at the same relative path
  # (settings-doc.js requires ../lib/config.js, so the layout is part of the interface).
  pluginLibVendored = [
    "lib/config.js"
    "scripts/shell-split.js"
    "scripts/settings-doc.js"
  ];
  wrapperFor = src: pkgs.callPackage ../packages/torrent-ops.nix { inherit src; };
in
{
  # GOES RED WHEN: any suite fails (node:test, the launcher's Node check, the README settings
  # table, the guard's golden cases). The stub servers bind loopback.
  cases =
    pkgs.runCommand "torrent-ops-cases"
      {
        nativeBuildInputs = [
          pkgs.nodejs_22
          pkgs.bash
          pkgs.coreutils
          pkgs.gnused
        ];
        __darwinAllowLocalNetworking = true;
      }
      ''
        cp -R ${plugin} plugin
        chmod -R u+w plugin
        patchShebangs plugin/tests >/dev/null
        bash plugin/tests/run.sh > log 2>&1 || { cat log; exit 1; }
        cat log
        cp log "$out"
      '';

  # GOES RED WHEN: a vendored file differs from plugin-lib's at the locked rev (every drift is
  # listed), or a copy with one byte appended passes. To change one: land it in plugin-lib,
  # `nix flake update plugin-lib`, copy the file, and bump the plugin's patch version.
  plugin-lib-parity = pkgs.runCommandLocal "plugin-lib-parity" { } ''
    fail=0
    ${lib.concatMapStrings (f: ''
      if ! cmp -s ${plugin}/${f} ${pluginLib}/${f}; then
        echo "plugin-lib drift: plugins/torrent-ops/${f} differs from plugin-lib's" >&2
        fail=1
      fi
      { cat ${plugin}/${f}; echo '#'; } > mutated
      if cmp -s mutated ${pluginLib}/${f}; then
        echo "plugin-lib-parity: a mutated ${f} passed" >&2; exit 1
      fi
    '') pluginLibVendored}
    [ "$fail" = 0 ] || exit 1
    echo "plugin-lib-parity: ${toString (builtins.length pluginLibVendored)} vendored file(s) equal" | tee "$out"
  '';

  # GOES RED WHEN: the wrapper stops running the plugin on its pinned Node (`--help` prints the usage; the sandbox
  # has no `node` on PATH, so it works only through TORRENT_OPS_NODE), or a wrapper with no
  # launcher guesses instead of exiting 127. That the client role puts the wrapper in
  # home.packages is torrent-module's assertion (checks/module-evaluations.nix).
  on-path =
    let
      pinned = wrapperFor plugin;
      absent = wrapperFor "/nonexistent-torrent-ops";
    in
    pkgs.runCommand "torrent-ops-on-path" { } ''
      export HOME="$TMPDIR"
      help="$(${pinned}/bin/torrent-ops --help)"
      grep -q '^usage: torrent-ops <verb>' <<<"$help" \
        || { echo "torrent-ops --help did not print the usage"; exit 1; }
      rc=0; ${absent}/bin/torrent-ops --help > out 2>&1 || rc=$?
      [ "$rc" = 127 ] || { echo "no launcher: exited $rc, want 127"; cat out; exit 1; }
      echo "ok torrent-ops runs the lego's plugin on Node 22, exits 127 with no launcher" > "$out"
      cat "$out"
    '';

  # GOES RED WHEN: a seeded key is not a leaf of config.schema.json (a renamed or removed leaf
  # fails here, in the lego, not in the operator's shell), the file holds anything else, a URL
  # or path stops following services.torrent.server's options, or output.maxRows gets seeded.
  schema-parity =
    let
      ts = onHome.services.torrent.server;
      schema = builtins.fromJSON (builtins.readFile ../plugins/torrent-ops/config.schema.json);
      leaves =
        prefix: node:
        lib.concatLists (
          lib.mapAttrsToList (
            k: v:
            if v.type == "object" then
              leaves (prefix ++ [ k ]) v
            else
              [ (lib.concatStringsSep "." (prefix ++ [ k ])) ]
          ) node.properties
        );
      expected = {
        "qbittorrent.url" = "http://127.0.0.1:${toString ts.webuiPort}";
        "qbittorrent.ini" = "~/.config/qBittorrent/qBittorrent.ini";
        "prowlarr.url" = "http://127.0.0.1:${toString ts.prowlarrPort}";
        "prowlarr.configPath" = "~/${ts.prowlarrDataDir}/config.xml";
        "radarr.url" = "http://127.0.0.1:${toString ts.library.radarrPort}";
        "radarr.configPath" = "~/${ts.library.radarrDataDir}/config.xml";
        "sonarr.url" = "http://127.0.0.1:${toString ts.library.sonarrPort}";
        "sonarr.configPath" = "~/${ts.library.sonarrDataDir}/config.xml";
        "jackett.url" = "http://127.0.0.1:${toString ts.library.jackettPort}";
        "jackett.configPath" = "~/${ts.library.jackettDataDir}/ServerConfig.json";
        "policy.path" = "~/.config/nix-config/torrent-policy.json";
      };
      seeded = onHome.xdg.configFile."torrent-ops/config.json".source;
    in
    pkgs.runCommand "torrent-ops-schema-parity" { nativeBuildInputs = [ pkgs.jq ]; } ''
      printf '%s\n' ${lib.escapeShellArgs (leaves [ ] schema)} | sort > schema-leaves
      jq -r '[paths(scalars) | join(".")] | .[]' ${seeded} | sort > seeded-keys
      [ -s seeded-keys ] || { echo "seeded config.json is empty"; exit 1; }
      unknown="$(comm -13 schema-leaves seeded-keys)"
      [ -z "$unknown" ] || { echo "seeded keys that are not schema leaves:"; echo "$unknown"; exit 1; }
      want="$(printf '%s\n' ${lib.escapeShellArgs (builtins.attrNames expected)} | sort)"
      [ "$want" = "$(cat seeded-keys)" ] || { echo "seeded keys differ from the expected set:"; cat seeded-keys; exit 1; }
      ${lib.concatStringsSep "\n" (
        lib.mapAttrsToList (k: v: ''
          [ "$(jq -r '.${k}' ${seeded})" = ${lib.escapeShellArg v} ] || { echo "${k}: want ${v}, got $(jq -r '.${k}' ${seeded})"; exit 1; }
        '') expected
      )}
      echo "ok: ${toString (builtins.length (builtins.attrNames expected))} seeded keys, all schema leaves; output.maxRows unseeded" > "$out"
      cat "$out"
    '';
}
