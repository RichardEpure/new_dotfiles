local is_neovim = require("config.utils").is_neovim

return {
	"shortcuts/no-neck-pain.nvim",
	version = "*",
	enabled = is_neovim,
	opts = {
		width = 150,
		minSideBufferWidth = 10,
		autocmds = { reloadOnColorSchemeChange = false },
		mappings = {
			enabled = true,
			toggle = "<Leader>nn",
			widthUp = "<Leader>n=",
			widthDown = "<Leader>n-",
			scratchPad = "<Leader>ns",
		},
		buffers = { setNames = true },
		integrations = {
			fyler_finder = { position = "left" },
		},
	},
}
