# The policy agent's heartbeat keeps the ping key away from the job it wraps (both systems).
#
# Runs the REAL packages/torrent-policy-heartbeat.nix script with three stubs: a wrapper that
# exports a sentinel PING_KEY (as `secret exec` does), a runitor that must SEE the key (so the check
# cannot pass vacuously) and then execs its command after `--`, and a job that fails if it
# received PING_KEY at all.
# GOES RED WHEN: the heartbeat drops `env -u PING_KEY`, or the key stops reaching runitor.
{ lib, pkgs }:
let
  wrapper = pkgs.writeShellScript "fake-secret-exec" ''
    export PING_KEY=sentinel-not-a-key
    exec "$@"
  '';
  runitor = pkgs.writeShellScriptBin "runitor" ''
    [ -n "''${PING_KEY:-}" ] || { echo "heartbeat: runitor did not receive PING_KEY" >&2; exit 1; }
    while [ "$#" -gt 0 ] && [ "$1" != "--" ]; do shift; done
    shift
    exec "$@"
  '';
  job = pkgs.writeShellScript "fake-torrent-policy-run" ''
    if [ -n "''${PING_KEY+set}" ]; then
      echo "heartbeat: the wrapped job received PING_KEY" >&2
      exit 1
    fi
    echo "job ran without PING_KEY; args: $*"
  '';
  heartbeat = pkgs.callPackage ../packages/torrent-policy-heartbeat.nix {
    inherit runitor;
    pingKeyWrapper = "${wrapper}";
    policyRun = "${job}";
    slug = "check";
  };
in
pkgs.runCommand "torrent-policy-heartbeat-env" { } ''
  ${lib.getExe heartbeat} --dry-run | tee "$out"
  grep -q -- 'args: --dry-run' "$out"
''
