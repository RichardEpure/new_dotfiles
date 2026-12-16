local is_neovim = require("config.utils").is_neovim

return {
	"folke/sidekick.nvim",
	enabled = is_neovim,
	lazy = false,
	init = function()
		-- DiffBandit can reuse a buffer that already has a suggestion on screen.
		vim.api.nvim_create_autocmd("User", {
			pattern = { "DiffBanditSessionOpen", "DiffBanditFileChanged" },
			callback = function()
				require("sidekick").clear()
			end,
		})
		vim.api.nvim_create_autocmd("TabEnter", {
			callback = function()
				local diffbandit = package.loaded["diffbandit"]
				if diffbandit and diffbandit.has_session() then
					require("sidekick").clear()
				end
			end,
		})
	end,
	opts = {
		nes = {
			enabled = function(buf)
				local diffbandit = package.loaded["diffbandit"]
				return not (diffbandit and diffbandit.is_running({ panel = true }) and diffbandit.owns_buffer(buf))
			end,
			diff = {
				inline = "chars",
			},
		},
		cli = {
			enabled = true,
			mux = {
				backend = "zellij",
				enabled = false,
			},
		},
	},
	keys = {
		-- Tab completion managed by blink.cmp
		{
			"<Tab>",
			function()
				-- try to jump to the next edit suggestion
				-- if there is a next edit, jump to it, otherwise apply it if any
				if not require("sidekick").nes_jump_or_apply() then
					return "<Tab>" -- fallback to normal tab
				end
			end,
			expr = true,
			desc = "Goto/Apply Next Edit Suggestion",
		},
		{
			"<c-.>",
			function()
				require("sidekick.cli").toggle()
			end,
			desc = "Sidekick Toggle",
			mode = { "n", "t", "i", "x" },
		},
		{
			"<leader>va",
			function()
				require("sidekick.cli").toggle()
			end,
			desc = "Sidekick Toggle CLI",
		},
		{
			"<leader>vs",
			function()
				require("sidekick.cli").select()
			end,
			-- Or to select only installed tools:
			-- require("sidekick.cli").select({ filter = { installed = true } })
			desc = "Select CLI",
		},
		{
			"<leader>vd",
			function()
				require("sidekick.cli").close()
			end,
			desc = "Detach a CLI Session",
		},
		{
			"<leader>vt",
			function()
				require("sidekick.cli").send({ msg = "{this}" })
			end,
			mode = { "x", "n" },
			desc = "Send This",
		},
		{
			"<leader>vf",
			function()
				require("sidekick.cli").send({ msg = "{file}" })
			end,
			desc = "Send File",
		},
		{
			"<leader>vv",
			function()
				require("sidekick.cli").send({ msg = "{selection}" })
			end,
			mode = { "x" },
			desc = "Send Visual Selection",
		},
		{
			"<leader>vp",
			function()
				require("sidekick.cli").prompt()
			end,
			mode = { "n", "x" },
			desc = "Sidekick Select Prompt",
		},
		{
			"<leader>vc",
			function()
				require("sidekick.cli").toggle({ name = "gemini", focus = true })
			end,
			desc = "Sidekick Toggle Gemini",
		},
		{
			"<leader>vz",
			function()
				require("sidekick.nes").update()
			end,
			desc = "Sidekick NES Update Suggestions",
		},
	},
}
