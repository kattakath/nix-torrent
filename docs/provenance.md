# Provenance

This repository is the `torrent` capsule of
[kattakath/nix-config](https://github.com/kattakath/nix-config), lifted out as a flake on
2027-01-01 (the lego-flakes Phase 2 plan, Task 6).

| Here | Was, in the capsule's directory |
|---|---|
| `modules/home/server.nix` | `server.nix` |
| `modules/home/client.nix` | `client.nix` |
| `packages/` | the same directory |
| `flake.nix` `homeModules` | `flake-module.nix` |
| `flake.nix` `checks` | nix-config's `checks.nix` (`torrent-policy-render`, `torrent-library-setup`, `torrent-off-switch`) |

What changed in the lift:

- Import paths, for the new layout.
- **No reach into the consumer.** Two module arguments became options with no default:
  - `services.torrent.server.pingKeyWrapper` replaces the hard-coded `secret exec` path and
    Keychain item: a command prefix that puts the healthchecks.io key in `PING_KEY` and
    nowhere else (argv, file, store). The consumer names its own secrets tool.
  - `services.torrent.server.library.trashGuides` replaces the `trash-guides` module
    argument: the consumer points it at its own pinned TRaSH guides tree.
- `torrent-off-switch` now runs over a throwaway home-manager fixture instead of nix-config's
  host, and a new `torrent-module` check pins what both roles contribute when on.
- One script fix before the lift (nix-config, same day): `torrent-library-sync` reads the
  ApiKey with `sed …;T;p;q` instead of `sed | head -n 1`, which pipefail could abort.

What stayed in nix-config: the glue that sets the options above, and `torrent-stack-check`'s
test (it reads nix-config's fleet-doctor skill).

## The torrent-ops plugin (Phase 2 Task 8)

`plugins/torrent-ops/` came from [kattakath/skills](https://github.com/kattakath/skills)'
`plugins/torrent-ops/` at the freeze commit `015fdf9965` (version 1.1.1). What changed in the move:

- Version 2.0.0: the plugin id is now `torrent-ops@nix-torrent`. `homepage`, `repository` and
  the schema's `$id` point here.
- `.claude-plugin/marketplace.json` is new, named `nix-torrent`, with the skills entry re-homed.
- The plugin's suites (`tests/run.sh`) run as `torrent-ops-cases`, as skills' `validate.yml`
  ran them; the vendored plugin-lib files are held by `plugin-lib-parity`; nix-config's
  `torrent-ops-on-path` and `torrent-ops-schema-parity` moved here.
- `services.torrent.client.pluginDir` gained its default, this flake's plugin tree.

## Before the lift

nix-config's own history keeps the commits before the lift; the decision records are its
`docs/wireproxy-bind-adr.md` (ADR-023, the torrent lane) and the lego-flakes design.
