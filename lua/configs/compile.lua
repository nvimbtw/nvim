require("compile").setup({
	term_win_name = "CompileTerm",
	term_win_opts = {
		split = "below",
		height = 0.4,
	},
	normal_win_opts = {
		split = "above",
		height = 0.6,
	},
	enter = false,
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
					["q"]    = "require('compile').destroy()",
					["n"]    = "require('compile').next_error()",
					["p"]    = "require('compile').prev_error()",
					["0"]    = "require('compile').first_error()",
					["$"]    = "require('compile').last_error()",
					["<Cr>"] = "compile_goto_code()",
				},
				["t"] = {
					["<CR>"]  = "require('compile').clear_hl()",
					["<C-j>"] = "require('compile.term').send_cmd('')",
				},
			},
		},
	},
})

-- `enter = false` returns focus to whichever window you pressed the key in, so
-- browsing errors from the term keeps you in the term. This one commits: jump to
-- the error nearest the cursor and land in the code window.
-- Global because the plugin runs its keymap strings through `load()`.
function _G.compile_goto_code()
	local compile = require("compile")
	if not compile.highlight.has_warnings() then
		return
	end
	compile.nearest_error()
	vim.api.nvim_set_current_win(require("compile.utils").get_normal_win())
end

-- Command to run per filetype, from wherever the terminal already is.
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

local function smart_compile()
	-- `:Compile <cmd>` pins a command for this buffer and wins over the table.
	local cmd = vim.b.compile_cmd or compilers[vim.bo.filetype] or require("compile").opts.cmds.default
	cmd = cmd:gsub("%%f", vim.fn.shellescape(vim.fn.expand("%:p")))
	require("compile").compile(cmd)
end

vim.keymap.set("n", "<localleader>cc", smart_compile, {
	desc = "Smart compile",
	silent = true,
})

-- `:Compile cargo test` pins a command for this buffer; bare `:Compile` clears it.
vim.api.nvim_create_user_command("Compile", function(args)
	vim.b.compile_cmd = args.args ~= "" and args.args or nil
	smart_compile()
end, { nargs = "*", desc = "Set and run a buffer-local compile command" })
