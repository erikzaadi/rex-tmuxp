# rex-tmuxp

Say it out loud: **Rex Much P**. The P stands for panes.

```text
          \VvV/
         .-"""-.
      __/ o   o \__     "Fetched your YAML. Did not chew it."
     |  |   Y   |  |
     |__| .-^-. |__|    ┌─────────┬─────────┐
     .=================.│ $ vim   │ $ woof  │
     |   session.yml   |├─────────┴─────────┤
     '================='│ $ tail -f wag.log │
          \  U  /       └───────────────────┘
           '---'
```

![A smug golden dog in a crown and an ugly knitted sweater sits by a fire hydrant with session.yml in his mouth, wagging, waggling his eyebrows and winking. Lasers, hearts, and a giant translucent copy of him gazing into the distance. Text: Rex Much P. The P stands for panes.](assets/rex-much-p.gif)

Open your existing [tmuxp](https://github.com/tmux-python/tmuxp) session files in [Rex](https://www.superlogical.com/rex), unchanged. You spent years training that YAML. It already knows how to sit and stay.

- **A picker in Rex**: choose a session file from the command palette. If the file uses a variable that isn't set, such as `${YOUR_COMPANY_APP}`, Rex asks for it. With the eyes.
- **`rexp`**: the same from a terminal. Four letters, comes when called.

Opening a session that is already running switches to it. He knows which ball you threw.

## Install

Needs Ruby 2.6 or later. The one that comes with macOS works (it's an old dog, no new tricks needed).

With [Amber](https://github.com/rawnly/amber), in `~/.config/rex/init.lua`:

```lua
amber.setup({
  plugins = {
    { "erikzaadi/rex-tmuxp" },
  },
})
rex.bind("alt+a>o", "tmuxp_open")
```

Then run `rex config reload && amber install`.

Without Amber, bring him home from the shelter yourself:

```sh
git clone https://github.com/erikzaadi/rex-tmuxp ~/.config/rex/rex-tmuxp
```

```lua
dofile(os.getenv("HOME") .. "/.config/rex/rex-tmuxp/lua/rex-tmuxp.lua").setup()
rex.bind("alt+a>o", "tmuxp_open")
```

Then run `rex config reload`. The picker is also in the command palette as "Open {tmu,re}xp Session…".

## Your own actions

`open(name, env)` opens a session file from an action of yours, with the variables it needs:

```lua
local tmuxp = require("rex-tmuxp") -- or what dofile returned
rex.action{
  name = "open_app",
  title = "Open App…",
  run = function()
    local app = rex.ui.pick{ title = "App", items = { "api", "web" } }
    if app then tmuxp.open("app", { APP = app }) end
  end,
}
```

## Command line

Link `bin/rexp` from the checkout into a directory on your `PATH`.

```sh
rexp            # list session files
rexp NAME       # open one and switch to it
rexp .          # open the .tmuxp.yaml, .yml or .json in this directory
rexp PATH       # the same for another directory, or open a file such as ./dev.json
rexp -d NAME    # open it without switching
rexp -n NAME    # print the request without running anything
```

Switching from the command line needs Remote Control turned on in Rex's settings. The picker doesn't.

## What works

No tricks in the table. The table is the contract.

The common subset of tmuxp's format, in `.yml`, `.yaml` or `.json`. Files come from the first of `$TMUXP_CONFIGDIR`, `$XDG_CONFIG_HOME/tmuxp` (`~/.config/tmuxp`) and `~/.tmuxp` that exists, or from a path given to `rexp`. Relative directories in a file start from the file's own directory.

| Key | Support |
| --- | --- |
| `session_name`, `window_name` | Yes |
| `start_directory` | Session, window and pane |
| `shell_command_before` | Session, window and pane |
| `panes`, `shell_command`, `cmd`, `enter` | Yes, including `blank`, `pane` and `null` panes |
| `focus` | Window and pane |
| `environment` | Session only |
| `before_script` | Yes, run in the current directory |
| `layout` | `even-horizontal`, `even-vertical`, `main-horizontal`, `main-vertical`. Anything else, `tiled` included, stacks the panes |
| `options`, `global_options`, `window_shell`, `suppress_history`, `sleep_before`, `sleep_after`, `plugins` | Ignored |

## Tests

Both run against a fake Rex, so no real dogs are involved.

```sh
ruby test/rexp_test.rb
luajit test/plugin_test.lua
```

## License

MIT. Free to a good home.
