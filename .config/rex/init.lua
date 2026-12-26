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

-- mise's shims first, for `gh` and `docker`: Rex's own PATH doesn't have them.
local tool_path = os.getenv("HOME") .. "/.local/share/mise/shims:/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin"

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

local function shell_quote(s)
  return "'" .. s:gsub("'", "'\\''") .. "'"
end

local function hex(s)
  return (s:gsub(".", function(c)
    return string.format("%02x", c:byte())
  end))
end

-- A remote is a machine or container the terminal is on:
--   authority     what VS Code calls it in a vscode-remote link
--   command(...)  the argv that runs a sh script there, with arguments

local function ssh_remote(dest)
  return {
    authority = "ssh-remote+" .. dest,
    command = function(script, ...)
      local line = "sh -c " .. shell_quote(script) .. " sh"
      for _, arg in ipairs({ ... }) do
        line = line .. " " .. shell_quote(arg)
      end
      return { "/usr/bin/ssh", "-o", "BatchMode=yes", "-o", "LogLevel=error", dest, line }
    end,
  }
end

local function container_remote(cli, name, authority)
  return {
    authority = authority,
    command = function(script, ...)
      return { cli, "exec", name, "sh", "-c", script, "sh", ... }
    end,
  }
end

-- The stdout of a command, or nil when it's missing or fails, such as when
-- its container service isn't running.
local function output(argv)
  local r = rex.exec(argv, { env = { PATH = tool_path } })
  return r and r.ok and r.stdout or nil
end

-- The container on this Mac that publishes `port`, from Apple's `container`
-- or Docker. The authorities are the ones the Dev Containers extension makes
-- when it attaches; Apple's needs its setting
-- dev.containers.experimentalAppleContainerSupport.
local function container_on_port(port)
  local out = output({ "container", "ls", "--format", "json" })
  for _, c in ipairs(out and rex.json.decode(out) or {}) do
    local config = c.configuration
    for _, p in ipairs(config.publishedPorts or {}) do
      if p.proto == "tcp" and port >= p.hostPort and port < p.hostPort + (p.count or 1) then
        local id = string.format('{"id":%s,"image":%s}',
          rex.json.encode(config.id), rex.json.encode(config.image.reference))
        return container_remote("container", config.id, "apple-container+" .. hex(id))
      end
    end
  end

  out = output({ "docker", "ps", "--filter", "publish=" .. port, "--format", "{{.Names}}" })
  local name = out and out:match("[^\r\n]+")
  if name then
    local context = (output({ "docker", "context", "show" }) or "default"):gsub("%s+$", "")
    local id = string.format('{"containerName":%s,"settings":{"context":%s}}',
      rex.json.encode("/" .. name), rex.json.encode(context))
    return container_remote("docker", name, "attached-container+" .. hex(id))
  end
end

-- The OpenShell sandbox that `openshell forward` connects `port` to. It's
-- reached over ssh: `docker exec` would run outside the sandbox's policy. VS
-- Code needs the sandbox in ~/.ssh/config, where `--editor vscode` adds it. The
-- entry names one openshell version, so it has to be added again after upgrades.
local function sandbox_on_port(port)
  local out = output({ "openshell", "forward", "list", "--output=json" })
  for _, f in ipairs(out and rex.json.decode(out) or {}) do
    if f.alive and f.port == port then
      local wanted = output({ "openshell", "sandbox", "ssh-config", "--workspace=" .. f.workspace, f.sandbox }) or ""
      local alias, proxy = wanted:match("Host (%S+)"), wanted:match("ProxyCommand ([^\r\n]+)")
      if not alias or not proxy then
        error("openshell has no ssh config for sandbox " .. f.sandbox)
      end
      local current = output({ "/usr/bin/ssh", "-G", alias }) or ""
      if not current:find("proxycommand " .. proxy, 1, true) then
        error("sandbox " .. f.sandbox .. " isn't in ~/.ssh/config, or its entry is out of date. Run: "
          .. "openshell sandbox connect --workspace=" .. f.workspace .. " " .. f.sandbox .. " --editor vscode")
      end
      return ssh_remote(alias)
    end
  end
