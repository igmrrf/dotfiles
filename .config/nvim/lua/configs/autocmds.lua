-- Auto Commands
local function augroup(name)
	return vim.api.nvim_create_augroup("igmrrf" .. name, { clear = true })
end
-- resize splits if window got resized
vim.api.nvim_create_autocmd({ "VimResized" }, {
	group = augroup("resize_splits"),
	callback = function()
		local current_tab = vim.fn.tabpagenr()
		vim.cmd("tabdo wincmd =")
		vim.cmd("tabnext " .. current_tab)
	end,
})

vim.api.nvim_create_autocmd("FileType", {
	group = augroup("typescript"),
	pattern = { "javascript", "typescript", "json", "html", "css" },
	callback = function()
		vim.opt_local.tabstop = 2
		vim.opt_local.shiftwidth = 2
	end,
})

-- Set filetype-specific settings
vim.api.nvim_create_autocmd("FileType", {
	group = augroup("indent_4"),
	pattern = { "lua", "python", "kotlin" },
	callback = function()
		vim.opt_local.tabstop = 4
		vim.opt_local.shiftwidth = 4
	end,
})

-- Highlight on yank
vim.api.nvim_create_autocmd("TextYankPost", {
	group = augroup("highlight_yank"),
	callback = function()
		vim.highlight.on_yank()
	end,
})

-- close some filetypes with <q>
vim.api.nvim_create_autocmd("FileType", {
	group = augroup("close_with_q"),
	pattern = {
		"PlenaryTestPopup",
		"help",
		"lspinfo",
		"notify",
		"qf",
		"spectre_panel",
		"startuptime",
		"tsplayground",
		"neotest-output",
		"checkhealth",
		"neotest-summary",
		"neotest-output-panel",
		"grug-far",
	},
	callback = function(event)
		vim.bo[event.buf].buflisted = false
		vim.keymap.set("n", "q", "<cmd>close<cr>", { buffer = event.buf, silent = true })
	end,
})

-- Return to last edit position when opening files
vim.api.nvim_create_autocmd("BufReadPost", {
	group = augroup("last_position"),
	desc = "Restore cursor position on file open",
	callback = function(event)
		-- Don't restore cursor in git commits or special non-file buffers
		if vim.bo[event.buf].filetype == "gitcommit" or vim.bo[event.buf].buftype ~= "" then
			return
		end

		-- Get the mark from the specific buffer that triggered the event
		local mark = vim.api.nvim_buf_get_mark(event.buf, '"')
		local lcount = vim.api.nvim_buf_line_count(event.buf)

		if mark[1] > 0 and mark[1] <= lcount then
			pcall(vim.api.nvim_win_set_cursor, 0, mark)
			-- Use synchronous normal command instead of asynchronous feedkeys
			vim.cmd("normal! zvzz")
		end
	end,
})

-- Auto create dir when saving a file, in case some intermediate directory does not exist
vim.api.nvim_create_autocmd({ "BufWritePre" }, {
	group = augroup("auto_create_dir"),
	callback = function(event)
		if event.match:match("^%w%w+:[\\/][\\/]") then
			return
		end
		local file = vim.uv.fs_realpath(event.match) or event.match
		vim.fn.mkdir(vim.fn.fnamemodify(file, ":p:h"), "p")
	end,
})

-- make it easier to close man-files when opened inline
vim.api.nvim_create_autocmd("FileType", {
	group = augroup("man_unlisted"),
	pattern = { "man" },
	callback = function(event)
		vim.bo[event.buf].buflisted = false
	end,
})

-- wrap and check for spell in text filetypes
vim.api.nvim_create_autocmd("FileType", {
	group = augroup("wrap_spell"),
	pattern = { "gitcommit", "markdown" },
	callback = function()
		vim.opt_local.wrap = true
		vim.opt_local.spell = true
		vim.opt_local.conceallevel = 2 -- Crucial for Obsidian plugin UI to work nicely
	end,
})

-- Fix conceallevel for json files
vim.api.nvim_create_autocmd({ "FileType" }, {
	group = augroup("json_conceal"),
	pattern = { "json", "jsonc", "json5" },
	callback = function()
		vim.opt_local.conceallevel = 0
	end,
})

-- Check if we need to reload the file when it changed
vim.api.nvim_create_autocmd({ "FocusGained", "TermClose", "TermLeave" }, {
	group = augroup("checktime"),
	callback = function()
		if vim.o.buftype ~= "nofile" then
			vim.cmd("checktime")
		end
	end,
})

