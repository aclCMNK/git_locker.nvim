-- git_locker/plugin/git_locker.lua
-- Auto-carga del plugin

-- Prevenir carga múltiple
if vim.g.loaded_git_locker then
  return
end
vim.g.loaded_git_locker = 1

-- El setup lo hace el usuario en su init.lua
-- Este archivo solo asegura que el plugin está disponible
