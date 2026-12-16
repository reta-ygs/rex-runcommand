local plugin = dofile("lua/rex_runcommand.lua")
local action, answers, launched, callback
local function answer() return table.remove(answers, 1) end
rex = {
  action = function(spec) action = spec.run end,
  ui = { pick = answer, input = answer },
  json = { decode = function()
    return { hosts = { { host = { label = "lab" } }, { host = { label = "build" } } } }
  end },
  exec = function(argv, opts)
    assert(opts.env.REX_SERVER == false)
    if argv[2] == "hosts" then return { ok = true, stdout = "{}" } end
    launched = argv
    return { ok = true }
  end,
}
plugin.setup({
  local_snippets = { { title = "Example", run = function() callback = true end } },
  servers = { { server = "lab", snippets = { { title = "Info", command = "uname -a" } } } },
})
local function choose(...)
  answers, launched, callback = { ... }, nil, false
  action({})
end
choose("1", "1")
assert(callback and not launched)
choose("1", "custom", "pwd")
assert(launched[2] == "new" and launched[7] == "pwd")
choose("2", "1")
assert(launched[2] == "--server=lab" and launched[8] == "uname -a")
choose("3", "custom", "echo 'a b' | cat")
assert(launched[2] == "--server=build" and launched[8] == "echo 'a b' | cat")
choose("other", "lab", "1")
assert(launched[2] == "--server=lab")
choose("other", "example.org:9000", "custom", "id")
assert(launched[2] == "--server=example.org:9000")
choose()
assert(not launched)
choose("other")
assert(not launched)
choose("2")
assert(not launched)
choose("1", "custom", " ")
assert(not launched)
assert(not pcall(plugin.setup, { servers = { { server = "lab", snippets = {
  { title = "Invalid", run = function() end },
} } } }))

local registered, count = {}, 0
rex.action = function(spec)
  count = count + 1
  registered[spec.name] = spec
end
local disk = { alias = "disk_space", title = "Disk space", command = "df -h" }
local info = { alias = "lab_info", title = "Lab system info", command = "uname -a" }
local menu = { title = "Menu only", command = "pwd" }
local ctx = {}
plugin.setup({
  local_snippets = {
    menu, disk,
    { alias = "example", title = "Example", run = function(arg) return arg end },
  },
  servers = { { server = "lab", snippets = { info } } },
})
assert(count == 4 and registered.run_command)
assert(registered.run_command_disk_space.title == disk.title)
assert(registered.run_command_lab_info.title == info.title)
action = registered.run_command.run
choose("1", "1")
assert(launched[7] == "pwd")
choose("1", "2")
assert(launched[7] == "df -h")
rex.ui.pick = function() error("Direct actions must skip the picker") end
launched = nil
registered.run_command_disk_space.run(ctx)
assert(launched[2] == "new" and launched[7] == "df -h")
launched = nil
registered.run_command_lab_info.run(ctx)
assert(launched[2] == "--server=lab" and launched[8] == "uname -a")
assert(registered.run_command_example.run(ctx) == ctx)

local function rejected(config)
  local before = count
  local ok, err = pcall(plugin.setup, config)
  assert(not ok and err:find("alias") and count == before)
end
rejected({ local_snippets = { disk, disk } })
rejected({ local_snippets = { disk }, servers = { { server = "lab", snippets = { disk } } } })
rejected({ servers = { { server = "one", snippets = { info } }, { server = "two", snippets = { info } } } })
for _, invalid in ipairs({ "", "two words", "UPPER", "a-b", false, 42 }) do
  rejected({ local_snippets = { { alias = invalid, title = "Bad", command = "pwd" } } })
end
print("ok")