vim.api.nvim_create_autocmd("BufWritePost", {
	group = vim.api.nvim_create_augroup("SnacksWriteNotifier", { clear = true }),
	callback = function(ev)
		local file = vim.fn.fnamemodify(ev.match, ":~")
		local lines = vim.api.nvim_buf_line_count(ev.buf)
		local bytes = vim.fn.getfsize(ev.match)

		-- Format bytes to a human-readable string if needed, or keep it simple
		local msg = string.format('"%s" %dL, %dB written', file, lines, bytes)

		vim.notify(msg, vim.log.levels.INFO, { title = "File Saved" })
	end,
})
-- LSP Progress Notification Handler (routes workspace loading percentages to Snacks toast notifications)
---@class LspProgressParams
---@field token? string|number
---@field value? { kind?: string, title?: string, message?: string, percentage?: number }

vim.api.nvim_create_autocmd("LspProgress", {
	group = augroup("lsp_progress"),
	---@param ev {data: {client_id: integer, params: LspProgressParams}}
	callback = function(ev)
		local val = ev.data and ev.data.params and ev.data.params.value
		if not val then
			return
		end

		local client = vim.lsp.get_client_by_id(ev.data.client_id)
		local client_name = client and client.name or "LSP"

		local spinner = { "⠋", "⠙", "⠹", "⠸", "⠼", "⠴", "⠦", "⠧", "⠇", "⠏" }
		local msg = val.message or ""
		local percentage = val.percentage and string.format(" (%d%%)", val.percentage) or ""
		local title = val.title or "Loading workspace"
		local text = title .. (msg ~= "" and (": " .. msg) or "") .. percentage

		local is_done = val.kind == "end"
		if is_done then
			text = title .. " complete"
		end

		local ok, Snacks = pcall(require, "snacks")
		if ok and Snacks.notifier then
			Snacks.notifier.notify(text, vim.log.levels.INFO, {
				id = "lsp_progress_" .. ev.data.client_id .. "_" .. (ev.data.params.token or "main"),
				title = client_name,
				opts = function(notif)
					notif.icon = is_done and "✓ " or spinner[math.floor(vim.uv.hrtime() / (1e6 * 80)) % #spinner + 1]
				end,
			})
		end
	end,
})

vim.api.nvim_create_autocmd({ "RecordingEnter", "RecordingLeave" }, {
	group = augroup("macro_recording"),
	callback = function()
		local lualine = package.loaded["lualine"]
		if lualine then
			-- Wait for a moment to allow Neovim to update the recording state
			vim.defer_fn(function()
				lualine.refresh()
			end, 50)
		end
	end,
})

-- Terminal Navigation
vim.api.nvim_create_autocmd("TermOpen", {
	group = augroup("_term_nav"),
	callback = function(event)
		local opts = { buffer = event.buf, silent = true }
		local function move_terminal(cmd)
			return function()
				local buf = vim.api.nvim_get_current_buf()
				local win = vim.api.nvim_get_current_win()
				if vim.api.nvim_win_get_config(win).relative ~= "" then
					vim.api.nvim_win_close(win, false)
				end
				vim.cmd(cmd)
				vim.api.nvim_win_set_buf(0, buf)
			end
		end

		-- stylua: ignore
		vim.keymap.set({ "n" }, "<C-,>", move_terminal("split"), vim.tbl_extend("force", opts, { desc = "Move terminal to horizontal split" }))
		vim.keymap.set(
			{ "t", "n" },
			"<C-.>",
			move_terminal("vsplit"),
			vim.tbl_extend("force", opts, { desc = "Move terminal to vertical split" })
		)
		vim.keymap.set(
			{ "t", "n" },
			"<C-t>",
			move_terminal("tabnew"),
			vim.tbl_extend("force", opts, { desc = "Move terminal to new tab" })
		)
	end,
})

-- LSP-aware rename in netrw buffers
vim.api.nvim_create_autocmd("FileType", {
	pattern = { "netrw" },
	group = vim.api.nvim_create_augroup("NetrwOnRename", { clear = true }),
	callback = function()
		vim.keymap.set("n", "R", function()
			local original_file_path = vim.b.netrw_curdir .. "/" .. vim.fn["netrw#Call"]("NetrwGetWord")
			vim.ui.input({ prompt = "Move/rename to:", default = original_file_path }, function(target_file_path)
				if target_file_path and target_file_path ~= "" then
					local file_exists = vim.uv.fs_access(target_file_path, "W")
					if not file_exists then
						vim.uv.fs_rename(original_file_path, target_file_path)
						local ok, snacks = pcall(require, "snacks")
						if ok and snacks.rename then
							snacks.rename.on_rename_file(original_file_path, target_file_path)
						end
					else
						vim.notify("File '" .. target_file_path .. "' already exists! Skipping...", vim.log.levels.ERROR)
					end
					vim.cmd(":Ex " .. vim.b.netrw_curdir)
				end
			end)
		end, { remap = true, buffer = true })
	end,
})
