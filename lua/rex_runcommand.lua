local M = {}

local function text(value)
  return type(value) == "string" and value:find("%S") ~= nil
end

local function cli(options, args, timeout)
  local argv = { options.executable or "rex" }
  for _, arg in ipairs(args) do table.insert(argv, arg) end
  return rex.exec(argv, {
    timeout = timeout,
    env = { REX_SERVER = false, REX_CLIENT = false, REX_SESSION = false, REX_WINDOW = false, REX_BLOCK = false },
  })
end

local function choose_target(options)
  local targets, items, seen = {}, {}, {}
  local function add(target)
    if target.server and seen[target.server] then return end
    if target.server then seen[target.server] = true end
    targets[#targets + 1] = target
    items[#items + 1] = {
      id = tostring(#targets),
      title = target.title or target.server or "This machine",
      detail = target.server or "local",
    }
  end
  add({ title = options.local_title, snippets = options.local_snippets })
  for _, target in ipairs(options.servers or {}) do add(target) end
  if options.discover ~= false then
    local result = cli(options, { "hosts", "--json" }, 3)
    if result and result.ok then
      local ok, data = pcall(rex.json.decode, result.stdout)
      if ok and type(data) == "table" then
        for _, entry in ipairs(data.hosts or {}) do
          if entry.host and text(entry.host.label) then add({ server = entry.host.label }) end
        end
      end
    end
  end
  items[#items + 1] = { id = "other", title = "Enter server label or address…" }
  local id = rex.ui.pick({ title = "Run Command · Destination", items = items })
  if id == "other" then
    local server = rex.ui.input({ title = "Rex server label or address" })
    if not text(server) then return end
    for _, target in ipairs(targets) do
      if target.server == server then return target end
    end
    return { server = server }
  end
  if id then return targets[tonumber(id)] end
end

local function choose_snippet(target)
  local name = target.server or target.title or "This machine"
  local items = { { id = "custom", title = "Enter command…" } }
  for i, snippet in ipairs(target.snippets or {}) do
    items[#items + 1] = { id = tostring(i), title = snippet.title, subtitle = snippet.command }
  end
  local id = rex.ui.pick({ title = "Run Command · " .. name, items = items })
  if not id then return end
  if id == "custom" then
    local command = rex.ui.input({ title = "Shell command · " .. name })
    if text(command) then return { title = "Run Command", command = command } end
    return
  end
  return target.snippets[tonumber(id)]
end

local function execute(options, target, snippet, ctx)
  if snippet.run then return snippet.run(ctx) end
  local name = target.server or target.title or "This machine"
  local command = snippet.command
  local args = { "new", "--keep-open", "--", "sh", "-c", command }
  if target.server then table.insert(args, 1, "--server=" .. target.server) end
  local result, err = cli(options, args, 20)
  if not result then error(err or "Unable to start Rex", 0) end
  if not result.ok then error(name .. " · " .. result.stderr, 0) end
end

function M.setup(options)
  options = options or {}
  local aliases, actions = {}, {}
  local function collect(target)
    for _, snippet in ipairs(target.snippets or {}) do
      assert(text(snippet.title), "A snippet needs a title")
      assert((text(snippet.command) and snippet.run == nil) or
        (not target.server and type(snippet.run) == "function" and snippet.command == nil),
        "Provide a shell command or a local callback")
      local alias = snippet.alias
      if alias ~= nil then
        assert(type(alias) == "string" and alias:match("^[a-z0-9_]+$"),
          "A snippet alias must match [a-z0-9_]+")
        assert(not aliases[alias], "Duplicate snippet alias: " .. alias)
        aliases[alias] = true
        actions[#actions + 1] = {
          name = "run_command_" .. alias,
          title = snippet.title,
          run = function(ctx) return execute(options, target, snippet, ctx) end,
        }
      end
    end
  end
  collect({ title = options.local_title, snippets = options.local_snippets })
  local seen = {}
  for _, target in ipairs(options.servers or {}) do
    assert(text(target.server) and not seen[target.server], "Expected a unique Rex server")
    seen[target.server] = true
    collect(target)
  end
  rex.action({
    name = "run_command",
    title = "Run Command on Server",
    run = function(ctx)
      local target = choose_target(options)
      if not target then return end
      local snippet = choose_snippet(target)
      if snippet then return execute(options, target, snippet, ctx) end
    end,
  })
  for _, action in ipairs(actions) do rex.action(action) end
end

return M
