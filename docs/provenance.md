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

What stayed in nix-config: the glue that sets the options above, `torrent-stack-check`'s test
(it reads nix-config's fleet-doctor skill), and the two checks that read the `torrent-ops`
plugin's schema (they move here with the plugin, Phase 2 Task 8).

## Before the lift

nix-config's own history keeps the commits before the lift; the decision records are its
`docs/wireproxy-bind-adr.md` (ADR-023, the torrent lane) and the lego-flakes design.
