local M = {}
local compile = require("compile")
local workspace = require("workspace")
local term = compile.term
local build_tab
local active_job, generation, build_cwd = nil, 0, nil

compile.setup({
	term_win_name = "CompileTerm",
	term_win_opts = {
		split = "below",
		height = 0.4,
	},
	normal_win_opts = {
		split = "above",
		height = 0.6,
	},
	enter = true,
	highlight_under_cursor = {
		enabled = true,
		timeout_term = 500,
		timeout_normal = 200,
	},
	cmds = {
		default = "make -k",
	},
	patterns = {
		rust      = { "(%S+%.%a+):(%d+):(%d+)", "123" },
		csharp    = { "(%S+%.%a+)%((%d+),(%d+)%)", "123" },
		odin      = { "(%S+%.odin)%((%d+):(%d+)%)", "123" },
		odin_unix = { "(%S+%.odin):(%d+):(%d+)", "123" },
		Makefile  = { "%[(%S+):(%d+):.+%]", "12" },
	},
	colors = {
		file = "WarningMsg",
		row  = "CursorLineNr",
		col  = "CursorLineNr",
	},
	keys = {
		global = {
			["n"] = {
				-- deliberately NO <localleader>cc here
				["<localleader>cn"] = "require('compile').next_error()",
				["<localleader>cp"] = "require('compile').prev_error()",
				["<localleader>cl"] = "require('compile').last_error()",
				["<localleader>cf"] = "require('compile').first_error()",
				["<localleader>cj"] = "require('compile').term.jump_to()",
			},
		},
		term = {
			-- keep the rest of the term keys if you want them
			global = {
				["n"] = {
					["<localleader>cr"] = "require('compile').clear()",
					["<localleader>cq"] = "require('compile').destroy()",
				},
			},
			buffer = {
				["n"] = {
					["r"]    = "require('compile').clear()",
					["c"]    = "require('compile').compile()",
					["q"]    = "require('workspace').go('files')",
					["n"]    = "require('compile').next_error()",
					["p"]    = "require('compile').prev_error()",
					["0"]    = "require('compile').first_error()",
					["$"]    = "require('compile').last_error()",
					["<Cr>"] = "require('compile').nearest_error()",
				},
				["t"] = {
					["<CR>"]  = "require('compile').clear_hl()",
					["<C-j>"] = "require('compile.term').send_cmd('')",
				},
			},
		},
	},
})

-- Buffer lifecycle and output keymaps belong to this adapter. In particular,
-- the upstream BufDelete hook would remove our persistent clear/stop shortcuts.
vim.api.nvim_clear_autocmds({ group = "Compile" })

-- Command to run per filetype, in the file tab's working directory.
-- `%f` is replaced by the current file's path.
local compilers = {
	odin   = "odin run . -error-pos-style:unix",
	rust   = "cargo run",
	c      = "make -k",
	cpp    = "make -k",
	cs     = "dotnet run",
	go     = "go run .",
	zig    = "zig build run",
	python = "python %f",
	lua    = "lua %f",
}

local function notify(message, level)
	vim.notify(message, level or vim.log.levels.INFO, { title = "Compile" })
end

-- Keep compile.nvim's parser and navigation; own placement and process lifetime
-- here. A terminal job per invocation gives the command's actual exit status.
function term.show()
	term.state.win = workspace.win("compile")
	local buf = vim.api.nvim_buf_is_valid(term.state.buf) and term.state.buf or workspace.placeholder("compile")
	vim.api.nvim_win_set_buf(term.state.win, buf)
end

term.jump_to = function() workspace.go("compile") end
term.hide = function() workspace.go("files") end
term.toggle = function()
	workspace.go(vim.api.nvim_get_current_tabpage() == workspace.tabs.compile and "files" or "compile")
end

function M.clear()
	generation = generation + 1
	if active_job then vim.fn.jobstop(active_job) end
	active_job = nil
	compile.highlight.clear_hl_warning()
	if vim.api.nvim_buf_is_valid(term.state.buf) then
		vim.api.nvim_buf_delete(term.state.buf, { force = true })
	end
	term.state.buf, term.state.channel, term.state.last_line = -1, -1, 0
	term.show()
	workspace.set_build_status("idle")
end

term.destroy = M.clear
compile.clear = M.clear
compile.destroy = function() M.clear(); workspace.go("files") end

local function bind_output(buf)
	-- The upstream BufCreate hook fires before state.buf has been assigned.
	local mappings = {
		c = function() M.run() end, r = M.clear, q = function() workspace.go("files") end,
		n = compile.next_error, p = compile.prev_error,
		["0"] = compile.first_error, ["$"] = compile.last_error,
		["<CR>"] = compile.nearest_error,
	}
	for key, callback in pairs(mappings) do
		vim.keymap.set("n", key, callback, { buffer = buf, silent = true })
	end
