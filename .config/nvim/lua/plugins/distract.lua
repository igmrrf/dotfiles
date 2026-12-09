local function frame_range(last_frame)
	local frames = {}
	for i = 0, last_frame do
		frames[#frames + 1] = i
	end
	return frames
end

local function make_gif_cat_asset(spec)
	local frames = frame_range(spec.last_frame)
	return {
		name = spec.name,
		asset_type = "sprite",
		spritesheet = {
			path = spec.path,
			frame_width = spec.frame_width,
			frame_height = spec.frame_height,
		},
		initial_state = "idle",
		states = {
			idle = {
				animation = { frames = { 0 }, fps = 1.0, loop_anim = true },
				physics = { target_vx = 0.0, wrap_mode = "clamp" },
				transitions = {
					on_event = { typing = "run", moving = "walk" },
				},
			},
			walk = {
				animation = { frames = frames, fps = spec.walk_fps, loop_anim = true },
				physics = { target_vx = spec.walk_vx, wrap_mode = "bounce" },
				transitions = {
					on_event = { typing = "run", idle = "idle" },
					timeout_ms = 4000,
					on_timeout = "idle",
				},
			},
			run = {
				animation = { frames = frames, fps = spec.run_fps, loop_anim = true },
				physics = { target_vx = spec.run_vx, wrap_mode = "bounce" },
				transitions = {
					timeout_ms = 1500,
					on_timeout = "walk",
					on_event = { idle = "idle" },
				},
			},
		},
	}
end

---@param name string
---@param opts? { y?: integer, row_offset?: integer, col_ratio?: number, z?: integer, render?: table }
local function spawn_entity(name, opts)
	opts = opts or {}
	return function()
		local distract = require("distract")
		if opts.render then
			distract.set_render(opts.render)
		end
		if not distract.is_running() then
			distract.start()
		end
		local y = opts.y or math.max(0, vim.o.lines - (opts.row_offset or 4))
		local x = math.floor(vim.o.columns * (opts.col_ratio or 0.1))
		distract.spawn(name, { x = x, y = y, z = opts.z or -4 })
	end
end

local RENDER_3D = { mode = "3d", voxel_max_width = 16, voxel_depth = 4, yaw_degrees = 22.0 }

return {
	"igmrrf/distract.nvim",
	-- Lazy load on command invocation or keys
	cmd = {
		"DistractStart",
		"DistractStop",
		"DistractToggle",
		"DistractSpawn",
		"DistractAction",
		"DistractClear",
		"DistractStatus",
		"DistractBackend",
		"DistractBuild",
		"DistractRender",
	},
	config = function(_, opts)
		require("distract").setup(opts)
	end,
	opts = {
		backend = "overlay",
		fps = 30,
		idle_timeout_ms = 5000,
		debounce_ms = 50,
		position = {
			anchor = "bottom",
			ground = "screen",
			parallax = { per_unit = 0.1, min = 0.075, max = 0.5 },
		},
		render = {
			mode = "2d",
			voxel_max_width = 16,
			voxel_depth = 4,
			yaw_degrees = 22.0,
		},
		assets = {
			gif_cat = make_gif_cat_asset({
				name = "gif_cat",
				path = "~/Desktop/tmp/distract.nvim/assets/cat_walking_1.gif",
				frame_width = 20,
				frame_height = 15,
				last_frame = 14,
				walk_fps = 6.0,
				walk_vx = 0.5,
				run_fps = 12.0,
				run_vx = 1.1,
			}),
			gif_cat_2 = make_gif_cat_asset({
				name = "gif_cat_2",
				path = "~/Desktop/tmp/distract.nvim/assets/cat_walking_2.gif",
				frame_width = 24,
				frame_height = 14,
				last_frame = 31,
				walk_fps = 8.0,
				walk_vx = 0.6,
				run_fps = 16.0,
				run_vx = 1.2,
			}),
		},
	},
	-- Keymaps managed directly by pack.nvim
	keys = {
		{ "<leader>Dc", spawn_entity("cat"), desc = "Distract: Spawn Cat (Compact Floor)" },
		{ "<leader>Dr", spawn_entity("crab"), desc = "Distract: Spawn Crab (Compact Floor)" },
		{ "<leader>Ds", spawn_entity("sun", { y = 2, col_ratio = 0.8 }), desc = "Distract: Spawn Sun (Compact Sky)" },
		{ "<leader>Dg", spawn_entity("gif_cat", { z = -3 }), desc = "Distract: Spawn GIF Cat 1 (Compact Floor)" },
		{ "<leader>DG", spawn_entity("gif_cat_2", { z = -3 }), desc = "Distract: Spawn GIF Cat 2 (Compact Floor)" },
		{ "<leader>DW", spawn_entity("cat_walking"), desc = "Distract: Spawn Cat Walking (Compact Floor)" },
		{
			"<leader>D3",
			function()
				local distract = require("distract")
				local current_render = distract.get_render()
				local next_mode = (current_render.mode == "3d") and "2d" or "3d"
				distract.set_render({ mode = next_mode, voxel_max_width = 16, voxel_depth = 4 })
				if not distract.is_running() then
					distract.start()
				end
				vim.notify(string.format("[Distract] Render mode switched to '%s'", next_mode), vim.log.levels.INFO)
			end,
			desc = "Distract: Toggle 2D/3D Render Engine",
		},
		{
			"<leader>D3s",
			spawn_entity("cat", { render = RENDER_3D }),
			desc = "Distract: Render 3D Sprite (Compact)",
		},
		{ "<leader>Dk", spawn_entity("gudong", { z = -5 }), desc = "Distract: Spawn Gudong (Compact Codex Pet)" },
		{ "<leader>Dki", spawn_entity("iris", { z = -5 }), desc = "Distract: Spawn Iris (Compact Codex Pet)" },
		{
			"<leader>Dkm",
			spawn_entity("minty", { row_offset = 10, z = -5 }),
			desc = "Distract: Spawn Minty (Compact Codex Pet)",
		},
		{
			"<leader>D3k",
			spawn_entity("gudong", { z = -5, render = RENDER_3D }),
			desc = "Distract: Render 3D Gudong (Compact Codex Pet)",
		},
		{ "<leader>Dj", "<cmd>DistractAction jump cat<cr>", desc = "Distract: Cat Jump" },
		{ "<leader>Dp", "<cmd>DistractAction clip crab<cr>", desc = "Distract: Crab Clip Claws" },
		{ "<leader>DS", "<cmd>DistractAction eclipse sun<cr>", desc = "Distract: Solar Eclipse" },
		{ "<leader>Dkw", "<cmd>DistractAction wave gudong<cr>", desc = "Distract: Gudong Wave" },
		{ "<leader>Dkj", "<cmd>DistractAction jump gudong<cr>", desc = "Distract: Gudong Jump" },
		{ "<leader>Dkr", "<cmd>DistractAction review gudong<cr>", desc = "Distract: Gudong Review" },
		{ "<leader>Dkf", "<cmd>DistractAction fail gudong<cr>", desc = "Distract: Gudong Fail" },
		{ "<leader>Dx", "<cmd>DistractClear<cr>", desc = "Distract: Clear Entities" },
		{ "<leader>Dt", "<cmd>DistractToggle<cr>", desc = "Distract: Toggle Engine" },
		{ "<leader>D?", "<cmd>DistractStatus<cr>", desc = "Distract: Entity Status" },
		{ "<leader>DR", "<cmd>DistractRender<cr>", desc = "Distract: Query Render Settings" },
		{ "<leader>Dbh", "<cmd>DistractBackend halfblock<cr>", desc = "Distract: Backend Halfblock" },
		{ "<leader>Dbo", "<cmd>DistractBackend overlay<cr>", desc = "Distract: Backend Overlay" },
		{
			"<leader>DB",
			function()
				local distract = require("distract")
				local current = distract.get_backend()
				local next_backend = (current == "halfblock") and "overlay" or "halfblock"
				distract.set_backend(next_backend)
			end,
			desc = "Distract: Toggle Backend",
		},
		{ "<leader>Db", "<cmd>DistractBackend<cr>", desc = "Distract: Query Backend" },
	},
}
