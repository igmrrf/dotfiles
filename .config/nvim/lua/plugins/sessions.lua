-- Sessions are resession.nvim, not `:mksession`. It writes its own JSON, which
-- is what makes *tab-scoped* sessions possible: `save_tab()` snapshots a single
-- tabpage (layout, buffers, tab cwd) and `load(name, { reset = false })`
-- restores it into one tab without touching the rest of the editor. A mksession
-- file starts with `silent only` + `silent tabonly`, so it can only ever
-- replace the whole editor -- see lua/projects.lua, which builds one-tab-per-
-- project on top of this.
--
-- Saving is driven from lua/projects.lua on VimLeavePre, which writes one
-- session per project tab this instance owns plus one for the whole editor --
-- so a project you are only visiting in a tab keeps the state it has from its
-- own folder.
return {
	"stevearc/resession.nvim",
	lazy = false,
	priority = 1000,
    -- stylua: ignore
	keys = {
		{ "<leader>qs", function() require("projects").load_instance() end, desc = "Restore session (current dir)" },
		{ "<leader>qS", function() require("projects").load_saved() end, desc = "Select / search session" },
		{ "<leader>ql", function() require("projects").load_saved(true) end, desc = "Restore last session" },
		{ "<leader>qw", function() require("projects").save_all({ notify = true }) end, desc = "Save sessions now" },
		{ "<leader>qd", function() require("projects").detach() end, desc = "Don't save current session on exit" },
	},
	opts = {
		-- lua/projects.lua does the saving: resession's autosave can only ever
		-- keep one *kind* of session attached (whole-editor or tab-scoped,
		-- never both), and this config wants a session per project tab as well
		-- as one for the whole editor
		autosave = { enabled = false },
		-- scope.nvim ships a resession extension: it round-trips the
		-- tab -> buffer map so a restored session keeps each tab's hidden
		-- buffers instead of collapsing them to whatever was visible
		extensions = { scope = {} },
		-- resession's default filter only keeps *listed* buffers, but scope.nvim
		-- lists exactly one tab's buffers at a time -- so a whole-editor session
		-- would capture whichever tab happened to be current and silently drop
		-- every other tab's buffers and window layout. Real files only: "acwrite"
		-- buffers (oil://, fugitive://) come back as blank pages, because the
		-- plugin that renders them is lazy-loaded and never sees the restore.
		buf_filter = function(bufnr)
			return vim.bo[bufnr].buftype == "" and vim.api.nvim_buf_get_name(bufnr) ~= ""
		end,
		-- Without this a tab-scoped session sweeps in every listed buffer in
		-- the editor -- including other projects' -- because the default
		-- filter returns true for everything. Buffers shown in the tab's own
		-- windows are always included regardless.
		tab_buf_filter = function(tabpage, bufnr)
			if not vim.api.nvim_tabpage_is_valid(tabpage) then
				return false
			end
			local ok, dir = pcall(vim.fn.getcwd, -1, vim.api.nvim_tabpage_get_number(tabpage))
			local name = vim.api.nvim_buf_get_name(bufnr)
			if not ok or dir == "" or name == "" then
				return false
			end
			return vim.startswith(vim.fs.normalize(name), vim.fs.normalize(dir) .. "/")
		end,
	},
	config = function(_, opts)
		local resession = require("resession")
		local scope_session = require("scope_session")
		resession.setup(opts)

		-- Patched from hooks: scope.nvim is not on the runtimepath yet here.
		resession.add_hook("pre_save", scope_session.patch_resession_extension)
		resession.add_hook("pre_load", scope_session.patch_resession_extension)
	end,
}
