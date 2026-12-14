# Editor workspace

Neovim starts in Files with two full-window tab pages: Files and Compile.
Files passed to `nvim` stay in the first tab. The top tab bar follows Marble's
light/dark palette, with a transparent row. Codex is available on demand through
its plugin commands and shortcuts; it has no reserved tab and does not start
automatically.

Codex launches with `--dangerously-bypass-approvals-and-sandbox`: command approval
prompts and Codex's sandbox are disabled, giving it your user's system access.
This applies to sessions launched by this Neovim plugin. Restart Neovim to apply
it to a new Codex process. The flag was verified against the installed CLI and
[OpenAI's CLI documentation](https://learn.chatgpt.com/docs/developer-commands?surface=cli).

The leader is Space. Tab shortcuts work in Normal mode; while typing in a terminal,
press Ctrl-F first. Escape goes directly to Codex to cancel; it has no Neovim
terminal mapping or double-tap delay. Ctrl-Space remains available to tmux, and
Alt shortcuts are left to the window manager. Press `i` to resume typing.

| Key | Action |
| --- | --- |
| Ctrl-F (terminal mode) | Return to Normal mode without sending a key to Codex |
| Space 1 | Files |
| Space 2 / Space cj | Compile output |
| Space ao | Open Codex on demand |
| Space hm | Mark the current file with Harpoon |
| Space ha | Harpoon menu |
| Space h1–h4 | Jump to a marked file in tab 1 |
| Space hn / Space hp | Next / previous marked file |
| Space hr | Remove the current file's mark |
| Space e / Space ff | Find project files |
| Space fg | Search project text |
| Space cc | Compile using the file tab's command and working directory |
| Space cn / Space cp | Next / previous compiler error in tab 1 |
| Space cf / Space cl | First / last compiler error |
| Space cr | Stop compilation and clear output |

Harpoon manages files, while tab shortcuts select work areas. File pickers and
Harpoon open into tab 1.
Neogit can open its own tab; Enter on a changed file or expanded hunk opens that
file at the selected change in tab 1, preserving the compile output in tab 2.
Use Space q or `:qa` to quit the whole workspace, with unsaved-change protection;
`:q` closes only the current window/tab.
The workspace shortcuts recreate a closed work area when needed.

Compilation leaves focus in tab 1 and sends **Compile sent**, then
**Compile succeeded** or **Compile failed (exit N)** through Snacks notifications.
Completion preserves your focus if you switch tabs while it runs. The tab label
also shows running/success/failed. A second compile while one is running is
ignored with a notification; stop it first with Space cr to restart.

`:Compile cargo test` pins and runs a command for the current file in tab 1.
Bare `:Compile` clears that override and runs the filetype default. `%f` expands
to the file's quoted absolute path. Commands use your configured shell and the
file tab's working directory (`:cd`, `:tcd`, and `:lcd` are respected).
Files are not saved automatically. Existing `run` defaults remain, so success
arrives when the launched program exits; long-running servers stay "running".

In compile output, Enter jumps to an error, `n`/`p` navigate errors, `c` recompiles,
`r` stops/clears output, and `q` returns to files. Press `i` to interact with a
running program; Ctrl-F returns to Normal mode.

Codex's existing prompt, include-file, and send-selection mappings remain
Space ap, Space ai, and visual Space ay. Its process survives tab switches.

Codex also has access to this editor's LSP servers through a local MCP server
named `nvim_lsp`. Open Codex through the plugin to use the bridge, then type
`/mcp` in Codex to check the connection. For example, ask:

> Use nvim_lsp to check diagnostics in /path/to/file.lua and find references
> to the greet function.

The `status` tool lists file paths and attached servers; it does not expose the
cursor, so include the function name or file/line in your request. Available
tools are `status`, `read_buffer`, `diagnostics`, `hover`, `definition`,
`type_definition`, `implementation`, `references`, `document_symbols`, and
`workspace_symbols`. The language server must support the requested operation.
For example, your current ZLS configuration disables references.

Queries use the existing Neovim LSP clients and include unsaved buffer changes.
Files that are not loaded are loaded in the background using your normal LSP
configuration. Clean buffers pick up disk edits; modified buffers retain your
unsaved text. The bridge does not edit or save files. Diagnostics are the
editor's cached results and may lag behind an edit while a server analyzes it.
If a server is still starting, retry; `:LspInfo` shows attachment problems.

Each Neovim instance gets a separate local socket. The MCP configuration is
passed only to Codex launched here, without changing `~/.codex/config.toml`.
The bridge requires Neovim 0.11+ and uses a second headless Neovim process as
the MCP adapter; no Node/Python packages or additional language servers are
needed. This uses Codex's documented [MCP stdio support](https://learn.chatgpt.com/docs/extend/mcp?surface=cli).

The bridge lives in `lua/codex_lsp.lua` and `scripts/codex-lsp-mcp.lua`.
Its integration check uses the installed Lua language server and makes no
model/API requests:

```sh
nvim --headless -u NONE -i NONE -l tests/codex-lsp.lua
```

To verify that the installed Codex discovers all ten MCP tools, without starting
a model turn:

```sh
nvim --headless -u NONE -i NONE -l tests/codex-lsp-codex.lua
```

The layout adapter is in `lua/workspace.lua`; compilation integration is in
`lua/configs/compile.lua`. These use the installed plugins' lifecycle events and
parser APIs. After upgrading either plugin, run the integration check:

```sh
nvim --headless -u NONE -i NONE -l tests/workspace.lua
```

The check verifies startup, file navigation, and compilation without starting Codex or making API calls.