end

-- The remote for the Rex host labelled `label`, from the endpoints `rex hosts`
-- lists for it: ssh://, or a port on this Mac that a sandbox or container has.
local function host_remote(label)
  local out = output({ "rex", "hosts", "--json" })
  local hosts = out and rex.json.decode(out)
  for _, entry in ipairs(hosts and hosts.hosts or {}) do
    if entry.host.label == label then
      for _, endpoint in ipairs(entry.host.endpoints or {}) do
        local dest = endpoint:match("^ssh://([^/:]+)")
        if dest then
          return ssh_remote(dest)
        end
        local host, port = endpoint:match("^http://([^/:]+):(%d+)")
        if host == "localhost" or host == "127.0.0.1" then
          local remote = sandbox_on_port(tonumber(port)) or container_on_port(tonumber(port))
          if remote then
            return remote
          end
        end
      end
    end
  end
  error("host " .. label .. " has no ssh:// endpoint, and no OpenShell sandbox or running container has its port")
end

-- Where the focused terminal is: its directory, and the remote it's on when
-- that isn't this Mac: the session's Rex host, or the destination of an `ssh`
-- running here.
-- A directory reported (OSC 7) by the program now in the foreground wins;
-- through ssh, that report comes from the remote shell. Otherwise it's the
-- foreground process's cwd.
local function terminal_location(ctx)
  local p = rex.block.call(terminal, "process", { block_id = ctx.block_id })
  local fg = p and p.foreground
  if not fg then
    error("the terminal hasn't reported a directory")
  end
  local r = rex.block.call(terminal, "pwd", { block_id = ctx.block_id })
  local reported = r and r.pwd and r.owner and r.owner.pid == fg.pid and r.owner.name == fg.name
  if fg.name ~= "ssh" then
    local dir = reported and osc7_path(r.pwd) or fg.cwd
    if not dir then
      error("the terminal hasn't reported a directory")
    end
    return dir, ctx.server and host_remote(ctx.server) or nil
  end
  if not reported then
    error("the remote shell hasn't reported its folder (OSC 7). Press Enter for a new prompt; if that doesn't help, log in again so the shell loads dev.sh")
  end
  if ctx.server then
    error("ssh from a session on another host isn't supported")
  end
  local ps = rex.exec({ "/bin/ps", "-o", "args=", "-p", tostring(fg.pid) })
  local dest, why = ssh_destination(ps and ps.ok and ps.stdout or "")
  if not dest then
    error(why)
  end
  return osc7_path(r.pwd), ssh_remote(dest)
end

