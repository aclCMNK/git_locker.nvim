-- git_locker/lua/git_locker/config.lua
-- Configuración por defecto del plugin

local M = {}

-- Configuración por defecto
M.defaults = {
  -- Branches protegidas
  protected_branches = { 'main', 'master', 'develop', 'staging', 'production' },
  
  -- Nivel de protección
  -- 'strict': Bloquea completamente, muestra menú interactivo
  -- 'warning': Solo advierte pero permite editar
  -- 'interactive': Pregunta qué hacer cada vez
  protection_level = 'strict',
  
  -- Prefijo para branches nuevas
  -- 'ask': Pregunta si quiere usar prefijo
  -- 'feature/': Usa este prefijo siempre
  -- '': Sin prefijo
  branch_prefix = 'ask',
  
  -- Colores
  colors = {
    protected_bg = '#5a0000',  -- Fondo cuando estás en branch protegida
    warning_bg = '#3a3a00',     -- Fondo en modo warning
    normal_bg = 'NONE',         -- Fondo normal
  },
  -- Protected text defaults (used when applying strict-level highlight)
  protected_text_color = '#2f2f2f',
  protected_text_alpha = 0.7,
  
  -- Comportamiento
  auto_check = true,              -- Checkear automáticamente al abrir buffers
  show_notifications = true,      -- Mostrar notificaciones
  allow_force_unlock = true,      -- Permitir desbloquear forzadamente
  
  -- Comandos
  commands = {
    switch_branch = 'GitSwitchBranch',
    new_branch = 'GitNewBranch',
    force_unlock = 'GitForceUnlock',
    status = 'GitLockerStatus',
  },
  
  -- Statusline
  statusline = {
    enabled = true,
    show_icon = true,
    icons = {
      protected = '🔒',
      normal = '🌿',
      unlocked = '🔓',
    },
  },
}

-- Configuración actual (se mezcla con la del usuario)
M.options = vim.deepcopy(M.defaults)

-- Función para hacer setup
function M.setup(user_config)
  M.options = vim.tbl_deep_extend('force', M.defaults, user_config or {})
  return M.options
end

-- Getter para opciones
function M.get()
  return M.options
end

return M
