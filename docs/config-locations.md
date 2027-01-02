# Config locations

How each tool in this repo finds its user-level and project-level config.
The preferred layout is `.config/`, both in `~` and in a project, following
the [config-dir] proposal. Checked on macOS on 2026-10-25.

## Summary

| Tool  | User-level file                    | Project `.config/` | Combines         |
| ----- | ---------------------------------- | ------------------ | ---------------- |
| mise  | `~/.config/mise/` + `conf.d/*.toml` | Yes, + `conf.d/`  | Merges           |
| ruff  | `~/.config/ruff/ruff.toml`         | No (root only)     | User is fallback |
| ty    | `~/.config/ty/ty.toml`             | No (root only)     | Merges           |
| shuck | `~/.config/shuck/shuck.toml`       | No (root only)     | User is fallback |
| shfmt | `~/.editorconfig` (EditorConfig) | No (`.editorconfig`) | Merges up to `root` |
| ShellCheck | `~/.config/shellcheckrc`    | No (`.shellcheckrc`, upward) | First found |
| tombi | `~/.config/tombi/config.toml`      | `.config/tombi.toml` | User is fallback |
| ryl   | `<config-dir>/ryl/ryl.toml`        | `.config/ryl.toml` | User is fallback |
| vale  | `<config-dir>/vale/.vale.ini`      | `.config/vale.ini` | Merges           |
| tmux  | `~/.config/tmux/tmux.conf`         | No project config  | Loads all found  |
| ghostty | `~/.config/ghostty/config.ghostty` | No project config | Loads all found |
| cmux  | `~/.config/cmux/cmux.json`         | No (`.cmux/cmux.json`) | Project adds commands |
| rex   | `~/.config/rex/` (directory)       | No project config  | User only        |
| worktrunk | `~/.config/worktrunk/config.toml` | `.config/wt.toml` (own schema) | Merges |
| git   | `~/.config/git/config` (stub), `ignore` | No (`.git/config`) | Merges |
| nvim  | `~/.config/nvim/` (directory)      | No (`exrc` only)   | User only        |
| VS Code | `<config-dir>/Code/User/settings.json` | No (`.vscode/settings.json`) | Merges |
| zsh   | `~/.zshenv` + `$ZDOTDIR/.z*`       | No project config  | Loads all found  |
| bash  | `~/.bash_profile`, `~/.bashrc`     | No project config  | First found      |
| sh    | `~/.profile`                       | No project config  | User only        |

- **First found:** only the first file that exists is read.
- **User only:** there is no project config to combine with.
- **Merges:** the user file is always read, and the project file overrides it
  key by key.
- **User is fallback:** the user file is read only when no project file exists.
- **Loads all found:** every default file that exists is read, in order.
- **`<config-dir>`:** `$XDG_CONFIG_HOME` when set, else the platform directory.
  On macOS that is `~/Library/Application Support`, so this repo links both.
- **Repo links:** each config is at its `~` path, such as
  `.config/tombi/config.toml`. `mise run setup` links it to the name the tool's
  project lookup expects: the repo root for root-only tools, or `.config/`
  otherwise. `.gitignore` excludes these links.

## mise

Pattern: a directory with a main file and `conf.d/` fragments.

- **User:** `~/.config/mise/config.toml`, plus `conf.d/*.toml` loaded in
  alphabetical order before `config.toml`. Also `config.local.toml`,
  `config.<env>.toml` and `config.override.toml`. `MISE_CONFIG_DIR` moves the
  directory; `MISE_GLOBAL_CONFIG_FILE` replaces it with one file.
- **Project:** `mise.toml`, `mise/config.toml`, `.mise/config.toml`,
  `.config/mise.toml`, `.config/mise/{mise,config}.toml`, and
  `conf.d/*.toml` beside each of those directories.
- **Combines:** every file from `/etc/mise` to the global config to each
  directory down to the current one, merged per tool, setting, variable and
  task.
- **This repo:** `.config/mise/conf.d/*.toml` serves the repo and, once
  linked, the user config. `conf.d/tools.toml` lists only the tools every
  machine gets, and `conf.d/bootstrap.toml` the packages, macOS
  preferences and login shell `mise bootstrap` sets up. The linters are in the
  root `mise.toml`, which applies to this repo alone.
