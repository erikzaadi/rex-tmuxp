-- rex-tmuxp: open tmuxp session files in Rex
local M = {}

local dir

local function quote(word)
  return "'" .. word:gsub("'", "'\\''") .. "'"
end

-- A login shell, because Rex's own environment lacks the variables session files use
local function rexp(env, ...)
  local command = { "exec", quote(dir .. "/bin/rexp") }
  for _, word in ipairs({ ... }) do command[#command + 1] = quote(word) end
  local r, err = rex.exec(
    { os.getenv("SHELL") or "/bin/sh", "-lc", table.concat(command, " ") },
    { cwd = os.getenv("HOME"), env = env }
  )
  if r == nil then error(err, 0) end
  return r
end

-- Open a session file and switch to it, asking for variables that neither env nor the shell sets.
-- Call it from an action's run function.
function M.open(name, env)
  env = env or {}
  local r = rexp(env, "-d", name)
  while not r.ok do
    local var = r.stderr:match("([%w_]+) is not set")
    if not var or env[var] then error(r.stderr, 0) end
    env[var] = rex.ui.input{ title = var }
    if not env[var] then return end
    r = rexp(env, "-d", name)
  end
  rex.client.queue("session.select", { session_id = r.stdout:match("(session:%S+)%s*$") })
end

function M.setup(opts, ctx)
  dir = ctx and ctx.dir or debug.getinfo(1, "S").source:match("^@?(/.*)/lua/[^/]+$")
  if not dir then error("rex-tmuxp: load it by its absolute path", 0) end

  rex.action{
    name = "tmuxp_open",
    title = "Open {tmu,re}xp Session…",
    description = "Pick a tmuxp file and open it, asking for variables it needs",
    args = { name = "string?" },
    run = function(_, args)
      local name = args.name
      if not name then
        local list = rexp({})
        if not list.ok then error(list.stderr, 0) end
        local items = {}
        for item in list.stdout:gmatch("[^\n]+") do items[#items + 1] = item end
        name = rex.ui.pick{ title = "Open tmuxp session", items = items }
        if not name then return end
      end
      M.open(name)
    end,
  }
end

return M
