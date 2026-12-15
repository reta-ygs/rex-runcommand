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

local function run(options, ctx)
  local target = choose_target(options)
  if not target then return end
  local name = target.server or target.title or "This machine"
  local items = { { id = "custom", title = "Enter command…" } }
  for i, snippet in ipairs(target.snippets or {}) do
    items[#items + 1] = { id = tostring(i), title = snippet.title, subtitle = snippet.command }
  end
  local id = rex.ui.pick({ title = "Run Command · " .. name, items = items })
  if not id then return end
  local command
  if id == "custom" then
    command = rex.ui.input({ title = "Shell command · " .. name })
  else
    local snippet = target.snippets[tonumber(id)]
    if snippet.run then return snippet.run(ctx) end
    command = snippet.command
  end
  if not text(command) then return end
  local args = { "new", "--keep-open", "--", "sh", "-c", command }
  if target.server then table.insert(args, 1, "--server=" .. target.server) end
  local result, err = cli(options, args, 20)
  if not result then error(err or "Unable to start Rex", 0) end
  if not result.ok then error(name .. " · " .. result.stderr, 0) end
end

local function validate(snippets, allow_callback)
  for _, snippet in ipairs(snippets or {}) do
    assert(text(snippet.title), "A snippet needs a title")
    assert((text(snippet.command) and snippet.run == nil) or
      (allow_callback and type(snippet.run) == "function" and snippet.command == nil),
      "Provide a shell command or a local callback")
  end
end

function M.setup(options)
  options = options or {}
  validate(options.local_snippets, true)
  local seen = {}
  for _, target in ipairs(options.servers or {}) do
    assert(text(target.server) and not seen[target.server], "Expected a unique Rex server")
    seen[target.server] = true
    validate(target.snippets, false)
  end
  rex.action({
    name = "run_command",
    title = "Run Command on Server",
    run = function(ctx) return run(options, ctx) end,
  })
end

return M