- **Per machine:** `~/.config/mise/miserc.local.toml` is a stub (see
  [Stubs](#stubs)) that picks this machine's config environments. Its `env`
  list starts empty. `env = ["personal"]` adds the casks tagged
  `env = "personal"` in `bootstrap.toml`, and `mise -E personal bootstrap` adds
  them for one run.
- **Per environment or OS:** the tracked `~/.config/mise/miserc.toml` sets
  `env_conf_d = true`, so `conf.d/<name>.<env>.toml` loads only in that
  environment, and `auto_env = true`, which counts the OS as one.
  `conf.d/vscode.macos.toml` uses both, and `conf.d/openshell.personal.toml`
  uses the first, because `[tools]` and services ignore the `env` key that
  packages accept. mise reads them too early for the `mise dot apply` that first
  links the file, which would apply every fragment, so `install.sh` also sets
  them as environment variables. On a machine set up before this file existed,
  rerun `install.sh` rather than `mise dot apply`.
- **Writes:** `mise use -g` and `mise settings set` write to
  `~/.config/mise/config.toml`. It stays untracked, for tools and settings on
  one machine.
- **Docs:** [mise configuration hierarchy][mise-docs].

## ruff

Pattern: `~/.config/<tool>/<tool>.toml`.

- **User:** `.ruff.toml`, `ruff.toml` or `pyproject.toml` in
  `${XDG_CONFIG_HOME:-~/.config}/ruff/` on macOS and Linux. Ruff 0.13.0
  dropped the macOS `~/Library/Application Support/ruff/` fallback.
- **Project:** `.ruff.toml`, `ruff.toml`, or `pyproject.toml` with
  `[tool.ruff]`, at the project root. No `.config/` lookup.
- **Combines:** the user file is used only when no project file is found.
- **This repo:** root `ruff.toml` link to `.config/ruff/ruff.toml`.
- **Docs:** [ruff FAQ][ruff-faq], [ruff 0.13.0 breaking change][ruff-breaking].
- **config-dir:** [astral-sh/ruff#10493] asked for `.config/ruff.toml`. It was
  closed as not planned until a standard location has wider support.

## ty

Pattern: `~/.config/<tool>/<tool>.toml`.

- **User:** `${XDG_CONFIG_HOME:-~/.config}/ty/ty.toml` on macOS and Linux. It
  must be `ty.toml`, not `pyproject.toml`.
- **Project:** `ty.toml`, or `pyproject.toml` with `[tool.ty]`, in the current
  directory or the nearest parent. `ty.toml` wins. No `.config/` lookup.
- **Combines:** merged. Project scalars win and arrays are concatenated.
- **This repo:** root `ty.toml` link to `.config/ty/ty.toml`.
- **Docs:** [ty configuration][ty-docs].
- **config-dir:** no open issue found.

## shuck

Pattern: `~/.config/<tool>/<tool>.toml`.

- **User:** `.shuck.toml` or `shuck.toml` in `$SHUCK_CONFIG_HOME` when set,
  else `${XDG_CONFIG_HOME:-~/.config}/shuck/`, on macOS too. Only the source
  documents this lookup.
- **Project:** `.shuck.toml` or `shuck.toml`, searched upward from each file.
  `.shuck.toml` wins. No `.config/` lookup.
- **Combines:** the user file is used only when no project file is found.
  Project files don't merge with each other either: shuck reads only the
  nearest one.
  `--isolated` skips them all.
- **This repo:** root `shuck.toml` link to `.config/shuck/shuck.toml`.
- **Docs:** [shuck config discovery][shuck-docs], [user config lookup][shuck-user].
- **config-dir:** no open issue found.

## shfmt

Pattern: EditorConfig, `~/.editorconfig`.

- **User:** shfmt has no config file of its own. It reads `.editorconfig`
  files, walking up from each script's directory until one sets
  `root = true`. So `~/.editorconfig` applies to scripts anywhere under `~`.
- **Project:** `.editorconfig` in the project or any parent directory.
- **Combines:** every file up to the first `root = true` applies, and the
  closest one decides each setting. Any formatting flag on the command line,
  such as `-i 2`, turns EditorConfig off for that run.
- **Sections:** `[*.sh]` globs, plus shfmt's own `[[shell]]`, `[[bash]]` and
  `[[zsh]]`, which match scripts by shebang or name when they have no
  extension. Other editors read those as ordinary globs, which match no real
  files.
- **Editors:** nvim, VS Code and JetBrains read the same file, so it sets
  only shell sections.
- **shuck** doesn't read EditorConfig. `shuck.toml` repeats the settings in
  `[format]`, but shfmt stays the formatter. In shuck 0.2.7,
  `switch-case-indent` also splits each one-line case branch over three
  lines, which `shfmt -ci` doesn't ([ewhauser/shuck#1360]). And a multi-line
  `$(...)` holding `'"'` inside `${x:-"..."}` gets a stray `}` after it,
  which changes the value ([ewhauser/shuck#1359]).
- **This repo:** `.editorconfig` at the root, linked to `~/.editorconfig`.
  No repo link: the repo root mirrors `~`, so shfmt finds it directly. The
  `shfmt` pre-commit hook passes only `--write`, so it reads this file too.
- **Check:** `printf 'case x in\na) :;;\nesac\n' | shfmt --filename ~/t.sh`
  indents `a)` by 4 spaces when the file is loaded.
- **Docs:** [shfmt EditorConfig support][shfmt-docs].

## ShellCheck

Pattern: `~/.config/shellcheckrc`, a file directly in `~/.config`.

- **User:** `~/.shellcheckrc`, then `$XDG_CONFIG_HOME/shellcheckrc`. With
  `XDG_CONFIG_HOME` unset, macOS reads `~/.config/shellcheckrc` (tested).
- **Project:** `.shellcheckrc` or `shellcheckrc` in the script's directory or
  any parent. Standard input searches from the current directory.
- **Combines:** none. ShellCheck reads only the first file it finds, and the
  user file only when no project file exists. `--norc` skips them all, and
  `--rcfile` names one.
- **Walking up also finds `shellcheckrc`:** scripts under `~/.config/` find
  `~/.config/shellcheckrc` before the user lookup runs, and scripts under this
  repo's `.config/` find `.config/shellcheckrc`. The walk starts from the
  script's real path, so a linked script such as `~/.config/shell/dev.sh`
  starts from its file in this repo.
- **This repo:** root `shellcheckrc` link to `.config/shellcheckrc`, for
  scripts outside `.config/`. The `shellcheck` pre-commit hook and the VS Code
  extension read it.
- **Rules:** `enable=require-variable-braces` (SC2250) wants `${var}`, not
  `$var`. `shellcheck -f diff FILE | git apply` fixes existing files. shuck
  plans the same rule as S101, but 0.2.7 doesn't have it, and shfmt has no
  such option.
- **Check:** `printf 'x=1; echo "$x"\n' | shellcheck -s sh -` reports
  SC2250 when the file is loaded.
- **Unreleased:** ShellCheck's `master` also reads `shellcheck.*` keys from
  `.editorconfig` files and adds them to `shellcheckrc`'s directives.
  `shellcheckrc` takes precedence on conflicts. Once released, the rule could
  move to `~/.editorconfig`, which merges instead of being replaced.
- **Docs:** [ShellCheck RC files][shellcheck-docs].

## tombi

Pattern: `~/.config/<tool>/config.toml`.

- **User:** `$XDG_CONFIG_HOME/tombi/config.toml`, then
  `~/.config/tombi/config.toml` on every platform, then
  `~/Library/Application Support/tombi/config.toml` on macOS.
- **Project:** `.tombi.toml`, `tombi.toml`, `.config/tombi.toml`, or
  `pyproject.toml` with `[tool.tombi]`, searched upward from the current
  directory. tombi's docs link to the config-dir proposal.
- **Combines:** the user file is used only when no project file is found.
- **This repo:** `.config/tombi/config.toml`, linked to the same path in `~`.
  `mise run setup` links `.config/tombi.toml` to it for the repo.
- **Docs:** [tombi configuration][tombi-docs].

## ryl

Pattern: `<config-dir>/<tool>/<tool>.toml`.

- **User:** `<config-dir>/ryl/.ryl.toml`, then `ryl.toml`, then the legacy
  `<config-dir>/yamllint/config`. `<config-dir>` is `$XDG_CONFIG_HOME` when
  set, else `~/Library/Application Support` on macOS.
- **Project:** `.ryl.toml`, `ryl.toml`, `.config/.ryl.toml`,
  `.config/ryl.toml`, or `pyproject.toml` with `[tool.ryl]`, searched upward.
- **Combines:** the user file is used only when no project file is found.
- **This repo:** `.config/ryl/ryl.toml` (repo link `.config/ryl.toml`), linked
  to `~/.config/ryl/ryl.toml` and, on macOS, to
  `~/Library/Application Support/ryl/ryl.toml`.
- **Tested:** with a throwaway `HOME` and `XDG_CONFIG_HOME` unset, ryl ignored
  `~/.config/ryl/ryl.toml` and read the Application Support file.
- **Docs:** [ryl user-global config][ryl-docs].

## vale

Pattern: `<config-dir>/<tool>/.<tool>.ini`.

- **User:** `<config-dir>/vale/.vale.ini`. `<config-dir>` is
  `$XDG_CONFIG_HOME` when set, else `~/Library/Application Support` on macOS.
  `vale ls-dirs` prints the path in use.
- **Project:** `--config`, then `VALE_CONFIG_PATH`, then the first of
  `.vale.ini`, `_vale.ini`, `vale.ini`, `.vale`, `_vale` or `.config/vale.ini`,
  searched upward and then in `~`. A root-level file beats `.config/`.
- **Combines:** the user file is always read with the project file. `--no-global`
  skips it.
- **This repo:** `.config/vale/.vale.ini`, linked to `~/.config/vale/.vale.ini`
  and, on macOS, to `~/Library/Application Support/vale/.vale.ini`. It has
  only [vale-ai-tells], because vale merges it into every repo.
- **Repo-only:** `.config/vale.ini` adds Vale and Google for this repo's
  docs, with `StylesPath = ../styles` and the `Project` Vocab in
  `styles/config/vocabularies/`. mise doesn't link it, and git ignores the
  synced styles. A repo link can't do this: vale resolves a relative
  `StylesPath` from the path it found the config at and doesn't expand `~`.
- **Packages:** `vale sync` downloads the styles in `Packages` to that
  config's `StylesPath`. Run it from `~` for the user config (default
  `StylesPath`, outside this repo) and from the repo for `.config/vale.ini`.
- **Tested:** with a throwaway `HOME` and `XDG_CONFIG_HOME` unset, vale ignored
  `~/.config/vale/.vale.ini` and a flat `~/.config/vale.ini`, and read the
  Application Support file.
- **Docs:** [vale config search][vale-docs].
- **config-dir:** [vale-cli/vale#1212] added `.config/vale.ini`. It is closed
  as completed.

## tmux

Pattern: `~/.config/<tool>/<tool>.conf`.

- **User:** tmux reads every one of these that exists, in this order:
  `/etc/tmux.conf`, `~/.tmux.conf`, `$XDG_CONFIG_HOME/tmux/tmux.conf`, then
  `~/.config/tmux/tmux.conf`. The last one works on macOS without
  `XDG_CONFIG_HOME`. `-f <file>` replaces the list.
- **Versions:** `~/.config/tmux/tmux.conf` arrived in tmux 3.1 and
  `$XDG_CONFIG_HOME/tmux/tmux.conf` in 3.2 ([CHANGES][tmux-changes]). They
  exist only in portable tmux, the GitHub build that mise and Homebrew
  install. The OpenBSD man page documents OpenBSD's own build, which only
  reads `~/.tmux.conf`.
- **Project:** none. tmux has no project-level config.
- **Combines:** all found files run in sequence, so a leftover `~/.tmux.conf`
  runs before this one. Remove it.
- **This repo:** `.config/tmux/tmux.conf`, linked to the same path in `~`. No
  repo link, since there is no project lookup.
- **Docs:** [tmux FILES][tmux-docs]. Source: the [default list][tmux-default]
  and the [loading loop][tmux-load].

## ghostty

Pattern: `~/.config/<tool>/config.<tool>`.

- **User:** `$XDG_CONFIG_HOME/ghostty/config.ghostty`, then `config`, with
  `XDG_CONFIG_HOME` defaulting to `~/.config` on macOS too. On macOS it then
  reads `~/Library/Application Support/com.mitchellh.ghostty/config.ghostty`
  and `config`. `config.ghostty` is the name since 1.2.3; plain `config` still
  works.
- **Project:** none.
- **Combines:** every file that exists is loaded in that order, and later
  files win. So a file in Application Support overrides this one. On first
  launch without any config, Ghostty creates a template there. This repo's
  file now prevents that.
- **cmux** embeds Ghostty and reads the same files, so this config applies to
  it too. cmux's own settings are in `cmux.json` (see [cmux](#cmux)).
- **This repo:** `.config/ghostty/config.ghostty`, linked to the same path in
  `~`. No repo link, since there is no project lookup. It replaces the
  Application Support template, whose one setting (the quick terminal
  keybind) moved here.
- **Themes:** custom themes come from `~/.config/ghostty/themes/`,
  linked as a whole from `.config/ghostty/themes/`. `ghostty-theme` in
  `.local/bin` picks a theme with fzf, previews it live and writes the
  `theme =` line into the repo file. `dev.sh` skips theme.sh in Ghostty and
  cmux, so the theme isn't painted over.
- **SSH:** the `ssh-env` and `ssh-terminfo` features are off, as by
  default. A host that doesn't know `TERM=xterm-ghostty` gets the entry once
  from `,ssh-terminfo [ssh options] <host>` in `dev.sh`, which runs Method 1
  from [Ghostty's help page][ghostty-terminfo].
- **Check:** the CLI is inside the app,
  `~/Applications/Ghostty.app/Contents/MacOS/ghostty`. `+show-config` prints
  the loaded settings and `+validate-config` checks them.
- **Docs:** [file location in the Ghostty docs][ghostty-docs].

## cmux

Pattern: `~/.config/<tool>/<tool>.json`.

- **User:** `~/.config/cmux/cmux.json`, on macOS too, with no
  `XDG_CONFIG_HOME` needed ([paths][cmux-paths]). It holds app settings,
  shortcuts, actions, custom commands and workspace layouts. Its values
  override those saved in the Settings window.
- **Fallbacks:** `~/.config/cmux/settings.json` and
  `~/Library/Application Support/com.cmuxterm.app/settings.json` are older
  names. cmux reads them only for settings `cmux.json` doesn't set, and copies
  the first into a missing `cmux.json` on launch.
- **History:** until cmux [#3409][cmux-3409] (May 2026), `settings.json` held
  the app settings and `cmux.json` only commands and actions. Now `cmux.json`
  holds both. The old `cmux-settings.schema.json` is only a `$ref` to
  `cmux.schema.json`, so a `settings.json` follows the same schema. This repo
  has no `settings.json`: any setting in one would apply wherever `cmux.json`
  doesn't set it.
- **Project:** the nearest `.cmux/cmux.json` or `cmux.json`, walking up from
  the folder ([lookup][cmux-project]). Its actions, commands and
  notification hooks are added to the global ones, and win on a clash. App
  settings come from the global file only. `.config/` isn't searched.
- **Format:** JSON with comments and trailing commas. `schemaVersion` stays 1
  for now.
- **Self-writing:** the Settings window and `cmux config set` edit keys in
  place and keep comments. Through a symlink they write the target and keep
  the link ([symlink handling][cmux-symlink]), so the change is written to
  this repo's file.
  With no `cmux.json` at all, cmux writes a commented template at launch.
- **This repo:** `.config/cmux/cmux.json`, linked to the same path in `~`. It
  has only the Location header, `$schema` and `schemaVersion`. It replaced the
  untouched template cmux had written, now in `~/.dotfiles-backup/`, and the
  leftover `settings.json` was deleted. No repo link, since cmux doesn't
  search `.config/`.
- **Terminal settings** come from Ghostty's config (see [ghostty](#ghostty)).
- **Check:** `cmux config path` prints the files, docs and schema URLs, and
  `cmux config doctor` validates them. `cmux reload-config` applies changes
  without a restart. The CLI is at
  `/Applications/cmux.app/Contents/Resources/bin/cmux`.
- **Docs:** [cmux.json in the cmux docs][cmux-docs].

## rex

Pattern: one symlink for a whole directory whose files are all tracked here.

- **User:** `init.lua` in `$XDG_CONFIG_HOME/rex`, or `~/.config/rex` on macOS
  too, with no `XDG_CONFIG_HOME` needed. `REX_CONFIG` names another file, and
  must be set where the Rex server starts, since the server reads it.
  `require` loads other Lua files from the same directory.
- **Project:** none. The server reads the file on its own machine, and
  refuses `rex config reload` over a remote connection.
- **Format:** a Lua 5.1 script. `rex.bind`, `rex.action` and `rex.set` run
  while the file loads. A bad `rex` call is skipped with an error, and a Lua
  error fails the whole load. A reload then keeps the last good config.
  Settings are only Resume Rules for now. There are no type definitions or
  schema.
- **Self-writing:** none. Rex only reads the file, and doesn't watch it.
  The app's own settings, such as themes and tab layout, live in the
  `com.superlogical.rex` defaults domain instead. Rex doesn't document those
  keys. `.config/mise/conf.d/bootstrap.toml` sets a few appearance ones
  through `mise bootstrap`.
- **This repo:** `.config/rex/`, linked whole to `~/.config/rex`, so files
  that `init.lua` loads with `require` are tracked here too. `init.lua` has
  only the Location header for now.
- **Check:** `rex config check [path]` loads a file without applying it and
  exits 1 on errors. `rex keymap` asks the running server for the merged
  bindings, and `rex config reload` applies changes.
- **Docs:** the [Configuration File][rex-config] page and the
  [Lua reference][rex-lua], read on 2026-11-27 (the site has no versioned
  copy).

## worktrunk

Pattern: `~/.config/<tool>/config.toml`.

- **User:** `--config <path>`, then `WORKTRUNK_CONFIG_PATH`, then
  `$XDG_CONFIG_HOME/worktrunk/config.toml`. `XDG_CONFIG_HOME` defaults to
  `~/.config` on macOS too ([path lookup][worktrunk-path]).
- **System:** `/Library/Application Support/worktrunk/config.toml` on macOS,
  or `WORKTRUNK_SYSTEM_CONFIG_PATH`. The user file overrides it key by key.
- **Project:** `.config/wt.toml` holds hooks, aliases and the dev server URL.
  Its schema differs from the user file's. Per-repo user settings go in
  `[projects."<repo>"]` tables in the user file instead.
- **Self-writing:** first-run prompts and `wt config update` edit the user
  file. wt resolves symlinks before its atomic rename. It writes to the file
  in this repo and keeps the link in place.
- **Approvals:** `approvals.toml`, beside `config.toml`, records which project
  hooks you trusted. It's machine-local, so only `config.toml` is linked, not
  the directory.
- **Schema:** worktrunk publishes `user-config.json` and
  `project-config.json` at `https://worktrunk.dev/schema/`, generated from
  `UserConfig` and `ProjectConfig` since v0.83.0 ([#4726][worktrunk-4726]).
  The `#:schema` lines point there. Both reject unknown keys, and leave out
  the deprecated `pre-create` and `post-create` hooks, which wt still
  accepts with a warning.
- **This repo:** `.config/worktrunk/config.toml`, linked to the same path in
  `~`. No repo link. This repo's own project config is `.config/wt.toml`,
  which contains only its `#:schema` line. worktrunk is pinned in
  `conf.d/tools.toml`.
- **Check:** `wt config show` prints the user and project files it found.
- **Docs:** [user configuration in the worktrunk docs][worktrunk-docs].

## git

Pattern: an untracked stub from `stubs/` that includes a tracked fragment.

- **User:** `$XDG_CONFIG_HOME/git/config` (default `~/.config/git/config`),
  then `~/.gitconfig`. Both are read, and `~/.gitconfig` wins.
  `git config --global` writes to `~/.gitconfig` when it exists, else to
  `~/.config/git/config`. `ignore` and `attributes` in the same directory are
  the defaults for `core.excludesFile` and `core.attributesFile`.
- **Project:** none in the sense used here. Each repo has its own
  `.git/config`, plus `.gitignore` and `.gitattributes` files.
- **Combines:** system, then global, then repo config, merged key by key. An
  `[include]` inserts the file's keys where the include is.
- **Self-writing:** `git config --global`, `gh auth setup-git`, credential
  helpers and work tools all write the global file. git never writes into an
  included file. `GIT_CONFIG_GLOBAL` names another file in place of both
  global files, for reads and writes. GUI apps don't inherit it.
- **This repo:** `.config/git/dotfiles.gitconfig`, linked to
  `~/.config/git/dotfiles.gitconfig`, holds the settings every machine
  shares. `~/.config/git/config` is a stub (see [Stubs](#stubs)) whose
  first section includes it, so global writes go to the stub and win over the
  shared keys. `~/.gitconfig` is allowed, and is machine-owned too. The
  shared file doesn't set a name or email, and its `user.useConfigOnly`
  makes git refuse to commit without them. Each machine sets its identity in
  the stub or `~/.gitconfig`, and `install.sh` keeps one it finds there.
  `.config/git/ignore` is linked like any other config.
- **Check:** `git config --global --includes --list --show-origin`. With
  `--global`, git follows includes only when given `--includes`, so a tool
  that reads `git config --global user.email` sees only the stub's keys.
  `git config --get user.email`, with no scope, follows them.
- **Docs:** [git-config FILES][git-docs] and [includes][git-includes].

## nvim

Pattern: one symlink for a whole directory whose files are all tracked here.

- **User:** `stdpath("config")`, which is `$XDG_CONFIG_HOME/nvim` or
  `~/.config/nvim` on macOS too, with `init.lua` or `init.vim` (not both).
  `NVIM_APPNAME` swaps the `nvim` part for another name.
- **Project:** only `.nvim.lua`, `.nvimrc` or `.exrc` in the working
  directory and its parents, when the `exrc` option is on (off by default)
  and the file is trusted with `:trust`. No `.config/` lookup.
- **This repo:** `.config/nvim/`, the [LazyVim starter] without its `.git`,
  `LICENSE` and `README.md`. The directory is linked whole, so `:Lazy update`
  writes `lazy-lock.json` and `lazyvim.json` straight into the repo, and those
  changes show up in `git status`.
- **Docs:** [starting.txt `config`][nvim-config] and
  [`base-directories`][nvim-dirs].

## VS Code

Pattern: shared keys merged into an untracked file on each machine.

- **User:** `~/Library/Application Support/Code/User/settings.json` on macOS,
  `~/.config/Code/User/settings.json` on Linux. Other profiles have their own
  under `profiles/<id>/` in the same folder.
- **Project:** `.vscode/settings.json`, which overrides the user file key by
  key. `.config/` isn't searched.
- **Format:** JSON with comments and trailing commas, and no way to include
  another file, so the stub pattern doesn't work.
- **Self-writing:** the Settings editor and many menu toggles write here.
  Through a symlink, VS Code would write a work machine's settings to this
  repo.
- **This repo:** `.config/Code/User/settings.json` holds the shared keys.
  `conf.d/vscode.macos.toml` merges them into the live file on macOS
  ([merge][mise-merge]). It leaves other keys and comments alone. Objects merge
  key by key, but an array replaces the whole value. Desktop Linux would need a
  `vscode.linux.toml` with the other path.
- **Changing a shared key:** edit the repo's file, then run
  `mise -C ~ dot apply`. Changed only in VS Code, the key shows as `differs` in
  `mise dot status` and the next apply reverts it.
- **Deleting a shared key:** `prune = true` removes it from the live file too,
  unless its value there has changed. mise records the keys it wrote per config
  file, and inside this repo it reads the entry as project config, with a
  separate record. An apply there can miss a key, so use `-C ~`. Releases before
  2026.12.19 ignore `prune` with a warning.
- **Machine-only keys:** set them in VS Code as usual. Don't run `mise dot add`
  on the live file, since it can copy them into this repo. mise refuses two
  entries that give one key different values, so to let machines choose a
  shared key's value, move it to a second source with `merge = "missing"`. That
  only fills in a key the machine hasn't set.
- **Settings Sync:** if it's on, turn off its Settings item with the
  `Settings Sync: Configure` command. Otherwise it competes with mise and
  copies one machine's keys to another.
- **Not in `settings.json`:** VS Code keeps hidden UI items in
  `globalStorage/state.vscdb`, an SQLite file with no documented format. Hide
  these by hand once per machine, or sync the UI State item with Settings Sync:
  - The Problems, Output, Debug Console and Ports tabs in the panel.
  - The Outline and Timeline sections in Explorer.
  - All four buttons in the Explorer folder header, from New File to Collapse.
  - The focus, split and kill buttons in the terminal.
  - The chat menu in the title bar.
- **Check:** `mise dot status -v` lists the entry as `merge:shared`.
- **Docs:** [settings.json location][vscode-docs].

## zsh

Pattern: one file in `~` that points the rest at `~/.config/zsh`.

- **User:** `/etc/zshenv` then `$ZDOTDIR/.zshenv` for every shell, then
  `.zprofile` for login shells, `.zshrc` for interactive shells and `.zlogin`
  for login shells. `.zlogout` runs on exit. Each `/etc/` file runs just before
  its `$ZDOTDIR` file. `ZDOTDIR` defaults to `$HOME`, so `~/.zshenv` sets it
  to `~/.config/zsh` and the later files are read from there. Files in
  `ZDOTDIR` keep their leading dot.
- **Project:** none.
- **macOS:** `/etc/zprofile` runs `path_helper`, which moves `PATH` entries
  added earlier (in `.zshenv`) behind the system folders, so `PATH` changes
  go in `.zprofile`. It also puts `/etc/paths.d` entries, such as
  `/opt/homebrew/bin`, behind `/etc/paths`, so `dev.sh` moves
  `/opt/homebrew/bin` back to the front. `/etc/zshrc` puts `HISTFILE` at `$ZDOTDIR/.zsh_history`
  and Terminal.app's `.zsh_sessions/` in `$ZDOTDIR` too.
- **This repo:** only `.zshenv` is tracked and linked. It sets `ZDOTDIR` and
  sources `$ZDOTDIR/.zshenv` if an installer created one. `.zprofile` and
  `.zshrc` are untracked stubs from `stubs/`, created once by
  `mise run stubs`, so installers (including work ones) append to this
  machine's copy rather than the repo. See [Stubs](#stubs).
- **Docs:** zsh's [Startup/Shutdown Files][zsh-docs].

## bash and sh

Pattern: fixed paths in `~`. bash has no `ZDOTDIR` equivalent.

- **bash login shells** read `/etc/profile`, then the first of
  `~/.bash_profile`, `~/.bash_login` and `~/.profile` that exists.
- **bash interactive non-login shells** read only `~/.bashrc`, so
  `.bash_profile` usually sources it.
- **sh login shells** (dash, ash, bash as `sh`) read `/etc/profile` and
  `~/.profile`. Interactive non-login `sh` reads the file named by `$ENV`.
- **Scripts** read none of them.
- **This repo:** all three are untracked stubs. See
  [Stubs](#stubs).
- **Docs:** [bash Startup Files][bash-docs].

## hushlogin

- **User:** `~/.hushlogin`. `login` only checks that it exists. The file is
  empty, so it has no Location header. It hides the "Last login" line that Terminal
  and SSH logins print.
- **This repo:** `.hushlogin`, linked to `~/.hushlogin`.
- **Docs:** `man login` (macOS) and `man login.defs` (Linux, `HUSHLOGIN_FILE`).

## Stubs

Installers append to shell startup files, and work tools most of all.
Through a symlink, `>>` writes into the repo, and `sed -i` replaces the link
with a plain file. git's global config gets the same writes from
`git config --global`. So these files are owned by each machine:

- `stubs/.config/git/config` includes the tracked
  `~/.config/git/dotfiles.gitconfig` (see [git](#git)).
- `stubs/.config/mise/miserc.local.toml` selects mise's config environments
  for the machine (see [mise](#mise)).
- `stubs/` holds a template for each: `.bash_profile` (sources `.bashrc`),
  `.bashrc`, `.profile`, `.config/zsh/.zprofile` and `.config/zsh/.zshrc`.
  Each sources the shared shell code, `.config/shell/dev.sh`, which is linked
  to `~/.config/shell/dev.sh` like any other config.
- Each stub, `.zshenv` and `dev.sh` call `.config/shell/trace.sh`, which prints
  a dimmed tree of the files sourced, with timings in bash 5 and zsh, in
  interactive shells only. With timings, a last `first prompt +Nms` line shows
  the work after the files: bash's history load and `PROMPT_COMMAND` hooks
  such as cmux's bootstrap, but not hooks added later, like Ghostty's, or the
  prompt's own expansion. `DOTFILES_TRACE=0` turns it off.
- bash reads `~/.bashrc` for `ssh host cmd`, scp and rsync too. In
  non-interactive shells, `dev.sh` only adds `~/.local/bin` and mise's shims
  to `PATH` and sources `~/.secretsrc` and `~/.localrc`, then returns.
  Those two files must print nothing to stdout, since scp and rsync read the
  same stream. `ssh <host> true | wc -c` should print 0.
- `dev.sh` moves `~/.local/bin` and the shims to the front of `PATH` rather
  than adding them again, so nested shells such as tmux don't grow it.
- mise uses its shims by default. The first `mise` in a shell turns on full
  activation (`uv_venv_auto` and the env vars from mise config), which then
  costs about 30 ms per prompt on an M3 and 100 ms on a Raspberry Pi 4.
  fzf's key bindings load on the first `fzf` or the first Ctrl-R, which then
  opens fzf's history search. `lazy_autocomplete` in `dev.sh` defers these
  loads, and `~/.localrc` can use it for other tools.
- `mise run stubs` copies a template only when the file doesn't exist, and
  never overwrites. A link into `~/.dotfiles` is the exception: the file was
  linked before it became a stub, so the link is replaced with the template.
  `install.sh` runs it. `install.sh --backup` first moves each file that
  differs from its template into `~/.dotfiles-backup/<timestamp>/`. The
  templates then take its place.
- Lines that installers add stay on that machine. Move anything you want everywhere
  into the shared shell code, or into the untracked `~/.localrc` when it's
  machine-specific.

[config-dir]: https://github.com/pi0/config-dir
[mise-docs]: https://mise.jdx.dev/configuration.html#configuration-hierarchy
[ruff-faq]: https://github.com/astral-sh/ruff/blob/bfa2407e98ee1343caeefd02b4b69043509baa8c/docs/faq.md?plain=1#L589-L599
[ruff-breaking]: https://github.com/astral-sh/ruff/blob/bfa2407e98ee1343caeefd02b4b69043509baa8c/BREAKING_CHANGES.md?plain=1#L229-L236
[astral-sh/ruff#10493]: https://github.com/astral-sh/ruff/issues/10493
[ty-docs]: https://github.com/astral-sh/ty/blob/9aaec9ba5896c759e8e93000d0a1dec51f2bae57/docs/configuration.md?plain=1#L32-L36
[shuck-docs]: https://github.com/ewhauser/shuck/blob/ed4930b2f3483ff9e954ce8725362b1cb14a6a92/website/content/configuration/index.mdx?plain=1#L34-L43
[ewhauser/shuck#1359]: https://github.com/ewhauser/shuck/issues/1359
[ewhauser/shuck#1360]: https://github.com/ewhauser/shuck/issues/1360
[shellcheck-docs]: https://github.com/koalaman/shellcheck/blob/aac0823e6b58f8a499e856e93738082691cbf212/shellcheck.1.md?plain=1#L291-L328
[shfmt-docs]: https://github.com/mvdan/sh/blob/a3f0c75d21d918756fa38de8b5d3429efde7948b/cmd/shfmt/shfmt.1.scd?plain=1#L19-L21
[shuck-user]: https://github.com/ewhauser/shuck/blob/ed4930b2f3483ff9e954ce8725362b1cb14a6a92/crates/shuck-config/src/lib.rs#L2512-L2534
[tombi-docs]: https://github.com/tombi-toml/tombi/blob/8630efc37d2d9fcac2114fc58b6f9c56fc12b265/docs/src/routes/docs/configuration.mdx?plain=1#L10-L27
[ryl-docs]: https://ryl-docs.pages.dev/getting-started/migrating-from-yamllint/#ryl-native-user-global-config
[vale-docs]: https://github.com/vale-cli/vale.sh/blob/ccceb5e80fbc34bc2bdb8ec3f6a594223a4bb356/docs/topics/.vale.ini.md?plain=1#L171-L185
[vale-cli/vale#1212]: https://github.com/vale-cli/vale/issues/1212
[tmux-docs]: https://github.com/tmux/tmux/blob/95a3b63cc1f7ffab8cc47ef0eea945029f262121/tmux.1?plain=1#L9438-L9447
[tmux-default]: https://github.com/tmux/tmux/blob/42374342711adfe3d39bb60d0bb9b45240ed5b06/Makefile.am?plain=1#L14
[tmux-load]: https://github.com/tmux/tmux/blob/92e14631d321c9a34c0b3ac39c7e576c1f4f97bf/cfg.c?plain=1#L113-L114
[tmux-changes]: https://github.com/tmux/tmux/blob/5a820e63b72f05c121441149c72327aeeb16dfa4/CHANGES?plain=1#L1681-L1682
[ghostty-terminfo]: https://ghostty.org/docs/help/terminfo#method-1:-copy-ghostty's-terminfo-entry-to-the-remote-machine
[ghostty-docs]: https://github.com/ghostty-org/website/blob/3755ed6e61b250e994d0e46d55f2a11cb0aa482c/docs/config/index.mdx?plain=1#L36-L52
[cmux-3409]: https://github.com/manaflow-ai/cmux/pull/3409
[cmux-docs]: https://github.com/manaflow-ai/cmux/blob/21dcc2b27b2ed014d723067ed253702e914d97ca/web/app/%5Blocale%5D/(landing)/docs/configuration/page.tsx#L328-L365
[cmux-paths]: https://github.com/manaflow-ai/cmux/blob/21dcc2b27b2ed014d723067ed253702e914d97ca/Sources/KeyboardShortcutSettingsFileStore.swift#L18-L39
[cmux-project]: https://github.com/manaflow-ai/cmux/blob/21dcc2b27b2ed014d723067ed253702e914d97ca/Sources/CmuxConfig.swift#L2109-L2146
[cmux-symlink]: https://github.com/manaflow-ai/cmux/blob/21dcc2b27b2ed014d723067ed253702e914d97ca/Packages/macOS/CmuxSettings/Sources/CmuxSettings/Stores/JSONConfigStore.swift#L366-L371
[rex-config]: https://www.superlogical.com/rex/docs/customize/config
[rex-lua]: https://www.superlogical.com/rex/docs/reference/lua
[worktrunk-docs]: https://github.com/max-sixty/worktrunk/blob/2c04fb3704275aab69237db0bc322e33b3775b6a/docs/src/content/docs/config.md?plain=1#L66-L75
[worktrunk-path]: https://github.com/max-sixty/worktrunk/blob/2c04fb3704275aab69237db0bc322e33b3775b6a/src/config/user/path.rs#L104-L117
[worktrunk-4726]: https://github.com/max-sixty/worktrunk/pull/4726
[git-docs]: https://git-scm.com/docs/git-config/2.50.1#FILES
[git-includes]: https://git-scm.com/docs/git-config/2.50.1#_includes
[LazyVim starter]: https://github.com/LazyVim/starter/tree/803bc181d7c0d6d5eeba9274d9be49b287294d99
[nvim-config]: https://github.com/neovim/neovim/blob/779c36969e31080503be2dfccbcc3f999e289606/runtime/doc/starting.txt?plain=1#L465-L472
[nvim-dirs]: https://github.com/neovim/neovim/blob/779c36969e31080503be2dfccbcc3f999e289606/runtime/doc/starting.txt?plain=1#L1374-L1389
[mise-merge]: https://mise.jdx.dev/dotfiles/edits.html#merge
[vscode-docs]: https://code.visualstudio.com/docs/configure/settings#_user-settingsjson-location
[zsh-docs]: https://github.com/zsh-users/zsh/blob/7e57394d42e20160158364929c7bf68f7969f72b/Doc/Zsh/files.yo#L4-L56
[bash-docs]: https://www.gnu.org/software/bash/manual/html_node/Bash-Startup-Files.html
[vale-ai-tells]: https://github.com/tbhb/vale-ai-tells/tree/v1.37.0
