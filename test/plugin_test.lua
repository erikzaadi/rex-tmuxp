-- Runs the action against a stub rex: luajit test/plugin_test.lua (from the repo root)
local action, asked, selected
local commands = {}
rex = {
  action = function(spec) action = spec end,
  exec = function(argv, opts)
    commands[#commands + 1] = argv[3]
    if not argv[3]:find("-d", 1, true) then return { ok = true, stdout = "it's\nother\n" } end
    if not opts.env.PORT then return { ok = false, stderr = "PORT is not set\n" } end
    return { ok = true, stdout = "shell noise\nsession:1\n" }
  end,
  ui = {
    pick = function(o) return o.items[1] end,
    input = function(o) asked = o.title; return "80" end,
  },
  client = { queue = function(_, args) selected = args.session_id end },
}

local plugin = dofile("lua/rex-tmuxp.lua")
plugin.setup({}, { dir = "/plug in" })
action.run({}, {})
assert(commands[1] == "exec '/plug in/bin/rexp'", commands[1])
assert(commands[2] == "exec '/plug in/bin/rexp' '-d' 'it'\\''s'", commands[2])
assert(asked == "PORT")
assert(selected == "session:1")

asked, selected = nil, nil
plugin.open("port", { PORT = "1" })
assert(asked == nil and selected == "session:1")
print("ok")
