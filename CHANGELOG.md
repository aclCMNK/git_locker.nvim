# Changelog - git_locker

## [v1.2] - 2026-03-26

### Added
- 🌐 Detección precisa de repo git por archivo (no solo cwd de Neovim)
- 🛡️ Validación de protección en cada intento de escritura (BufWritePre)
- 🔒 Bloqueo de escritura activa en branches protegidas
- 🌍 Soporte para múltiples repos abiertos simultáneamente
- 🔄 Respuesta instantánea a cambios de branch externos (lazygit, terminal, etc.)

### Fixed
- 🐛 Falsa negativa al abrir archivos de otros repos (solo verificaba cwd)
- 🐛 Falta de detección de cambios de branch externos durante sesión
- 🐛 Posible race entre apertura y escritura en branches protegidas

### Changed
- `git.lua`: Funciones ahora aceptan path opcional para verificar repos específicos
- `protection.lua`: Lógica actualizada para usar paths de archivo específicos
- `protection.lua`: Funciones de buffer ahora aceptan bufnr explícito
- `init.lua`: Agregado autocmd BufWritePre para validación previa a escritura
- `init.lua`: Mejorados filtros de buffers especiales en todos los autocmds

### Technical Details
- Nuevas verificaciones en BufWritePre previenen escritura accidental en branches protegidas
- Detección de repo por archivo permite trabajar con múltiples repos simultáneamente
- Todos los fixes de v1.1 (loop infinito, guards, etc.) mantenidos y mejorados

---

## [v1.1] - 2026-03-26

### Fixed
- 🐛 Loop infinito al abrir archivos en branch protegida
- 🐛 Menú de protección se mostraba múltiples veces
- 🐛 Autocmds afectaban buffers especiales (help, quickfix, UI)
- 🐛 `vim.cmd('edit')` causaba eventos recursivos al cambiar branch
- 🐛 Re-protección innecesaria del mismo buffer

### Changed
- Agregado filtro de buffers especiales en autocmds
- Agregado guard para prevenir re-protección duplicada
- Flag `menu_shown` para evitar múltiples menús en mismo buffer
- Reemplazado `vim.cmd('edit')` con invalidación de cache + re-check
- Validación de buffer en `check_and_protect()`

### Technical Details
- `protection.lua`: Guard de re-protección, flag de menú, validación de buffer
- `init.lua`: Filtros de buftype/bufname in autocmds
- `ui.lua`: Eliminado `vim.cmd('edit')`, usar `git.invalidate_cache()` + `vim.schedule()`

---

## [v1.0] - 2026-03-26

### Added
- Protección automática de branches (main, master, develop, staging, production)
- Menú interactivo para crear/cambiar branches
- Integración con Lualine
- Comandos personalizables
- Configuración flexible
