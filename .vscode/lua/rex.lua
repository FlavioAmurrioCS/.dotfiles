---@meta
-- Type stubs for Rex's Lua API, so the Lua language server (sumneko.lua) can
-- complete and check `.config/rex/init.lua`. Rex ships none; these follow
-- https://www.superlogical.com/rex/docs/reference/lua and are never loaded by Rex.

---@class Rex.Ctx
---@field session_id? string
---@field block_id? string
---@field client_id? string
---@field origin? string "key", "event", "timer", the palette and so on.
---@field server? string

---@class Rex.KeyEvent
---@field keybinding string The key that was pressed.
---@field prefix? string[] The keys before it, for a sequence.

---@class Rex.Binding
---@field key string The key or sequence, without its mode.
---@field mode? string
---@field action? string
---@field fn? fun(ctx: Rex.Ctx, ev: Rex.KeyEvent): boolean?
---@field args? table
---@field source string Where it was bound, such as `keys.lua:3`.

---@class Rex.Mode
---@field name string
---@field exclusive boolean
---@field source string

---@class Rex.ActionSpec
---@field name string Lowercase letters, digits and underscores.
---@field title string Shown in the command palette.
---@field run fun(ctx: Rex.Ctx, args: table): any Its return value is the action's result.
---@field description? string
---@field category? string Palette group. Defaults to `Actions`.
---@field keywords? string Extra words for search.
---@field args? table<string, string>|table Types (`string`, `number`, `integer`, `boolean`, `object`, `array`, `any`; `?` suffix = optional) or a JSON Schema.
---@field repeats? boolean Run again while the key is held.

---@class Rex.HostSpec
---@field label string
---@field endpoints? string[] Tried in order.
---@field endpoint? string A single address, in place of `endpoints`.
---@field id? string A stable ID, kept when the host is renamed.
---@field icon? string

---@alias Rex.UiReason "cancelled"|"timeout"|"no_client"|"unsupported"|"busy"|"failed"

---@class Rex.UiInputOpts
---@field title string
---@field placeholder? string
---@field value? string
---@field confirm? string
---@field timeout? number Seconds. Defaults to 300, at most 3600.

---@class Rex.UiItem
---@field id string
---@field title? string
---@field subtitle? string
---@field icon? string
---@field detail? string
---@field selected? boolean Only with `multiple`.

---@class Rex.UiPickOpts: Rex.UiInputOpts
---@field items (string|Rex.UiItem)[] At most 2,000.
---@field multiple? boolean The result is then a list of ids.
---@field allow_other? boolean Typed text comes back as `{ text = "..." }`.

---@class Rex.Layout

---@class Rex.TerminalOptions
---@field command? string[]
---@field shell? string `none` runs `command` directly.
---@field cwd? string
---@field initial_input? string
---@field exit? { on_completion: boolean }

---@class Rex.ExecOpts
---@field cwd? string
---@field env? table<string, string|false>
---@field clear_env? boolean
---@field stdin? string|boolean A string to write, or `true` (start only) to keep it open.
---@field timeout? number Seconds until SIGTERM.
---@field stdout? false|fun(chunk: string) `false` discards; a function (start only) streams.
---@field stderr? false|fun(chunk: string)
---@field text? boolean
---@field detach? boolean Start only: outlive the work that started it.

---@class Rex.ExecResult
---@field code integer `-1` if a signal ended it.
---@field signal? string
---@field stdout string
---@field stderr string
---@field timed_out boolean
---@field ok boolean

---@class Rex.ExecHandle
---@field pid integer
local ExecHandle = {}
---@param seconds? number
---@return Rex.ExecResult|nil, string?
function ExecHandle:wait(seconds) end
---@param data string
---@return true|nil, string?
function ExecHandle:write(data) end
function ExecHandle:close_stdin() end
---@param signal? string|integer
function ExecHandle:kill(signal) end
---@return boolean
function ExecHandle:running() end

---@class Rex.SessionExecOpts
---@field cwd? string
---@field block? string|Rex.BlockHandle Start in the working directory of this terminal.
---@field env? table<string, string|false>
---@field interactive? boolean Also read interactive startup files.
---@field timeout? number Seconds. Defaults to 10.
---@field max_bytes? integer

---@class Rex.SessionExecResult
---@field code integer
---@field output string
---@field timed_out boolean
---@field truncated boolean
---@field ok boolean

