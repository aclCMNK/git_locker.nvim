-- git_locker/lua/git_locker/ui.lua
-- Interfaz de usuario (menús, notificaciones, colores)

local M = {}
local git = require('git_locker.git')
local config = require('git_locker.config')
local protection = require('git_locker.protection')

-- Color helpers (add after requires)
local function int_to_rgb(n)
  if not n then return nil end
  local r = bit32 and bit32.rshift(bit32.band(n, 0xFF0000),16) or math.floor(n/65536) % 256
  local g = bit32 and bit32.rshift(bit32.band(n, 0x00FF00),8) or math.floor(n/256) % 256
  local b = bit32 and bit32.band(n, 0x0000FF) or n % 256
  return r, g, b
end

local function rgb_to_hex(r,g,b)
  return string.format('#%02x%02x%02x', r, g, b)
end

local function blend_colors(fg_int, bg_int, alpha)
  alpha = alpha or 0.6
  local fr, fg, fb = int_to_rgb(fg_int) or 255, (int_to_rgb(fg_int) and select(2, int_to_rgb(fg_int)) or 255), (int_to_rgb(fg_int) and select(3, int_to_rgb(fg_int)) or 255)
  local br, bgc, bb = int_to_rgb(bg_int) or 0, (int_to_rgb(bg_int) and select(2, int_to_rgb(bg_int)) or 0), (int_to_rgb(bg_int) and select(3, int_to_rgb(bg_int)) or 0)
  local r = math.floor(fr*(1-alpha) + br*alpha + 0.5)
  local g = math.floor(fg*(1-alpha) + bgc*alpha + 0.5)
  local b = math.floor(fb*(1-alpha) + bb*alpha + 0.5)
  return rgb_to_hex(r,g,b)
end

-- Get Normal highlight fg/bg ints (try multiple APIs safely)
local function get_normal_hl()
  local ok, hl = pcall(vim.api.nvim_get_hl_by_name, 'Normal', true)
  if ok and hl then
    return hl.foreground or hl.fg, hl.background or hl.bg
  end
  -- fallback to newer API
  local ok2, hl2 = pcall(vim.api.nvim_get_hl, 0, {name = 'Normal'})
  if ok2 and hl2 then
    return hl2.foreground, hl2.background
  end
  return nil, nil
end

local function ensure_gitlocker_protected_highlight(hex_color)
  if not hex_color then return end
  pcall(vim.cmd, string.format('highlight GitLockerProtected guifg=%s guibg=NONE', hex_color))
end

-- Expose utility functions on M for protection.lua
M.blend_colors = blend_colors
M.get_normal_hl = get_normal_hl
M.ensure_gitlocker_protected_highlight = ensure_gitlocker_protected_highlight

-- Obtiene el directorio raíz del repositorio git para un buffer dado
-- Devuelve nil si el buffer no está asociado a un archivo en un repo git
local function get_buffer_git_root(bufnr)
	bufnr = bufnr or vim.api.nvim_get_current_buf()

	-- Validar buffer
	if not vim.api.nvim_buf_is_valid(bufnr) then
		return nil
	end

 	-- Ignorar buffers especiales
 	local buftype = vim.api.nvim_buf_get_option(bufnr, 'buftype')
 	if buftype ~= '' then
 		return nil
 	end

	local bufname = vim.api.nvim_buf_get_name(bufnr)
	if bufname == '' then
		return nil
	end

	-- Obtener directorio del archivo
	local file_dir = vim.fn.fnamemodify(bufname, ':h')
	if file_dir == '' then
		return nil
	end

	-- Obtener raíz del repo
	return git.get_repo_root(file_dir)
end

-- Aplica el color de fondo
function M.apply_background(color)
	if color == 'NONE' or color == nil then
		vim.cmd('highlight Normal guibg=NONE ctermbg=NONE')
	else
		vim.cmd('highlight Normal guibg=' .. color)
	end
end

-- Muestra notificación
function M.notify(message, level, opts)
	local cfg = config.get()
	if not cfg.show_notifications then
		return
	end

	opts = opts or {}
	opts.title = opts.title or 'Git Locker'

	vim.notify(message, level, opts)
end

-- Muestra el menú principal cuando estás en branch protegida
function M.show_protection_menu(branch, workdir)
	local cfg = config.get()

	local options = {
		'🌿 Crear nueva branch y cambiar a ella',
		'📋 Cambiar a una branch existente',
	}

	if cfg.allow_force_unlock then
		table.insert(options, '🔓 Desbloquear temporalmente (no recomendado)')
	end

	table.insert(options, '↩️ Volver a editor') -- NUEVA OPCIÓN
	table.insert(options, '❌ Cerrar archivo')

    -- Present choices using native vim.ui.select
    vim.ui.select(
        options,
        {
            prompt = string.format('🔒 Estás en "%s" (protegida). ¿Qué querés hacer?', branch),
            format_item = function(item)
                return item
            end,
        },
        function(choice)
            if not choice then
                return
            end

            if choice:match('Crear nueva branch') then
                M.prompt_new_branch(workdir) -- Pasar workdir
            elseif choice:match('Cambiar a una branch') then
                M.prompt_switch_branch(workdir) -- Pasar workdir
            elseif choice:match('Desbloquear temporalmente') then
                M.force_unlock()
            elseif choice:match('Volver a editor') then
                return
            elseif choice:match('Cerrar archivo') then
                vim.cmd('bd')
            end
        end
    )
end

