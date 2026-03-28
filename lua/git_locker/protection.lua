-- git_locker/lua/git_locker/protection.lua
-- Lógica de protección de buffers

local M = {}
local git = require('git_locker.git')
local config = require('git_locker.config')

-- Estado de protección del buffer actual
M.buffer_state = {}

-- Flag para trackear si el menú ya se mostró para un buffer
local menu_shown = {}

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

-- Verifica y protege el buffer si es necesario
function M.check_and_protect()
  local cfg = config.get()
  
  if not cfg.auto_check then
    return
  end
  
  local bufnr = vim.api.nvim_get_current_buf()
  
  -- Validar que el buffer actual es válido y es un archivo
  if not vim.api.nvim_buf_is_valid(bufnr) then
    return
  end
  
  local buftype = vim.api.nvim_buf_get_option(bufnr, 'buftype')
  if buftype ~= '' then
    return  -- Ignorar buffers especiales
  end
  
  local bufname = vim.api.nvim_buf_get_name(bufnr)
  if bufname == '' then
    return  -- Ignorar buffers sin nombre
  end
  
  -- OBTENER EL DIRECTORIO DEL ARCHIVO ACTUAL
  local file_dir = vim.fn.fnamemodify(bufname, ':h')
  if file_dir == '' then
    return  -- No se pudo obtener el directorio
  end
  
  -- OBTENER LA RAÍZ DEL REPO GIT
  local git_root = git.get_repo_root(file_dir)
  if not git_root then
    return  -- No es un repo git, no hacer nada
  end
  
  local branch = git.get_current_branch(git_root)
  local is_protected = git.is_protected_branch(git_root)
  
  if is_protected then
    M.protect_buffer(branch, cfg.protection_level, bufnr, git_root)
  else
    M.unlock_buffer(bufnr, git_root)
  end
end

-- Protege el buffer especificado (o el actual si no se especifica)
-- Si se especifica workdir, usa ese contexto para operaciones de git
function M.protect_buffer(branch, level, bufnr, workdir)
  local cfg = config.get()
  level = level or cfg.protection_level
  bufnr = bufnr or vim.api.nvim_get_current_buf()
  workdir = workdir or vim.fn.getcwd()
  
  -- GUARD: Si ya está protegido con el mismo nivel, no hacer nada
  if M.buffer_state[bufnr] and 
     M.buffer_state[bufnr].protected and 
     M.buffer_state[bufnr].branch == branch and
     M.buffer_state[bufnr].level == level then
    return  -- Ya está protegido correctamente, salir
  end
  
  -- Marcar buffer como protegido
  M.buffer_state[bufnr] = {
    protected = true,
    branch = branch,
    level = level,
  }
  
  if level == 'strict' then
    -- Bloqueo completo
    vim.api.nvim_buf_set_option(bufnr, 'readonly', true)
    vim.api.nvim_buf_set_option(bufnr, 'modifiable', false)
    local ui = require('git_locker.ui')
    local dark_hex = (require('git_locker.config').get().protected_text_color) or '#2f2f2f'
    local alpha = (require('git_locker.config').get().protected_text_alpha) or 0.7
    local dark_int
    pcall(function() dark_int = tonumber(dark_hex:gsub('#',''),16) end)
    local fg_int, bg_int = ui.get_normal_hl()
    bg_int = bg_int or 0
    local blended_hex = ui.blend_colors(dark_int, bg_int, alpha)
    ui.ensure_gitlocker_protected_highlight(blended_hex)

    -- apply per-window winhighlight and save previous
    M.buffer_state[bufnr].prev_winhigh = M.buffer_state[bufnr].prev_winhigh or {}
    local wins = vim.fn.win_findbuf(bufnr)
    for _, win in ipairs(wins) do
      if pcall(vim.api.nvim_win_is_valid, win) and vim.api.nvim_win_is_valid(win) then
        local prev = vim.api.nvim_win_get_option(win, 'winhighlight') or ''
        M.buffer_state[bufnr].prev_winhigh[win] = prev
        pcall(vim.api.nvim_win_set_option, win, 'winhighlight', 'Normal:GitLockerProtected')
      end
    end
    
    ui.notify(
      string.format(
        '🔒 BRANCH PROTEGIDA: %s\n\nEl archivo está bloqueado para evitar cambios accidentales.',
        branch
      ),
      vim.log.levels.WARN,
      { timeout = 3000 }
    )
    
    -- Mostrar menú solo si no se mostró antes para este buffer
    if not menu_shown[bufnr] then
      vim.defer_fn(function()
        -- Verificar que el buffer sigue existiendo y protegido
        if vim.api.nvim_buf_is_valid(bufnr) and M.buffer_state[bufnr] then
          local ui = require('git_locker.ui')
          ui.show_protection_menu(branch, workdir)
          menu_shown[bufnr] = true
        end
      end, 500)
    end
    
  elseif level == 'warning' then
    -- Solo advertencia visual
    local ui = require('git_locker.ui')
    ui.apply_background(cfg.colors.warning_bg)
    
  elseif level == 'interactive' then
    -- Preguntar qué hacer
    local ui = require('git_locker.ui')
    ui.apply_background(cfg.colors.protected_bg)
    ui.show_protection_menu(branch, workdir)
  end
end

-- Desbloquea el buffer especificado (o el actual si no se especifica)
-- Si se especifica workdir, usa ese contexto para operaciones de git
function M.unlock_buffer(bufnr, workdir)
  local cfg = config.get()
  bufnr = bufnr or vim.api.nvim_get_current_buf()
  workdir = workdir or vim.fn.getcwd()
  
  -- Desmarcar protección
  M.buffer_state[bufnr] = nil
  
  -- Limpiar flag de menú mostrado
  menu_shown[bufnr] = nil
  
  -- Restaurar permisos de edición
  vim.api.nvim_buf_set_option(bufnr, 'readonly', false)
  vim.api.nvim_buf_set_option(bufnr, 'modifiable', true)
  
  -- Restaurar color normal
  local ui = require('git_locker.ui')
  -- restore per-window winhighlight if we saved it
  local prevs = M.buffer_state[bufnr] and M.buffer_state[bufnr].prev_winhigh
  if prevs then
    for win, prev in pairs(prevs) do
      if pcall(vim.api.nvim_win_is_valid, win) and vim.api.nvim_win_is_valid(win) then
        pcall(vim.api.nvim_win_set_option, win, 'winhighlight', prev or '')
      end
    end
  end
  M.buffer_state[bufnr] = M.buffer_state[bufnr] or {}
  M.buffer_state[bufnr].prev_winhigh = nil
end

-- Verifica si el buffer especificado está protegido
function M.is_buffer_protected(bufnr)
  bufnr = bufnr or vim.api.nvim_get_current_buf()
  return M.buffer_state[bufnr] ~= nil and M.buffer_state[bufnr].protected
end

-- Obtiene el estado del buffer especificado
function M.get_buffer_state(bufnr)
  bufnr = bufnr or vim.api.nvim_get_current_buf()
  return M.buffer_state[bufnr]
end

-- Previene modo INSERT en buffers protegidos
function M.prevent_insert(bufnr)
  bufnr = bufnr or vim.api.nvim_get_current_buf()
  
  if M.is_buffer_protected(bufnr) then
    local state = M.get_buffer_state(bufnr)
    
    if state and state.level == 'strict' then
      local ui = require('git_locker.ui')
      ui.notify(
        string.format('🔒 No podés editar en la branch protegida: %s', state.branch),
        vim.log.levels.ERROR
      )
      vim.cmd('stopinsert')
      return true
    end
  end
  
  return false
end

return M