---@class Rex.Exec
---@overload fun(argv: string[], opts?: Rex.ExecOpts): Rex.ExecResult|nil, string?
local Exec = {}
---Starts a command without waiting.
---@param argv string[]
---@param opts? Rex.ExecOpts
---@return Rex.ExecHandle|nil, string?
function Exec.start(argv, opts) end
---Runs a command on the session's host, in a hidden terminal. Not in Rex 1.0.1: nil there.
---@param argv string[]
---@param opts? Rex.SessionExecOpts
---@return Rex.SessionExecResult|nil, string?
function Exec.session(argv, opts) end

---@alias Rex.CallFn fun(args?: table): table|nil, string?

---Session methods; `session_id` is filled in. `rex api describe session.<name>` gives arguments.
---@class Rex.Session
---@field view Rex.CallFn
---@field list_blocks Rex.CallFn
---@field list_clients Rex.CallFn
---@field describe_block Rex.CallFn
---@field new_window Rex.CallFn
---@field new_split Rex.CallFn
---@field new_block Rex.CallFn
---@field new_layer Rex.CallFn
---@field close_window Rex.CallFn
---@field close_layer Rex.CallFn
---@field move_block Rex.CallFn
---@field swap_blocks Rex.CallFn
---@field detach_block Rex.CallFn
---@field float_block Rex.CallFn
---@field zoom_block Rex.CallFn
---@field resize_pane Rex.CallFn
---@field resize_layer Rex.CallFn
---@field set_layer_state Rex.CallFn
---@field raise_layer Rex.CallFn
---@field lower_layer Rex.CallFn
---@field move_window Rex.CallFn
---@field focus_block Rex.CallFn
---@field focus_window Rex.CallFn
---@field focus_direction Rex.CallFn
---@field focus_next_pane Rex.CallFn
---@field focus_previous_pane Rex.CallFn
---@field focus_next_window Rex.CallFn
---@field focus_previous_window Rex.CallFn
---@field set_label Rex.CallFn
---@field set_window_label Rex.CallFn
---@field set_block_label Rex.CallFn
---@field own_block Rex.CallFn
---@field disown_block Rex.CallFn
---@field attach Rex.CallFn Scripts only.
---@field detach Rex.CallFn Scripts only.
---@field help Rex.CallFn
---@field [string] Rex.CallFn

---Client methods; `client_id` is filled in from `ctx.client_id`.
---@class Rex.Client
---@field perform Rex.CallFn
---@field inspect Rex.CallFn
---@field set_label Rex.CallFn
---@field undo_close Rex.CallFn
---@field [string] Rex.CallFn
local Client = {}
---Asks the client to perform one of its own actions, such as `pane.zoom`.
---@param name string
---@param args? table
function Client.queue(name, args) end

---@class Rex.BlockHandle
---@field id string
---@field session_id string
---@field [string] fun(self: Rex.BlockHandle, args?: table): table|nil, string?
local BlockHandle = {}
---@param args? table
function BlockHandle:close(args) end
---@param ev table
---@return boolean
function BlockHandle:event(ev) end
---@param name string
---@param args? table
---@return table|nil, string?
function BlockHandle:call(name, args) end

---@class Rex.Block
---@overload fun(target?: string, creator?: string): Rex.BlockHandle|nil, string?
local Block = {}
---Calls a method on a block, such as `com.superlogical.terminal` `title`.
---@param creator string
---@param method string
---@param args? table
---@return table|nil, string?
function Block.call(creator, method, args) end

---@class Rex.Timer
local Timer = {}
function Timer:cancel() end
---@return boolean
function Timer:active() end

---@class Rex.Matcher

---@class Rex.MatchOpts
---@field prefix? string

---@class Rex.Server
---@field session Rex.Session
---@field block Rex.Block
---@field call fun(method: string, args?: table): table|nil, string?

---@class Rex
---@field session Rex.Session
---@field client Rex.Client
---@field block Rex.Block
---@field exec Rex.Exec
---@field args? table Scripts (`rex do`) only.
---@field session_id? string Scripts only.
---@field block_id? string Scripts only.
---@field client_id? string Scripts only.
rex = {}

-- Key bindings ---------------------------------------------------------------

---Binds a key, sequence (`ctrl+b>c`) or `mode/key` to an action or a function.
---A function returns `true` to mark the key handled; not allowed in a mode.
---@param key string
---@param action string
---@param args? table
---@overload fun(key: string, fn: fun(ctx: Rex.Ctx, ev: Rex.KeyEvent): boolean?)
function rex.bind(key, action, args) end

