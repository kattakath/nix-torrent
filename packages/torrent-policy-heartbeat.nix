# `torrent-policy-heartbeat` — the policy agent's argv: the consumer's ping-key wrapper, runitor,
# then the policy job WITHOUT the key. A file of its own so checks/heartbeat.nix runs this same
# script with a stub wrapper, runitor and job.
#
# - The ping key arrives only through the wrapper's environment (`secret exec`), never argv.
# - `env -u PING_KEY`: runitor passes its whole environment to the command it wraps, and runitor
#   1.4.1 has no flag against that. Its other key route, -ping-key, takes the key in argv or,
#   with a `file:` prefix, from a file: both ruled out. So
#   runitor keeps the key for its pings and the job never receives it. Measured before this at
#   nix-config T8's G3a: the job's python3 held the key in its environment.
# - -no-output-in-ping: qbit_manage's output names torrents, which must not leave the Mac;
#   launchd's log (torrent-policy.log) keeps it.
{
  lib,
  writeShellApplication,
  coreutils,
  runitor,
  pingKeyWrapper,
  policyRun,
  slug,
}:
writeShellApplication {
  name = "torrent-policy-heartbeat";
  runtimeInputs = [ runitor ];
  text = ''
    exec ${pingKeyWrapper} \
      runitor -slug "${slug}" -on-nonzero-exit fail -no-output-in-ping -- \
      ${lib.getExe' coreutils "env"} -u PING_KEY ${policyRun} "$@"
  '';
}