end

function M.run(command)
	workspace.go("files")
	if active_job then
		notify("Compile already running · <leader>2 to view or <leader>cr to stop", vim.log.levels.WARN)
		return
	end
	local source = vim.api.nvim_get_current_buf()
	command = command or vim.b[source].compile_cmd or compilers[vim.bo[source].filetype] or compile.opts.cmds.default
	local file = vim.api.nvim_buf_get_name(source)
	command = command:gsub("%%f", function() return vim.fn.shellescape(file) end)
	build_cwd = vim.fn.getcwd()
	build_tab = vim.api.nvim_get_current_tabpage()
	M.clear()
	local run = generation
	local buf = vim.api.nvim_create_buf(false, true)
	term.state.buf = buf
	term.state.last_line = 0
	vim.bo[buf].bufhidden = "hide"
	term.show()
	bind_output(buf)
	term.attach_event()
	local ok, job = pcall(vim.api.nvim_buf_call, buf, function()
		-- String commands use Neovim's configured shell (Nushell here).
		return vim.fn.jobstart(command, {
			term = true, cwd = build_cwd,
			on_exit = function(_, code)
				vim.schedule(function()
					if run ~= generation then return end
					active_job = nil
					if vim.env.TMUX_PANE and #vim.api.nvim_list_uis() > 0 then
						vim.system({ "python3", vim.fn.expand("~/.config/quickshell/tools/review.py"), "build",
							vim.env.TMUX_PANE, vim.v.servername, tostring(run), tostring(code), build_cwd,
							vim.api.nvim_get_current_tabpage() == workspace.tabs.compile and "output" or "files" })
					end
					workspace.set_build_status(code == 0 and "success" or "failed")
					notify(code == 0 and "Compile succeeded" or ("Compile failed (exit " .. code .. ")"),
						code == 0 and vim.log.levels.INFO or vim.log.levels.ERROR)
				end)
			end,
		})
	end)
	if not ok or job <= 0 then
		workspace.set_build_status("failed")
		notify("Compile failed to start: " .. tostring(job), vim.log.levels.ERROR)
		return
	end
	active_job = job
	term.state.channel = job
	vim.api.nvim_buf_set_name(buf, "CompileTerm")
	workspace.set_build_status("running")
	notify("Compile sent: " .. command)
end

compile.compile = M.run

-- Error paths are relative to the build's cwd. Buffer APIs handle filenames
-- with spaces and Ex metacharacters, and preserve any unsaved source buffer.
function compile.goto_error()
	local item = compile.highlight.get_current_warning()
	if not item then return end
	if build_tab and vim.api.nvim_tabpage_is_valid(build_tab) then vim.api.nvim_set_current_tabpage(build_tab) end
	workspace.go("files")
	local path = item.file.val
	if not vim.startswith(path, "/") then path = vim.fs.joinpath(build_cwd or vim.fn.getcwd(), path) end
	local buf = vim.fn.bufadd(path)
	vim.fn.bufload(buf)
	vim.bo[buf].buflisted = true
	vim.api.nvim_win_set_buf(0, buf)
	local row = math.max(1, math.min(item.row.val, vim.api.nvim_buf_line_count(buf)))
	local line = vim.api.nvim_buf_get_lines(buf, row - 1, row, false)[1] or ""
	vim.api.nvim_win_set_cursor(0, { row, math.max(0, math.min(item.col.val - 1, #line)) })
	term.show()
	vim.api.nvim_win_set_cursor(term.state.win, { item.file.pos[1][1] + 1, item.file.pos[1][2] })
end

vim.keymap.set("n", "<localleader>cc", function() M.run() end, { desc = "Compile in background" })
vim.keymap.set("n", "<localleader>cr", M.clear, { desc = "Clear/stop compile" })
vim.keymap.set("n", "<localleader>cq", compile.destroy, { desc = "Clear compile and return to files" })

-- `:Compile cargo test` pins a command for this buffer; bare `:Compile` clears it.
vim.api.nvim_create_user_command("Compile", function(args)
	workspace.go("files")
	vim.b.compile_cmd = args.args ~= "" and args.args or nil
	M.run()
end, { nargs = "*", desc = "Set and run a buffer-local compile command" })

function M.review_failure(run)
	if generation ~= run then return 0 end
	workspace.go("compile")
	if compile.highlight.has_warnings() then compile.first_error() end
	return 1
end

return M
