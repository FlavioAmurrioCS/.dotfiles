--------------------------------------------------------------------------------
-- Location Docs: https://www.superlogical.com/rex/docs/customize/config#file-location
-- Location User: ~/.config/rex/init.lua (the whole directory is linked)
-- Location Repo: none (Rex has no project config)
-- Location Check: rex config check
--------------------------------------------------------------------------------
-- Lua 5.1, run by the Rex server each time it loads. Rex doesn't watch this
-- file: apply changes with `rex config reload`. `require("keys")` loads
-- keys.lua from this directory. Functions: https://www.superlogical.com/rex/docs/reference/lua

local terminal = "com.superlogical.terminal"

-- A path from OSC 7: file:// (percent-encoded) or kitty-shell-cwd:// (raw).
local function osc7_path(url)
  local path = url:match("^file://[^/]*(/.*)$")
  if path then
    return (path:gsub("%%(%x%x)", function(h)
      return string.char(tonumber(h, 16))
    end))
  end
  return url:match("^[%w-]+://[^/]*(/.*)$") or url
end

-- The destination of an `ssh` command line: its first operand. Options that
-- take a value skip it. Returns nil with a reason when VS Code can't use it.
local ssh_value_flags = "BbcDEeFIiJLlmOoPpQRSWw"
local function ssh_destination(args)
  local words = {}
  for word in args:gmatch("%S+") do
    words[#words + 1] = word
  end
  local user, i = nil, 2
  while i <= #words do
    local w = words[i]
    local flag = w:match("^%-(%a)")
    if not flag then
      local dest = w:gsub("^ssh://", "")
      if dest:find(":%d+$") then
        return nil, "ssh with a port: add a Host alias to ~/.ssh/config"
      end
      if user and not dest:find("@") then
        dest = user .. "@" .. dest
      end
      return dest
    end
    if flag == "p" then
      return nil, "ssh with a port: add a Host alias to ~/.ssh/config"
    end
    if ssh_value_flags:find(flag, 1, true) and #w == 2 then
      i = i + 1
      if flag == "l" then
        user = words[i]
      end
    end
    i = i + 1
  end
  return nil, "no destination in: " .. args
end

-- Where the focused terminal is: its directory, and the ssh destination when
-- that directory is on another machine reached by an `ssh` running here.
-- A directory reported (OSC 7) by the program now in the foreground wins;
-- through ssh, that report comes from the remote shell. Otherwise it's the
-- foreground process's cwd.
local function terminal_location(ctx)
  local p = rex.block.call(terminal, "process", {})
  local fg = p and p.foreground
  if not fg then
    return nil
  end
  local r = rex.block.call(terminal, "pwd", {})
  local reported = r and r.pwd and r.owner and r.owner.pid == fg.pid and r.owner.name == fg.name
  if fg.name ~= "ssh" then
    return reported and osc7_path(r.pwd) or fg.cwd
  end
  if not reported then
    error("the remote shell hasn't reported its directory (OSC 7)")
  end
  if ctx.server then
    error("ssh from a session on another host isn't supported")
  end
  local ps = rex.exec({ "/bin/ps", "-o", "args=", "-p", tostring(fg.pid) })
  local dest, why = ssh_destination(ps and ps.ok and ps.stdout or "")
  if not dest then
    error(why)
  end
  return osc7_path(r.pwd), dest
end

-- The `user@host` to ssh to for the Rex host labelled `label`, from the
-- first ssh:// endpoint `rex hosts` lists for it.
local function ssh_target(label)
  local r = rex.exec(
    { "rex", "hosts", "--json" },
    { env = { PATH = "/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin" } }
  )
  local hosts = r and r.ok and rex.json.decode(r.stdout)
  for _, entry in ipairs(hosts and hosts.hosts or {}) do
    if entry.host.label == label then
      for _, endpoint in ipairs(entry.host.endpoints or {}) do
        local target = endpoint:match("^ssh://([^/:]+)")
        if target then
          return target
        end
      end
    end
  end
end

rex.action{
  name = "open_in_vscode",
  title = "Open Directory in VS Code",
  category = "Terminal",
  keywords = "code editor folder cwd remote ssh",
  run = function(ctx)
    local dir, target = terminal_location(ctx)
    if not dir then
      error("the terminal hasn't reported a directory")
    end
    if not target and ctx.server then
      -- A session on another Rex host.
      target = ssh_target(ctx.server)
      if not target then
        error("no ssh:// endpoint for host " .. ctx.server)
      end
    end
    local argv
    if target then
      -- Opened on that machine by VS Code's Remote-SSH extension.
      local path = dir:gsub("[^%w/._~-]", function(c)
        return string.format("%%%02X", c:byte())
      end)
      argv = { "/usr/bin/open", "vscode://vscode-remote/ssh-remote+" .. target .. path }
    else
      argv = { "/usr/bin/open", "-a", "Visual Studio Code", dir }
    end
    local r = rex.exec(argv)
    if not r or not r.ok then
      error("open failed: " .. (r and r.stderr or "?"))
    end
  end,
}
rex.bind("cmd+shift+o", "open_in_vscode")
