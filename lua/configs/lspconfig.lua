-- TODO: Fix LSP configuration
-- tw:   33757f7
local capabilities = require("blink.cmp").get_lsp_capabilities()

vim.lsp.config("emmet_language_server", {
	filetypes = { "css", "html", "javascript", "javascriptreact", "less", "sass", "scss", "pug", "typescriptreact" },
	init_options = {
		--- @type table<string, string>
		includeLanguages = {},
		--- @type string[]
		excludeLanguages = {},
		--- @type string[]
		extensionsPath = {},
		--- @type table<string, any> [Emmet Docs](https://docs.emmet.io/customization/preferences/)
		preferences = {},
		--- @type boolean Defaults to `true`
		showAbbreviationSuggestions = true,
		--- @type "always" | "never" Defaults to `"always"`
		showExpandedAbbreviation = "always",
		--- @type boolean Defaults to `false`
		showSuggestionsAsSnippets = false,
		--- @type table<string, any> [Emmet Docs](https://docs.emmet.io/customization/syntax-profiles/)
		syntaxProfiles = {},
		--- @type table<string, string> [Emmet Docs](https://docs.emmet.io/customization/snippets/#variables)
		variables = {},
	},
})
vim.lsp.enable("emmet_language_server")

vim.lsp.config("ols", {
	cmd = { "/home/x_x/Programming/probe/odin/ols/ols" },
	capabilities = capabilities,
	init_options = {
		checker_args = "-strict-style -vet",
		enable_hover = true,
		enable_document_symbols = true,
		enable_snippets = true,
		enable_procedure_snippet = true,
		enable_references = true,
		enable_document_highlights = true,
		enable_completion_matching = true,
		enable_auto_import = true,
		enable_semantic_tokens = false,
		enable_inlay_hints_params = true,
		enable_inlay_hints_default_params = false,
	},
})
vim.lsp.enable("ols")

vim.lsp.config("clangd", {
	capabilities = capabilities,
	cmd = {
		"clangd",
		"--background-index",
		"--query-driver=/run/current-system/sw/bin/gcc", -- ← this is the magic line
		"--query-driver=/run/current-system/sw/bin/clang", -- extra safety
	},
})
vim.lsp.enable("clangd")

vim.lsp.config("qmlls", {
	capabilities = capabilities,
	cmd = { "/usr/lib/qt6/bin/qmlls" },
	filetypes = { "qml", "qmljs" },
	root_markers = { ".git", "qmldir", "CMakeLists.txt" },
})
vim.lsp.enable("qmlls")

vim.lsp.config("zls", {
	capabilities = capabilities,
	settings = {
		zls = {
			zig_exe_path = vim.fn.exepath("zig"),
			build_root = vim.loop.cwd(),
			enable_references = false,
		},
	},
})
vim.lsp.enable("zls")

vim.lsp.config("tinymist", {
	settings = {
		formatterMode = "typstyle",
		exportPdf = "onSave",
		semanticTokens = "disable",
	},
})
vim.lsp.enable("tinymist")

vim.lsp.config("wgsl-analyzer", {
	cmd = { "wgsl-analyzer" },
	filetypes = { "wgsl" },
})
vim.lsp.enable("wgsl-analyzer")

vim.lsp.config("omnisharp", {
	capabilities = capabilities,
	filetypes = { "cs", "vb" },
	root_markers = { "*.sln", "*.csproj", ".git" },
	on_attach = function(client)
		if client.name == "omnisharp" then
			client.server_capabilities.semanticTokensProvider = nil
		end
	end,
	settings = {
		FormattingOptions = {
			EnableEditorConfigSupport = true,
			InsertFinalNewLine = true,
			OrganizeImports = true,
			FormatOnType = true,
		},
		RoslynExtensionsOptions = {
			EnableRoslynAnalyzers = true,
			EnableEditorConfigSupport = true,
			EnableImportCompletion = true,
		},
		Sdk = {
			IncludePrereleases = true,
		},
	},
})
-- vim.lsp.enable("omnisharp")  -- disabled: replaced by roslyn.nvim (avoid two C# servers attaching)

-- C# is now served by roslyn.nvim (seblyng/roslyn.nvim), the modern Roslyn LS that
-- replaces OmniSharp. The plugin ships its own lsp/roslyn.lua and calls
-- vim.lsp.enable("roslyn"), so we only extend it here with completion capabilities.
vim.lsp.config("roslyn", {
	capabilities = capabilities,
})

vim.lsp.config("pyright", {
	capabilities = capabilities,
})
vim.lsp.enable("pyright")

vim.lsp.config("gopls", {
	capabilities = capabilities,
	settings = {
		gopls = {
			analyses = {
				unusedparams = true,
			},
			staticcheck = true,
			gofumpt = true,
		},
	},
})
vim.lsp.enable("gopls")

vim.lsp.config("rust_analyzer", {
	capabilities = vim.tbl_deep_extend("force", capabilities, {
		workspace = {
			didChangeWatchedFiles = {
				dynamicRegistration = true,
			},
		},
	}),
	settings = {
		["rust-analyzer"] = {
			rustfmt = {
				enableRangeFormatting = true,
			},
			cargo = {
				allTargets = true,
				extraEnv = { SQLX_OFFLINE = "true" },
			},
			check = {
				command = "clippy",
				allTargets = true,
				workspace = true,
				extraArgs = { "--locked" },
			},
		},
	},
})
vim.lsp.enable("rust_analyzer")

vim.lsp.config("lua_ls", {
	capabilities = capabilities,
	settings = {
		Lua = {
			diagnostics = {
				globals = { 'vim' }
			}
		}
	}
})
vim.lsp.enable("lua_ls")

vim.lsp.config("ts_ls", {
	filetypes = { "javascript", "typescript", "javascriptreact", "typescriptreact" },
	capabilities = capabilities,
	single_file_support = true,
})
vim.lsp.enable("ts_ls")
