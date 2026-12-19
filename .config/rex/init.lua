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
  local p = rex.block.call(terminal, "process", { block_id = ctx.block_id })
  local fg = p and p.foreground
  if not fg then
    return nil
  end
  local r = rex.block.call(terminal, "pwd", { block_id = ctx.block_id })
  local reported = r and r.pwd and r.owner and r.owner.pid == fg.pid and r.owner.name == fg.name
  if fg.name ~= "ssh" then
    return reported and osc7_path(r.pwd) or fg.cwd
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

-- GitHub ---------------------------------------------------------------------

-- mise's shims first, for `gh`: Rex's own PATH doesn't have them.
local tool_path = os.getenv("HOME") .. "/.local/share/mise/shims:/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin"

local function shell_quote(s)
  return "'" .. s:gsub("'", "'\\''") .. "'"
end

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

-- Runs git_info_script in the focused terminal's folder, wherever that is:
-- this Mac, or over ssh on a Rex host or the host an `ssh` in this pane is
-- logged in to. (rex.exec.session would do the Rex host, but Rex 1.0.1
-- doesn't have it.)
local function git_info(ctx)
  local dir, target = terminal_location(ctx)
  if not dir then
    error("the terminal hasn't reported a directory")
  end
  if not target and ctx.server then
    target = ssh_target(ctx.server)
    if not target then
      error("no ssh:// endpoint for host " .. ctx.server)
    end
  end
  local r
  if target then
    r = rex.exec({ "/usr/bin/ssh", "-o", "BatchMode=yes", "-o", "LogLevel=error", target,
      "sh -c " .. shell_quote(git_info_script) .. " sh " .. shell_quote(dir) })
  else
    r = rex.exec({ "/bin/sh", "-c", git_info_script, "sh", dir }, { env = { PATH = tool_path } })
  end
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
