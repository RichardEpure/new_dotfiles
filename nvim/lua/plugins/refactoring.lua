local function operator(key, mode, desc, action)
	return { "<leader>r" .. key, action, mode = mode, desc = desc, expr = true }
end

local function inline(action)
	return function()
		for _, method in ipairs({ "textDocument/definition", "textDocument/references" }) do
			if #vim.lsp.get_clients({ bufnr = 0, method = method }) == 0 then
				vim.notify("Inlining requires an LSP with definitions and references", vim.log.levels.WARN)
				return ""
			end
		end
		return require("refactoring")[action]()
	end
end

local function print_variable(location)
	return function()
		local motion = vim.fn.mode() == "n" and "iw" or ""
		return require("refactoring.debug").print_var({ output_location = location }) .. motion
	end
end

return {
	"ThePrimeagen/refactoring.nvim",
	dependencies = { "nvim-treesitter/nvim-treesitter-textobjects" },
	keys = {
		operator("e", { "n", "x" }, "Extract function", function()
			return require("refactoring").extract_func()
		end),
		operator("f", { "n", "x" }, "Extract function to file", function()
			return require("refactoring").extract_func_to_file()
		end),
		operator("E", { "n", "x" }, "Extract variable", function()
			return require("refactoring").extract_var()
		end),
		operator("I", "n", "Inline function", inline("inline_func")),
		operator("i", { "n", "x" }, "Inline variable", inline("inline_var")),
		operator("b", "n", "Extract block", function()
			return require("refactoring").extract_func() .. "<Plug>(RefactorBlock)"
		end),
		operator("bf", "n", "Extract block to file", function()
			return require("refactoring").extract_func_to_file() .. "<Plug>(RefactorBlock)"
		end),
		operator("p", "n", "Print location below", function()
			return require("refactoring.debug").print_loc({ output_location = "below" })
		end),
		operator("P", "n", "Print location above", function()
			return require("refactoring.debug").print_loc({ output_location = "above" })
		end),
		operator("v", { "n", "x" }, "Print variable below", print_variable("below")),
		operator("V", { "n", "x" }, "Print variable above", print_variable("above")),
		operator("c", { "n", "x" }, "Remove debug prints", function()
			local selection = vim.fn.mode() == "n" and "ggVG" or ""
			return selection .. require("refactoring.debug").cleanup({ restore_view = true })
		end),
	},
	config = function()
		vim.keymap.set("o", "<Plug>(RefactorBlock)", function()
			require("nvim-treesitter-textobjects.select").select_textobject("@block.inner", "textobjects")
		end)
	end,
}
