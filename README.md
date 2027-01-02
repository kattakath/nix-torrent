# nix-torrent

**A headless qBittorrent + Prowlarr (+ Radarr, Sonarr, Jackett, Recyclarr) stack on macOS, and
the `torrent-ops` CLI, as two home-manager roles.** Every app listens on `127.0.0.1` only, and
all torrent traffic leaves through one SOCKS5-with-UDP lane (for example an
[nix-egress](https://github.com/kattakath/nix-egress) WireGuard lane).

- **server** (`services.torrent.server`): the launchd agents, the share-limit and orphan policy
  agent (with a healthchecks.io heartbeat), and the library apps with offline TRaSH profiles.
- **client** (`services.torrent.client`): the `torrent-ops` CLI on PATH and its seeded config.
- The roles are independent: a client alone runs no agent.
- **The `torrent-ops` Claude Code plugin** lives in `plugins/torrent-ops/` (its CLI, guard hook
  and skills), published as the `nix-torrent` marketplace (`packages.<system>.marketplace`).

## Use it

```nix
# flake.nix
inputs.nix-torrent = {
  url = "github:kattakath/nix-torrent/stable";   # `stable` = the last green main
  inputs.nixpkgs.follows = "nixpkgs";
};
inputs.trash-guides = { url = "github:TRaSH-Guides/Guides"; flake = false; };

# a home-manager user on macOS
imports = [ inputs.nix-torrent.homeModules.server inputs.nix-torrent.homeModules.client ];

services.torrent.server = {
  enable = true;
  lane = { port = 18010; kind = "socks5-udp"; };   # the egress lane's loopback listener
  # Your secrets tool, by handle: the key reaches PING_KEY only, never argv, a file or the store.
  pingKeyWrapper = "/path/to/secret exec PING_KEY=<keychain-item> --";
  library = { enable = true; trashGuides = "${inputs.trash-guides}"; };
};
services.torrent.client.enable = true;   # pluginDir defaults to this flake's plugins/torrent-ops
```

For Claude Code, register `"${inputs.nix-torrent.packages.${system}.marketplace}"` as a
marketplace (its name is `nix-torrent`) and enable `torrent-ops@nix-torrent`. With your nixpkgs
followed, it is the same store path the CLI runs, so the CLI, guard and skills are one rev.

- **Host pkgs.** The modules build from your `pkgs`. This flake's own nixpkgs only builds its
  checks.
- **Pinned app versions.** The server asserts the qbit-manage, Radarr, Sonarr, Jackett and
  Recyclarr versions that `torrent-leak-proof` measured as not leaking. A nixpkgs bump that moves
  one fails evaluation until the proof is re-run.
- **Off means off.** Both roles off contribute no agent, package or config
  (`torrent-off-switch`).

## Development

`nix develop` enters the dev shell (direnv loads it from `.envrc` automatically).
`nix flake check` runs every check, including the drift checks on the files repo-kit
generates (`nix run .#write-files` rewrites them). The role checks are darwin-only; CI's
all-systems evaluation runs their assertions on linux.

Where this came from: [docs/provenance.md](docs/provenance.md).

## License

See [LICENSE](LICENSE).
