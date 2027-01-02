# The lego's Claude Code marketplace: .claude-plugin/marketplace.json plus plugins/, as one store
# tree. flake.nix exports it as packages.<system>.marketplace, which a consumer registers as the
# `nix-torrent` marketplace source, and the client role's pluginDir defaults to its
# plugins/torrent-ops. With the consumer's nixpkgs following this flake's, both are the same
# derivation, so the CLI on PATH and the plugin Claude Code serves are one store path (one rev).
{ lib, runCommandLocal }:
let
  src = lib.fileset.toSource {
    root = ../.;
    fileset = lib.fileset.unions [
      ../.claude-plugin
      ../plugins
    ];
  };
in
runCommandLocal "nix-torrent-marketplace" { } ''
  cp -R ${src} "$out"
''
