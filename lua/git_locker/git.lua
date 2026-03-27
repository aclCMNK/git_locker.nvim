-- git_locker/lua/git_locker/git.lua
-- Operaciones Git

local M = {}

-- Cache para evitar llamadas repetitivas a git
M.cache = {
  current_branch = nil,
  is_git_repo = nil,
  last_check = 0,
  ttl = 1000, -- TTL en milisegundos
}

-- Verifica si un path dado está dentro de un repositorio git
-- Si no se especifica path, usa el cwd actual
function M.is_git_repo(path)
  path = path or vim.fn.getcwd()
  local now = vim.loop.now()
  
  -- Usar cache si es reciente (cache por path? simplificamos: invalidamos al cambiar path)
  -- Por ahora, no usamos cache para paths específicos para evitar complejidad; podemos mejorar luego.
  local result = vim.fn.isdirectory(path .. '/.git') == 1 or
                 vim.fn.system('git -C ' .. vim.fn.shellescape(path) .. ' rev-parse --is-inside-work-tree 2>/dev/null'):match('true') ~= nil
  
  -- Para backward compatibility, si path es cwd actual, actualizamos cache general
  if path == vim.fn.getcwd() then
    M.cache.is_git_repo = result
    M.cache.last_check = now
  end
  
  return result
end

-- Obtiene la branch actual para un path dado (o cwd si no se especifica)
function M.get_current_branch(path)
  path = path or vim.fn.getcwd()
  if not M.is_git_repo(path) then
    return nil
  end
  
  local branch = vim.fn.system('git -C ' .. vim.fn.shellescape(path) .. ' rev-parse --abbrev-ref HEAD 2>/dev/null | tr -d "\n"')
  
  -- Si está vacío, puede ser detached HEAD
  if branch == '' then
    branch = vim.fn.system('git -C ' .. vim.fn.shellescape(path) .. ' rev-parse --short HEAD 2>/dev/null | tr -d "\n"')
    if branch ~= '' then
      branch = 'detached@' .. branch
    end
  end
  
  return branch
end

-- Verifica si la branch actual para un path dado está protegida
function M.is_protected_branch(path)
  local config = require('git_locker.config').get()
  path = path or vim.fn.getcwd()
  local branch = M.get_current_branch(path)
  
  if not branch then
    return false
  end
  
  for _, protected in ipairs(config.protected_branches) do
    if branch == protected then
      return true
    end
  end
  
  return false
end

-- Lista todas las branches
-- Si se especifica workdir, lista branches de ese repositorio
function M.list_branches(workdir)
  workdir = workdir or vim.fn.getcwd()
  if not M.is_git_repo(workdir) then
    return {}
  end
  
  local branches = vim.fn.systemlist('git -C ' .. vim.fn.shellescape(workdir) .. ' branch --format="%(refname:short)" 2>/dev/null')
  return branches or {}
end

-- Cambia a una branch
-- Si se especifica workdir, ejecuta el comando en ese directorio
function M.checkout_branch(branch, workdir)
  workdir = workdir or vim.fn.getcwd()
  if not M.is_git_repo(workdir) then
    return false, string.format("No estás en un repositorio git: %s", workdir)
  end
  
  local result = vim.fn.system('git -C ' .. vim.fn.shellescape(workdir) .. ' checkout ' .. vim.fn.shellescape(branch) .. ' 2>&1')
  
  if vim.v.shell_error == 0 then
    M.invalidate_cache()
    return true, result
  else
    return false, result
  end
end

-- Crea una nueva branch y cambia a ella
-- Si se especifica workdir, ejecuta el comando en ese directorio
function M.create_branch(branch_name, workdir)
  workdir = workdir or vim.fn.getcwd()
  if not M.is_git_repo(workdir) then
    return false, string.format("No estás en un repositorio git: %s", workdir)
  end
  
  local result = vim.fn.system('git -C ' .. vim.fn.shellescape(workdir) .. ' checkout -b ' .. vim.fn.shellescape(branch_name) .. ' 2>&1')
  
  if vim.v.shell_error == 0 then
    M.invalidate_cache()
    return true, result
  else
    return false, result
  end
end

-- Invalida el cache (forzar re-check)
function M.invalidate_cache()
  M.cache.current_branch = nil
  M.cache.is_git_repo = nil
  M.cache.last_check = 0
end

-- Obtiene info completa del estado
function M.get_status()
  return {
    is_repo = M.is_git_repo(),
    current_branch = M.get_current_branch(),
    is_protected = M.is_protected_branch(),
  }
end

-- Obtiene el directorio raíz del repositorio git para un path dado
function M.get_repo_root(path)
  path = path or vim.fn.getcwd()
  if not M.is_git_repo(path) then
    return nil
  end
  
  local repo_root = vim.fn.system('git -C ' .. vim.fn.shellescape(path) .. ' rev-parse --show-toplevel 2>/dev/null | tr -d "\n"')
  if vim.v.shell_error ~= 0 or repo_root == '' then
    return nil
  end
  return repo_root
end

return M