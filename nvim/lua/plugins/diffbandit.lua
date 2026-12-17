local is_neovim = require("config.utils").is_neovim

-- DiffBandit needs the expanded key to restore the buffer's Gitsigns mapping.
local toggle_stage = vim.g.mapleader .. "-"

local function compare_branch()
	local root, err = require("diffbandit.git").root()
	if not root then
		return vim.notify(err, vim.log.levels.WARN)
	end
	require("snacks").picker.git_branches({
		title = "Compare working tree against",
		cwd = root,
		all = true,
		win = { input = { keys = { ["<c-a>"] = false, ["<c-x>"] = false } } },
		transform = function(item)
			return not item.current
		end,
		confirm = function(picker, item)
			picker:close()
			if item and item.branch then
				-- One ref compares the editable working tree against the merge base.
				local _, open_err = require("diffbandit").launch({ "compare", item.branch }, { cwd = root })
				if open_err then
					vim.notify(open_err, vim.log.levels.WARN)
				end
			end
		end,
	})
end

-- DiffBandit scans every LSP config on both WinEnter and BufEnter. Let
-- Neovim's FileType handlers attach enabled servers to editable panes instead.
local function ensure_filetype(buf, filetype)
	if not (buf and vim.api.nvim_buf_is_valid(buf) and filetype and filetype ~= "") then
		return
	end
	local opts = vim.bo[buf]
	if opts.buftype == "" and opts.filetype == "" then
		opts.filetype = filetype
	end
end

-- Rendering is buffer-local, but the editor and diff can show the same file.
-- Remember the global setting only for buffers we disable, so a subsequent
-- :RenderMarkdown disable still takes effect when we return to the editor.
local function sync_markdown(win)
	local markdown = package.loaded["render-markdown"]
	local buf = vim.api.nvim_win_get_buf(win)
	if not markdown or vim.bo[buf].filetype ~= "markdown" then
		return
	end

	local previous = vim.b[buf].diffbandit_markdown_global
	if vim.w[win].diffbandit_window then
		if markdown.get(buf) then
			vim.b[buf].diffbandit_markdown_global = markdown.get()
			vim.api.nvim_win_call(win, markdown.buf_disable)
		end
	elseif previous ~= nil then
		vim.b[buf].diffbandit_markdown_global = nil
		if previous == markdown.get() then
			vim.api.nvim_win_call(win, markdown.buf_enable)
		end
	end
end

-- The gutters are real splits. Entering one makes DiffBandit redirect focus
-- on the next event-loop tick, even when we're moving away from the diff.
local function map_focus(session, buf, key, target, mode)
	session:set_buffer_keymap(mode or "n", buf, key, function()
		local win = target
		if type(target) == "function" then
			win = target()
		end
		if win and vim.api.nvim_win_is_valid(win) then
			vim.api.nvim_set_current_win(win)
		end
	end, { silent = true })
end

local function map_panel_return(session)
	local buf = vim.api.nvim_get_current_buf()
	if vim.w.sidekick_cli then
		map_focus(session, buf, "<C-H>", session.right_win)
		map_focus(session, buf, "<C-H>", session.right_win, "t")
	elseif session.panel and buf == session.panel.nav_buf then
		map_focus(session, buf, "<C-L>", session.left_win)
	end
end

local function map_navigation(session)
	map_focus(session, session.left_buf, "<C-L>", session.right_win)
	map_focus(session, session.right_buf, "<C-H>", session.left_win)
	map_focus(session, session.left_buf, "<C-H>", function()
		return session.panel and session.panel.nav_win
	end)
	map_focus(session, session.right_buf, "<C-L>", function()
		for _, win in ipairs(vim.api.nvim_tabpage_list_wins(session.tabpage)) do
			if vim.w[win].sidekick_cli then
				return win
			end
		end
	end)
	-- Switching files from the panel clears its mappings without re-entering it.
	map_panel_return(session)
end

