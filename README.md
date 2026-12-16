# rex-runcommand

Run a shell command on a chosen Rex server from the command palette.
Pick **Run Command on Server**, choose a destination, then choose a saved snippet or **Enter command…**.
Each shell command starts a new session on that server. Open it in the session list to see the output or interact with the command.
The terminal stays open after exit. The focused session is untouched.

## Setup

Install the Rex CLI on the machine running the action and make sure it is on PATH.
Copy `lua/rex_runcommand.lua` next to your Rex `init.lua`, then add the following to that file.

```lua
require("rex_runcommand").setup({
  local_title = "Laptop",
  local_snippets = {
    { alias = "disk_space", title = "Disk space", command = "df -h" },
  },
  servers = {
    {
      server = "lab",
      snippets = {
        { alias = "lab_info", title = "Lab system info", command = "uname -a" },
        { title = "Processes", command = "ps -ef | head" },
      },
    },
  },
})
```

Run `rex config reload`. To bind a shortcut, add `rex.bind("ctrl+g>x", "run_command")`.
Use a different configuration on each machine. Keep private snippets outside this repository.

## Direct palette actions

Set `alias` to run a snippet directly from the command palette without choosing a destination. The palette shows the snippet title, so include the host in the title when useful. A local callback receives the action context as usual.

Aliases must be unique across all local and remote snippets and contain only lowercase ASCII letters, digits and underscores. The action name is `run_command_<alias>` and stays the same when you reorder snippets. For example, bind the disk space action with `rex.bind("ctrl+g>d", "run_command_disk_space")`.

All snippets remain available through **Run Command on Server**. Omit `alias` for menu-only snippets.

## Destinations

- Local means the machine executing the Lua action. On Rex for Mac this is the Mac, even with a remote session focused.
- Each `server` is a Rex host label or address accepted by `rex --server`. Configure access in Rex first.
- Registered hosts from `rex hosts --json` appear automatically. Set `discover = false` to skip discovery. Manual entry and configured targets work even if discovery fails.
- Use `executable` to set an absolute path to the Rex CLI.
- A local snippet may supply a trusted Lua function `run = function(ctx) ... end` in place of `command` for custom UI. It manages its own execution.

Selecting a shell snippet runs it immediately through `sh -c` on the destination. Use trusted commands only.
Avoid secrets in command text because Rex retains session metadata.
See the [Rex Lua API](https://www.superlogical.com/rex/docs/reference/lua) and [CLI reference](https://www.superlogical.com/rex/docs/reference/cli).

Run `lua test.lua` from the repository root to test the menu and command routing.