rex.action{
  name = "open_in_vscode",
  title = "Open Directory in VS Code",
  category = "Terminal",
  keywords = "code editor folder cwd remote ssh",
  run = function(ctx)
    local dir, remote = terminal_location(ctx)
    local argv
    if remote then
      -- Opened there by VS Code's Remote-SSH or Dev Containers extension.
      local path = dir:gsub("[^%w/._~-]", function(c)
        return string.format("%%%02X", c:byte())
      end)
      argv = { "/usr/bin/open", "vscode://vscode-remote/" .. remote.authority .. path }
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

-- GitHub ---------------------------------------------------------------------

local function url_encode_path(s)
  return (s:gsub("[^%w/._~-]", function(c)
    return string.format("%%%02X", c:byte())
  end))
end

-- Prints the branch, its upstream branch (empty when it has none), and the
-- URL of the upstream's remote, else origin's.
local git_info_script = [[
cd "$1" || exit 1
branch=$(git branch --show-current) || exit 1
upstream=$(git rev-parse --abbrev-ref --symbolic-full-name '@{u}' 2>/dev/null)
remote=${upstream%%/*}
[ -n "$upstream" ] || remote=origin
printf '%s\n%s\n' "$branch" "${upstream#*/}"
git remote get-url "$remote"
]]

-- Runs git_info_script in the focused terminal's folder, wherever that is.
-- (rex.exec.session would do a Rex host, but Rex 1.0.1 doesn't have it.)
local function git_info(ctx)
  local dir, remote = terminal_location(ctx)
  local argv = remote and remote.command(git_info_script, dir) or { "/bin/sh", "-c", git_info_script, "sh", dir }
  local r = rex.exec(argv, { env = { PATH = tool_path } })
  if not r or not r.ok then
    error("not a git repository with a remote: " .. dir .. "\n" .. (r and r.stderr or ""))
  end
  local out = r.stdout
  local lines = {}
  for line in (out .. "\n"):gmatch("([^\r\n]*)\r?\n") do
    lines[#lines + 1] = line
  end
  local branch, upstream, url = lines[1], lines[2], lines[3]
  -- git@host:o/r.git, ssh://git@host[:port]/o/r.git or https://[user@]host/o/r.git
  local host, path = url:match("^[^@/]+@([^:/]+):/?(.+)$")
  if not host then
    host, path = url:match("^%a[%w+.-]*://[^/]-@?([^@/:]+)[^/]*/(.+)$")
  end
  if not host then
    error("can't read the remote URL: " .. url)
  end
  -- An ssh alias such as github.com-work is still github.com.
  if host:match("^github%.com") then
    host = "github.com"
  end
  path = path:gsub("%.git/?$", ""):gsub("/$", "")
  return {
    web = "https://" .. host .. "/" .. path,
    repo = host .. "/" .. path,
    branch = branch ~= "" and branch or nil,
    upstream = upstream ~= "" and upstream or nil,
  }
end

local function open_url(url)
  local r = rex.exec({ "/usr/bin/open", url })
  if not r or not r.ok then
    error("open failed: " .. (r and r.stderr or "?"))
  end
end

-- The branch as GitHub knows it: the upstream's name.
local function pushed_branch(info)
  if not info.branch then
    error("HEAD is detached: check out a branch")
  end
  if not info.upstream then
    error("branch " .. info.branch .. " has no upstream: push it with -u")
  end
  return info.upstream
end

rex.action{
  name = "open_github_repo",
  title = "Open Repository on GitHub",
  category = "Git",
  keywords = "github repo repository project browser web remote",
  run = function(ctx)
    open_url(git_info(ctx).web)
  end,
}

rex.action{
  name = "open_github_branch",
  title = "Open Branch on GitHub",
  category = "Git",
  keywords = "github branch tree browser web remote",
  run = function(ctx)
    local info = git_info(ctx)
    open_url(info.web .. "/tree/" .. url_encode_path(pushed_branch(info)))
  end,
}

rex.action{
  name = "open_github_pr",
  title = "Open Pull Request on GitHub",
  category = "Git",
  keywords = "github pr pull request review browser web",
  run = function(ctx)
    local info = git_info(ctx)
    local branch = pushed_branch(info)
    -- gh runs here, signed in, so the remote host doesn't need it.
    local r = rex.exec(
      { "gh", "pr", "view", branch, "--repo", info.repo, "--json", "url", "--jq", ".url" },
      { env = { PATH = tool_path } }
    )
    if not r then
      error("gh isn't installed")
    end
    if r.ok then
      open_url((r.stdout:gsub("%s+$", "")))
    elseif r.stderr:find("no pull requests found", 1, true) then
      -- No PR yet: GitHub's page for opening one.
      open_url(info.web .. "/compare/" .. url_encode_path(branch) .. "?expand=1")
    else
      error("gh pr view failed: " .. r.stderr)
    end
  end,
}

-- Cmd+Shift+G, then G (repository), B (branch) or P (pull request).
rex.bind("cmd+shift+g>g", "open_github_repo")
rex.bind("cmd+shift+g>b", "open_github_branch")
rex.bind("cmd+shift+g>p", "open_github_pr")
