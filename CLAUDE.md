# CLAUDE.md

Project instructions for Claude Code in this repository. Keep it short: what a new session
cannot learn from the code. README.md says what the repository is.

## Commands

- `nix develop` (or direnv): the dev shell.
- `nix flake check`: every check, including the drift checks on the files repo-kit generates
  and the `repo-shape` check.
- `nix run .#write-files`: regenerate LICENSE, .envrc, .editorconfig, .gitignore,
  .devcontainer/devcontainer.json, .github/dependabot.yml and .claude/settings.json from the
  `repoKit` options in flake.nix. Edit the options, never those files.
- `nix fmt`: format.

## Conventions

- `homeModules.server` and `homeModules.client` are plain paths and build from the consumer's
  `pkgs`. A module never reaches into its consumer: what it cannot know is an option with no
  default (`pingKeyWrapper`, `library.trashGuides`), which the checks set as fixtures.
  `client.pluginDir` defaults to this flake's own plugin tree (`packages/marketplace.nix`).
- `plugins/torrent-ops/` vendors `lib/config.js`, `scripts/shell-split.js` and
  `scripts/settings-doc.js` from kattakath/plugin-lib: change them there, then
  `nix flake update plugin-lib` and copy (`plugin-lib-parity`). Bump the plugin's version on
  every plugin change.
- The ping key reaches only `PING_KEY`, through `pingKeyWrapper`: never argv, a file, a log or
  the store. Only runitor holds it: the heartbeat runs the job under `env -u PING_KEY`
  (`packages/torrent-policy-heartbeat.nix`; `torrent-policy-heartbeat-env` goes red without it).
- The app version assertions in `modules/home/server.nix` pin what `torrent-leak-proof`
  measured. Re-run it over a cold start before changing one.

- `.claude/rules/` files carry only this repository's delta plus a pointer to the global rule
  they refine (`.claude/rules/repo-rules.md`).
- Commits and PRs carry no AI attribution (.claude/settings.json sets it; CI's no-ai-trailer
  step enforces it).