-- Prompt para crear nueva branch
function M.prompt_new_branch(workdir)
	local cfg = config.get()

	-- Primero preguntar el nombre
	vim.ui.input(
		{ prompt = 'Nombre de la nueva branch: ' },
		function(branch_name)
			if not branch_name or branch_name == '' then
				return
			end

			-- Preguntar por prefijo si está configurado como 'ask'
			if cfg.branch_prefix == 'ask' then
				vim.ui.select(
					{ 'feature/', 'bugfix/', 'hotfix/', 'Sin prefijo' },
					{ prompt = '¿Usar prefijo?' },
					function(prefix_choice)
						local prefix = ''
						if prefix_choice and prefix_choice ~= 'Sin prefijo' then
							prefix = prefix_choice
						end

						M.create_and_switch(prefix .. branch_name, workdir) -- Pasar workdir
					end
				)
			else
				local prefix = cfg.branch_prefix or ''
				M.create_and_switch(prefix .. branch_name, workdir) -- Pasar workdir
			end
		end
	)
end

-- Crea y cambia a una branch
function M.create_and_switch(branch_name, workdir)
	local bufnr = vim.api.nvim_get_current_buf()
	local git_root = get_buffer_git_root(bufnr)

	if not git_root then
		M.notify(
			'❌ No se pudo determinar el repositorio git para este buffer',
			vim.log.levels.ERROR
		)
		return
	end

	-- Use provided workdir or fallback to git_root
	local effective_workdir = workdir or git_root

	local success, result = git.create_branch(branch_name, effective_workdir)

	if success then
		M.notify(
			string.format('✅ Branch creada y cambiada a: %s', branch_name),
			vim.log.levels.INFO
		)

		-- Invalidar cache y re-checkear (sin disparar edit)
		git.invalidate_cache()
		require('git_locker.protection').unlock_buffer(vim.api.nvim_get_current_buf(), effective_workdir)

		-- Re-checkear protección en el nuevo contexto
		vim.schedule(function()
			require('git_locker.protection').check_and_protect(vim.api.nvim_get_current_buf())
		end)
	else
		M.notify(
			string.format('❌ Error al crear branch:\n%s', result),
			vim.log.levels.ERROR
		)
	end
end

-- Prompt para cambiar de branch
function M.prompt_switch_branch(workdir)
	local bufnr = vim.api.nvim_get_current_buf()
	local git_root = get_buffer_git_root(bufnr)

	if not git_root then
		M.notify('No se pudo determinar el repositorio git', vim.log.levels.WARN)
		return
	end

	-- Use provided workdir or fallback to git_root
	local effective_workdir = workdir or git_root

	local branches = git.list_branches(effective_workdir)   -- Pasar workdir a list_branches
	local current = git.get_current_branch(effective_workdir) -- Pasar workdir

	if #branches == 0 then
		M.notify('No se encontraron branches', vim.log.levels.WARN)
		return
	end

	-- Filtrar la branch actual y limpiar espacios
	local filtered = {}
	for _, branch in ipairs(branches) do
		local clean = branch:gsub('^%s+', ''):gsub('%s+$', '')
		if clean ~= current then
			table.insert(filtered, clean)
		end
	end

	vim.ui.select(
		filtered,
		{ prompt = 'Cambiar a branch:' },
		function(choice)
			if choice then
				M.switch_to_branch(choice, effective_workdir) -- Pasar workdir
			end
		end
	)
end

-- Cambia a una branch
function M.switch_to_branch(branch, workdir)
	local bufnr = vim.api.nvim_get_current_buf()
	local git_root = get_buffer_git_root(bufnr)

	if not git_root then
		M.notify('No se pudo determinar el repositorio git', vim.log.levels.WARN)
		return
	end

	-- Use provided workdir or fallback to git_root
	local effective_workdir = workdir or git_root

	local success, result = git.checkout_branch(branch, effective_workdir)

	if success then
		M.notify(
			string.format('✅ Cambiado a: %s', branch),
			vim.log.levels.INFO
		)

		-- Invalidar cache y re-checkear (sin disparar edit)
		git.invalidate_cache()
		require('git_locker.protection').unlock_buffer(vim.api.nvim_get_current_buf(), effective_workdir)

		-- Re-checkear protección en el nuevo contexto
		vim.schedule(function()
			require('git_locker.protection').check_and_protect(vim.api.nvim_get_current_buf())
		end)
	else
		M.notify(
			string.format('❌ Error al cambiar de branch:\n%s', result),
			vim.log.levels.ERROR
		)
	end
end

-- Desbloqueo forzado
function M.force_unlock()
	local bufnr = vim.api.nvim_get_current_buf()
	local git_root = get_buffer_git_root(bufnr)

	if not git_root then
		M.notify(
			'⚠️  No se pudo determinar el repositorio git para este buffer',
			vim.log.levels.WARN
		)
		return
	end

	local cfg = config.get()
	protection.unlock_buffer(bufnr, git_root)
	M.apply_background(cfg.colors.warning_bg)

	M.notify(
		'⚠️  PROTECCIÓN DESACTIVADA\n\nEstás editando en una branch protegida.\n¡Tené mucho cuidado!',
		vim.log.levels.WARN
	)
end

-- Muestra el status actual
function M.show_status()
	local status = git.get_status()

	if not status.is_repo then
		M.notify('No estás en un repositorio git', vim.log.levels.INFO)
		return
	end

	local message = string.format(
		'Branch actual: %s\nProtegida: %s',
		status.current_branch or 'desconocida',
		status.is_protected and 'SÍ' or 'NO'
	)

	M.notify(message, vim.log.levels.INFO)
end

return M
