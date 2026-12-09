local M = {}

-- =====================================================================
-- Excluded files/folders for searches
-- =====================================================================
-- stylua: ignore
M.exclude_finds = {
    -- Node.js & JavaScript/TypeScript
    "node_modules/*",
    -- Python
    "__pycache__/*", "%.pyc", ".venv/*", "venv/*",
    -- Rust
    "target/*",
    -- Go
    "bin/*", "pkg/*",
    -- C, C++, Rust, Zig, Go build artifacts
    "build/*", "dist/*", "*.o", "*.obj", "*.exe", "*.dll", "*.so", "*.dylib", "*.out",
    -- Lua
    ".luarc.json", ".luarc/*",
    -- C#
    "bin/*", "obj/*",
    -- Zig
    "zig-cache/*", "zig-out/*",
    -- Version control
    -- ".git/*",
    ".svn/*",
    -- Common IDE/Editor folders
    ".idea/*", ".vscode/*",
    -- System files
    ".DS_Store", "Thumbs.db",
}

-- =====================================================================
-- Autoformat state helpers (shared by usercmds.lua and snacks.lua)
-- =====================================================================
---@param buf? integer Buffer handle; nil means global autoformat state
---@return boolean
function M.is_autoformat_enabled(buf)
	if buf ~= nil then
		return not vim.b[buf].disable_autoformat
	end
	return not vim.g.disable_autoformat
end

---@param enabled boolean
---@param buf? integer Buffer handle; nil means global autoformat state
function M.set_autoformat(enabled, buf)
	if buf ~= nil then
		vim.b[buf].disable_autoformat = not enabled
	else
		vim.g.disable_autoformat = not enabled
	end
end

---@param buf? integer Buffer handle; nil means global autoformat state
---@param opts? { notify?: boolean }
---@return boolean enabled New autoformat state
function M.toggle_autoformat(buf, opts)
	local enabled = not M.is_autoformat_enabled(buf)
	M.set_autoformat(enabled, buf)
	if not opts or opts.notify ~= false then
		local scope = buf ~= nil and "for Buffer" or "Globally"
		local verb = enabled and "Enabled" or "Disabled"
		vim.notify(string.format("Formatting %s %s!", verb, scope), vim.log.levels.INFO, {
			title = "Toggle Format",
		})
	end
	return enabled
end

-- =====================================================================
-- Homebrew toolchain bootstrap runner (shared by rust.lua and kotlin.lua)
-- =====================================================================
---@param title string Heading printed at the top of the bootstrap terminal
---@param body_lines string[] Shell commands executed after verifying Homebrew exists
function M.brew_bootstrap(title, body_lines)
	local lines = {
		"set -e",
		string.format('echo "== %s =="', title),
		"if ! command -v brew >/dev/null 2>&1; then",
		'  echo "ERROR: Homebrew not found. Install it first: https://brew.sh"',
		"  exit 1",
		"fi",
	}
	vim.list_extend(lines, body_lines)

	vim.cmd("botright 18split | enew")
	vim.bo.bufhidden = "wipe"
	vim.fn.jobstart({ "sh", "-lc", table.concat(lines, "\n") }, { term = true })
	vim.cmd("startinsert")
end

return M
