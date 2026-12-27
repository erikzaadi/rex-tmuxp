# rex-tmuxp

Goal: people's existing tmuxp files open in Rex unchanged. Support the common subset; the table in `README.md` is the contract, so update it with every format change. When unsure how a key should behave, match tmuxp.

## Constraints

- `bin/rexp` runs on macOS's system Ruby (2.6), standard library only.
- The plugin parses `rexp`'s output: `NAME is not set` on stderr triggers a prompt for that variable, and the session ID is the last thing on stdout.
- Keep generic behavior here. Personal actions belong in the user's own `init.lua` and call `tmuxp.open(name, env)`.
- The Lua stays in the single file `lua/rex-tmuxp.lua`: Amber finds it by repo name, and manual installs `dofile` it.

## Rex gotchas

- Rex's server may start outside a shell, so its environment lacks the user's variables. That is why the plugin runs `rexp` through a login shell.
- `debug.getinfo().source` has no leading `@` in Rex, unlike stock Lua.
- `setup` runs on every config load and check. Rex API calls only work inside an action's `run`.
- An error in `setup` when loaded by `dofile` stops the user's whole `init.lua` from loading.

Rex docs: https://www.superlogical.com/rex/docs/llms.txt. API schemas: `rex api describe METHOD`.

## Verifying

Run both test files (see README), then `rex config check`; the stubs miss real Rex behavior.

If your `init.lua` loads this checkout with `dofile`, `rex config reload` puts Lua edits live.

For a live test, open a throwaway session file with `TMUXP_CONFIGDIR=<temp dir> bin/rexp -d NAME`, look at it with `rex session inspect ID --json`, then `rex kill ID`. Kill only sessions you created.