---Removes a key's bindings, in this file and in the client's defaults.
---@param key string|Rex.Binding|{ mode: string }
---@param target? string|function
---@return integer removed
function rex.unbind(key, target) end

---Declares a key mode.
---@param name string
---@param options? { exclusive?: boolean }
function rex.mode(name, options) end

---@param filter? { key?: string, mode?: string, action?: string }
---@return Rex.Binding[]
function rex.bindings(filter) end

---@return Rex.Mode[]
function rex.modes() end

-- Actions --------------------------------------------------------------------

---Defines an action for the palette, key bindings and `rex do`.
---@param spec Rex.ActionSpec
function rex.action(spec) end

---Runs an action and returns its result.
---@param name string
---@param args? table
---@return any result, string? err
function rex.invoke(name, args) end

-- Custom UI ------------------------------------------------------------------

rex.ui = {}

---Asks for a line of text in the command palette. Only inside an action.
---@param opts Rex.UiInputOpts
---@return string|nil text, Rex.UiReason? reason, string? detail
function rex.ui.input(opts) end

---Shows a list in the command palette and returns the chosen id.
---@param opts Rex.UiPickOpts
---@return string|string[]|{ text: string }|nil id, Rex.UiReason? reason, string? detail
function rex.ui.pick(opts) end

-- Calling Rex ----------------------------------------------------------------

---Calls any server method by its full name. Fills in no IDs.
---@param method string
---@param args? table
---@return table|nil, string?
function rex.call(method, args) end

rex.layout = {}

---@param spec { flavor: string, options?: Rex.TerminalOptions|table }
---@return Rex.Layout
function rex.layout.block(spec) end

---@param ratio number Share given to `a`, 0 to 1.
---@param a Rex.Layout
---@param b Rex.Layout
---@return Rex.Layout
function rex.layout.horizontal(ratio, a, b) end

---@param ratio number Share given to `a`, 0 to 1.
---@param a Rex.Layout
---@param b Rex.Layout
---@return Rex.Layout
function rex.layout.vertical(ratio, a, b) end

-- Hosts and settings ---------------------------------------------------------

---Declares another Rex server you connect to. Config file only.
---@param spec Rex.HostSpec
function rex.host(spec) end

---@return string[]
function rex.servers() end

---@param label string
---@return Rex.Server
function rex.server(label) end

---Sets a setting, such as `resume.trust.claude.dir`. Only while the file loads.
---@param key string
---@param value boolean|number|string|table
function rex.set(key, value) end

---Matchers for resume rules.
---@class Rex.Match
---@field uuid Rex.Matcher|fun(opts?: Rex.MatchOpts): Rex.Matcher
---@field id Rex.Matcher|fun(opts?: Rex.MatchOpts): Rex.Matcher
---@field name Rex.Matcher|fun(opts?: Rex.MatchOpts): Rex.Matcher
---@field any Rex.Matcher Only with `detect = true`.
---@field under fun(dir: string): Rex.Matcher
rex.match = {}

-- Other ----------------------------------------------------------------------

rex.json = {}

---@param value any
---@param opts? { indent?: boolean }
---@return string|nil, string?
function rex.json.encode(value, opts) end

---@param text string
---@return any, string?
function rex.json.decode(text) end

---Writes a log message. No effect in the config file.
---@param level "debug"|"info"|"warn"|"error"
---@param message string
---@overload fun(message: string)
function rex.log(level, message) end

-- Scripts only (`rex do`); nil in the config file ----------------------------

---@param event string
---@param fn fun(ctx: Rex.Ctx, ev: table)
function rex.on(event, fn) end

---@param event string
---@param filter? table|fun(ev: table, ctx: Rex.Ctx): boolean
---@param timeout? number
---@return table|nil ev, Rex.Ctx|string ctx_or_timeout
function rex.wait(event, filter, timeout) end

---@param seconds number
function rex.sleep(seconds) end

---@param code? integer
function rex.stop(code) end

---@param seconds number
---@param fn fun(ctx: Rex.Ctx)
---@return Rex.Timer
function rex.after(seconds, fn) end

---@param seconds number
---@param fn fun(ctx: Rex.Ctx)
---@return Rex.Timer
function rex.every(seconds, fn) end
