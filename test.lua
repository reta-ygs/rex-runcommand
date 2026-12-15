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
print("ok")
