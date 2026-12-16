local is_neovim = require("config.utils").is_neovim

return {
	"chomosuke/typst-preview.nvim",
	enabled = is_neovim,
	ft = "typst",
	version = "1.*",
	opts = function()
		local tinymist = vim.fn.exepath("tinymist")
		if vim.fn.has("win32") == 1 and vim.env.MASON and tinymist:lower():match("%.cmd$") then
			-- Stop the server itself, not just Mason's Windows command wrapper.
			tinymist = vim.fn.globpath(vim.env.MASON .. "/packages/tinymist", "tinymist*.exe", false, true)[1]
		end
		return { dependencies_bin = { tinymist = tinymist ~= "" and tinymist or nil } }
	end,
}
