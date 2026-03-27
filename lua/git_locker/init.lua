-- git_locker/lua/git_locker/init.lua
-- Punto de entrada principal del plugin

local M = {}

local config = require('git_locker.config')
local protection = require('git_locker.protection')
local ui = require('git_locker.ui')
local git = require('git_locker.git')

-- Setup del plugin
function M.setup(user_config)
  -- Configurar opciones
  config.setup(user_config)
  local cfg = config.get()
  
  -- Crear autocmds
  M.create_autocmds()
  
  -- Crear comandos de usuario
  M.create_commands()
  
  -- Checkear el buffer actual (si ya estaba abierto)
  vim.schedule(function()
    protection.check_and_protect()
  end)
end

-- Crea los autocmds necesarios
function M.create_autocmds()
  local augroup = vim.api.nvim_create_augroup('GitLocker', { clear = true })
  
  -- Checkear al entrar a un buffer (apertura/cambio de buffer)
  vim.api.nvim_create_autocmd({'BufEnter', 'BufWinEnter', 'BufRead'}, {
    group = augroup,
    pattern = '*',
    callback = function(args)
      local bufnr = args.buf
      
      -- FILTRO 1: Ignorar buffers especiales (help, quickfix, terminal, etc.)
      local buftype = vim.api.nvim_buf_get_option(bufnr, 'buftype')
      if buftype ~= '' then
        return  -- No es un archivo normal, ignorar
      end
      
      -- FILTRO 2: Ignorar buffers sin nombre (scratch buffers)
      local bufname = vim.api.nvim_buf_get_name(bufnr)
      if bufname == '' then
        return
      end
      
      -- FILTRO 3: Ignorar buffers de UI/plugins conocidos
      if bufname:match('^%[') or bufname:match('NERD_tree') or bufname:match('fugitive://') then
        return
      end
      
      -- Solo checkear archivos normales
      protection.check_and_protect()
    end,
  })
  
  -- PREVENIR ESCRITURA EN BRANCHES PROTEGIDAS (MEJORADO)
  vim.api.nvim_create_autocmd('BufWritePre', {
    group = augroup,
    pattern = '*',
    callback = function(args)
      local bufnr = args.buf
      
      -- MISMOS FILTROS QUE ARRIBA
      local buftype = vim.api.nvim_buf_get_option(bufnr, 'buftype')
      if buftype ~= '' then
        return
      end
      
      local bufname = vim.api.nvim_buf_get_name(bufnr)
      if bufname == '' then
        return
      end
      
      if bufname:match('^%[') or bufname:match('NERD_tree') or bufname:match('fugitive://') then
        return
      end
      
      -- VERIFICAR PROTECCIÓN ANTES DE ESCRIBIR
      protection.check_and_protect()
      
      -- SI ESTAMOS EN BRANCH PROTEGIDA, MOSTRAR MENÚ Y BLOQUEAR ESCRITURA
      if protection.is_buffer_protected(bufnr) then
        local state = protection.get_buffer_state(bufnr)
        if state and state.level == 'strict' then
          -- MOSTRAR MENÚ DE PROTECCIÓN (asíncrono)
          local git_root = git.get_repo_root(vim.fn.fnamemodify(vim.api.nvim_buf_get_name(bufnr), ':h'))
          if git_root then
            ui.show_protection_menu(state.branch, git_root)
          end
          
          -- NOTIFICAR Y BLOQUEAR LA ESCRITURA
          vim.notify(
            string.format('🔒 ESCRITURA BLOQUEADA: Intentaste guardar en la branch protegida "%s"\nSe mostró el menú de opciones arriba.', state.branch),
            vim.log.levels.ERROR
          )
          -- Abortar la escritura
          return true  -- Esto cancela el BufWritePre
        end
      end
    end,
  })
  
  -- Prevenir INSERT en buffers protegidos
  vim.api.nvim_create_autocmd('InsertEnter', {
    group = augroup,
    pattern = '*',
    callback = function()
      protection.prevent_insert()
    end,
  })
  
  -- Re-checkear cuando cambia el CWD
  vim.api.nvim_create_autocmd('DirChanged', {
    group = augroup,
    pattern = '*',
    callback = function()
      git.invalidate_cache()
      protection.check_and_protect()
    end,
  })
end

-- Crea los comandos de usuario
function M.create_commands()
  local cfg = config.get()
  
  -- Comando para cambiar de branch
  vim.api.nvim_create_user_command(
    cfg.commands.switch_branch,
    function()
      ui.prompt_switch_branch()
    end,
    { desc = 'Cambiar a otra branch' }
  )
  
  -- Comando para crear nueva branch
  vim.api.nvim_create_user_command(
    cfg.commands.new_branch,
    function(opts)
      if opts.args and opts.args ~= '' then
        ui.create_and_switch(opts.args)
      else
        ui.prompt_new_branch()
      end
    end,
    { nargs = '?', desc = 'Crear nueva branch' }
  )
  
  -- Comando para desbloquear forzadamente
  if cfg.allow_force_unlock then
    vim.api.nvim_create_user_command(
      cfg.commands.force_unlock,
      function()
        ui.force_unlock()
      end,
      { desc = 'Desbloquear buffer protegido (no recomendado)' }
    )
  end
  
  -- Comando para ver status
  vim.api.nvim_create_user_command(
    cfg.commands.status,
    function()
      ui.show_status()
    end,
    { desc = 'Ver estado de Git Locker' }
  )
end

-- Función para obtener el estado (útil para statusline)
function M.get_statusline_component()
  local cfg = config.get()
  
  if not cfg.statusline.enabled then
    return ''
  end
  
  local status = git.get_status()
  
  if not status.is_repo then
    return ''
  end
  
  local icon = cfg.statusline.icons.normal
  if status.is_protected then
    icon = cfg.statusline.icons.protected
  elseif protection.is_buffer_protected() and not status.is_protected then
    icon = cfg.statusline.icons.unlocked
  end
  
  if cfg.statusline.show_icon then
    return string.format('%s %s', icon, status.current_branch or '')
  else
    return status.current_branch or ''
  end
end

-- Función para integración con Lualine
function M.lualine_component()
  return {
    M.get_statusline_component,
    color = function()
      local status = git.get_status()
      if status.is_protected then
        return { fg = '#ffffff', bg = '#ff0000', gui = 'bold' }
      else
        return { fg = '#000000', bg = '#00ff00' }
      end
    end,
  }
end

-- Exportar funciones útiles
M.git = git
M.ui = ui
M.protection = protection
M.config = config

return M