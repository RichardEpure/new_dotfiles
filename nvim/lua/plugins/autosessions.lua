local is_neovim = require("config.utils").is_neovim
local read_exrc_file = require("config.utils").read_exrc_file

return {
	"rmagatti/auto-session",
	enabled = is_neovim,
	config = function()
		require("auto-session").setup({
			log_level = vim.log.levels.ERROR,
			suppressed_dirs = { "~/", "~/Projects", "~/Downloads", "/" },
			git_use_branch_name = true,
			auto_restore_last_session = false,
			close_filetypes_on_save = { "checkhealth", "no-neck-pain" },
			post_restore_cmds = { read_exrc_file },
		})

		vim.keymap.set("n", "<Leader>fs", [[:AutoSession search<CR>]], { noremap = true, desc = "Find session" })
	end,
}
