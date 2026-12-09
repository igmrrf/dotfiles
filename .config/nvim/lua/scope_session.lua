-- Adapter isolating all direct access to `scope.core` internals and the
-- `resession.extensions.scope` monkey-patch shared by sessions.lua and projects.lua.
local M = {}

--- Patch scope.nvim's resession extension to key its tab -> buffer map by tab
--- order instead of sparse tabpage handles.
function M.patch_resession_extension()
	local ok, ext = pcall(require, "resession.extensions.scope")
	if not ok or ext._tab_ordered then
		return
	end
	local core = require("scope.core")
	local utils = require("scope.utils")
	ext._tab_ordered = true
	-- resession aliases `on_load` over `on_post_load` when it first
	-- resolves the extension, which would put the broken half back
	ext.on_load = nil

	ext.on_save = function()
		core.revalidate() -- refresh the current tab, which is only cached on TabLeave
		local cache = {}
		for i, tab in ipairs(vim.api.nvim_list_tabpages()) do
			cache[i] = utils.get_buffer_names(core.cache[tab] or {})
		end
		return { state = vim.json.encode({ cache = cache }) }
	end

	ext.on_post_load = function(data)
		local state = vim.json.decode(data.state)
		-- resolve against the buffers resession just restored; `badd`-ing the
		-- missing ones (what scope.nvim does) breaks on paths with spaces
		local by_name = {}
		for _, buf in ipairs(vim.api.nvim_list_bufs()) do
			by_name[vim.api.nvim_buf_get_name(buf)] = buf
			vim.bo[buf].buflisted = false
		end
		core.cache = {}
		for i, tab in ipairs(vim.api.nvim_list_tabpages()) do
			local bufs = {}
			for _, name in ipairs(state.cache[i] or {}) do
				if by_name[name] then
					bufs[#bufs + 1] = by_name[name]
				end
			end
			core.cache[tab] = bufs
		end
		core.last_tab = vim.api.nvim_get_current_tabpage()
		core.on_tab_enter() -- list the buffers belonging to the tab we landed on
	end
end

--- Temporarily mark a tab's cached scope buffers as listed while running `fn`,
--- then restore them to unlisted. Does not revalidate first because VimLeavePre
--- stops firing TabEnter/TabLeave.
---@param tab integer
---@param fn fun()
function M.with_tab_buffers_listed(tab, fn)
	local relist = {}
	local ok, core = pcall(require, "scope.core")
	if ok then
		for _, buf in ipairs(core.cache[tab] or {}) do
			if vim.api.nvim_buf_is_valid(buf) and not vim.bo[buf].buflisted then
				relist[#relist + 1] = buf
				vim.bo[buf].buflisted = true
			end
		end
	end
	pcall(fn)
	for _, buf in ipairs(relist) do
		if vim.api.nvim_buf_is_valid(buf) then
			vim.bo[buf].buflisted = false
		end
	end
end

--- Return a set of buffers referenced in scope.nvim's cache for tabs other than `tab`.
---@param tab integer
---@return table<integer, boolean>
function M.buffers_in_other_tabs(tab)
	local elsewhere = {}
	local ok, core = pcall(require, "scope.core")
	if ok then
		for other, bufs in pairs(core.cache) do
			if other ~= tab then
				for _, buf in ipairs(bufs) do
					elsewhere[buf] = true
				end
			end
		end
	end
	return elsewhere
end

return M