local function setup_tabs()
	local api = vim.api
	local group = api.nvim_create_augroup("DiffBanditTabs", { clear = true })
	local sessions = require("diffbandit.state").sessions
	local last_editor

	-- DiffBandit marks its windows after the initial BufWinEnter.
	local function sync_tab()
		for _, win in ipairs(api.nvim_tabpage_list_wins(0)) do
			sync_markdown(win)
		end
	end
	api.nvim_create_autocmd("User", { group = group, pattern = "DiffBanditSessionOpen", callback = sync_tab })
	api.nvim_create_autocmd("TabEnter", { group = group, callback = sync_tab })
	api.nvim_create_autocmd("BufWinEnter", {
		group = group,
		callback = function()
			sync_markdown(api.nvim_get_current_win())
		end,
	})

	-- Both side panels can be opened after the diff's mappings are installed.
	api.nvim_create_autocmd("WinEnter", {
		group = group,
		callback = function()
			local session = sessions[api.nvim_get_current_tabpage()]
			if session and session.kind == "diff" and not session.disposed then
				map_panel_return(session)
			end
		end,
	})

	-- Let DiffBandit resolve the working-tree path and matching line for gf.
	api.nvim_create_user_command("DiffBanditEdit", function(args)
		local editor_win = vim.t.diffbandit_editor_win or last_editor
		if editor_win and api.nvim_win_is_valid(editor_win) then
			api.nvim_set_current_win(editor_win)
		else
			vim.cmd.tabnew()
		end
		-- :edit would reload the file if the editor already shows it.
		local buf = vim.fn.bufnr(args.args)
		if buf == -1 then
			vim.cmd.edit(vim.fn.fnameescape(args.args))
		elseif buf ~= api.nvim_get_current_buf() then
			api.nvim_set_current_buf(buf)
		end
	end, { nargs = 1, complete = "file" })

	-- Gitsigns can attach after DiffBandit has already backed up the mappings.
	api.nvim_create_autocmd("User", {
		group = group,
		pattern = "GitSignsUpdate",
		callback = function(ev)
			local session = sessions[api.nvim_get_current_tabpage()]
			local buf = ev.data and ev.data.buffer
			if session and buf and (buf == session.right_buf or buf == session.left_buf) then
				require("diffbandit.util.keymaps").reassert(session, buf)
			end
		end,
	})

	api.nvim_create_autocmd("User", {
		group = group,
		pattern = "DiffBanditSessionOpen",
		callback = function(ev)
			if ev.data.kind ~= "diff" then
				return
			end
			local session = sessions[ev.data.tabpage]
			vim.t[session.tabpage].diffbandit_editor_win = last_editor

			-- The editable pane shares its buffer with the editor. Background
			-- re-diffs after typing or saving also try to reinstall its mappings.
			local setup_keymaps = session.setup_keymaps
			session.setup_keymaps = function(self)
				if self.tabpage == api.nvim_get_current_tabpage() then
					setup_keymaps(self)
					map_navigation(self)
				end
			end
			map_navigation(session)
			local wins = api.nvim_tabpage_list_wins(session.tabpage)
			for _, ns in ipairs({ session.ns, session.active_ns, session.extmark_ns }) do
				api.nvim__ns_set(ns, { wins = wins })
			end
		end,
	})

	api.nvim_create_autocmd({ "TabLeave", "TabEnter" }, {
		group = group,
		callback = function(ev)
			local session = sessions[api.nvim_get_current_tabpage()]
			if session and session.kind == "diff" and not session.disposed then
				if ev.event == "TabLeave" then
					session:clear_keymaps()
				else
					session:setup_keymaps()
				end
			elseif ev.event == "TabLeave" and not session then
				-- A review opened from the log leaves focus in its split.
				local win = vim.bo.buftype == "" and api.nvim_get_current_win() or vim.fn.win_getid(vim.fn.winnr("#"))
				if api.nvim_win_is_valid(win) and vim.bo[api.nvim_win_get_buf(win)].buftype == "" then
					last_editor = win
				end
			end
		end,
	})
end

return {
	"CoreyKaylor/diffbandit.nvim",
	enabled = is_neovim,
	cmd = { "DiffBandit", "DiffBanditLaunch" },
	keys = {
		{ "<leader>gdo", "<cmd>DiffBandit git<CR>", desc = "Open Git diff", silent = true },
		{ "<leader>gdh", "<cmd>DiffBandit log<CR>", desc = "Git history", silent = true },
		{ "<leader>gdb", compare_branch, desc = "Compare against branch" },
		{ "<leader>gdp", "<cmd>DiffBandit pr<CR>", desc = "Browse GitHub pull requests", silent = true },
	},
	opts = {
		navigation = { open_file_cmd = "DiffBanditEdit" },
		actions = {
			keys = {
				toggle_stage = toggle_stage,
				-- Leave g> and g< available for syntax selection in editable diffs.
				apply_left_others = false,
				apply_right_others = false,
			},
		},
		git = {
			file_keys = { next = "<Tab>", prev = "<S-Tab>" },
			log = { keys = { focus_diff = false, focus_panel = "<leader>e" } },
			panel = {
				preview_on_cursor = false,
				keys = {
					focus_panel = false,
					toggle_panel = "<leader>e",
					toggle_stage = toggle_stage,
					toggle_amend = "<leader>gda",
				},
			},
		},
		merge = { keys = { focus_panel = false, toggle_panel = "<leader>e" } },
		folder = { keys = { toggle_expand = false } }, -- Use za instead of Space.
	},
	config = function(_, opts)
		require("diffbandit").setup(opts)
		require("diffbandit.util.document").ensure_language_features = ensure_filetype
		setup_tabs()
	end,
}
