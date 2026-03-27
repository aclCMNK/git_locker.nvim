# 🔒 Git Locker

Plugin de Neovim que protege automáticamente branches principales (main, master, develop, etc.) bloqueando la edición de archivos para evitar cambios accidentales.

## ✨ Características

- 🔐 **Protección automática** de branches configurables
- 🎨 **Alertas visuales** (cambio de color de fondo)
- 🔔 **Notificaciones** claras cuando estás en branch protegida
- 🌿 **Creación rápida de branches** desde Neovim
- 🔄 **Cambio de branch** sin salir del editor
- 📊 **Integración con Lualine** (y otras statuslines)
- ⚙️ **Altamente configurable**

## 📦 Instalación

### Con lazy.nvim

```lua
{
  dir = '~/.config/nvim_plugs/git_locker',
  config = function()
    require('git_locker').setup({
      -- Configuración opcional (estos son los defaults)
      protected_branches = { 'main', 'master', 'develop', 'staging', 'production' },
      protection_level = 'strict',  -- 'strict', 'warning', 'interactive'
      branch_prefix = 'ask',         -- 'ask', 'feature/', ''
      colors = {
        protected_bg = '#5a0000',
        warning_bg = '#3a3a00',
        normal_bg = 'NONE',
      },
    })
  end,
}
```

### Con Packer

```lua
use {
  '~/.config/nvim_plugs/git_locker',
  config = function()
    require('git_locker').setup()
  end,
}
```

### Manual (sin plugin manager)

Agregá esto a tu `init.lua`:

```lua
vim.opt.runtimepath:append('~/.config/nvim_plugs/git_locker')

require('git_locker').setup({
  -- Tu configuración aquí
})
```

## 🎯 Uso

### Comportamiento Automático

Cuando abrís un archivo en una branch protegida:

1. El archivo se vuelve **read-only**
2. El fondo cambia a **rojo** (#5a0000)
3. Aparece una **notificación** de advertencia
4. Se muestra un **menú interactivo** con opciones:
   - 🌿 Crear nueva branch
   - 📋 Cambiar a branch existente
   - 🔓 Desbloquear temporalmente
   - ❌ Cerrar archivo

### Comandos Disponibles

| Comando | Descripción |
|---------|-------------|
| `:GitSwitchBranch` | Cambiar a otra branch existente |
| `:GitNewBranch [nombre]` | Crear y cambiar a nueva branch |
| `:GitForceUnlock` | Desbloquear buffer protegido (no recomendado) |
| `:GitLockerStatus` | Ver estado actual (branch, protección) |

### Integración con Lualine

```lua
require('lualine').setup {
  sections = {
    lualine_b = {
      require('git_locker').lualine_component(),
    },
  },
}
```

Esto mostrará:
- 🔒 en **rojo** cuando estás en branch protegida
- 🌿 en **verde** cuando estás en branch normal

## ⚙️ Configuración

### Opciones Disponibles

```lua
require('git_locker').setup({
  -- Branches que se protegerán automáticamente
  protected_branches = { 'main', 'master', 'develop', 'staging', 'production' },
  
  -- Nivel de protección:
  -- 'strict': Bloquea completamente, muestra menú
  -- 'warning': Solo advierte, permite editar
  -- 'interactive': Pregunta qué hacer cada vez
  protection_level = 'strict',
  
  -- Prefijo para branches nuevas:
  -- 'ask': Pregunta cada vez (feature/, bugfix/, etc)
  -- 'feature/': Usa este prefijo siempre
  -- '': Sin prefijo
  branch_prefix = 'ask',
  
  -- Colores de fondo
  colors = {
    protected_bg = '#5a0000',  -- Branch protegida
    warning_bg = '#3a3a00',     -- Modo warning
    normal_bg = 'NONE',         -- Normal
  },
  
  -- Comportamiento
  auto_check = true,              -- Auto-checkear al abrir buffers
  show_notifications = true,      -- Mostrar notificaciones
  allow_force_unlock = true,      -- Permitir desbloqueo forzado
  
  -- Nombres de comandos personalizados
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
})
```

## 🔧 API Avanzada

Si querés integrar Git Locker con tus propios scripts:

```lua
local git_locker = require('git_locker')

-- Obtener estado actual
local status = git_locker.git.get_status()
-- { is_repo = true, current_branch = 'main', is_protected = true }

-- Checkear si estás en branch protegida
local is_protected = git_locker.git.is_protected_branch()

-- Proteger/desproteger manualmente
git_locker.protection.protect_buffer('main', 'strict')
git_locker.protection.unlock_buffer()

-- Obtener componente para statusline custom
local statusline_text = git_locker.get_statusline_component()
```

## 🎨 Ejemplos de Configuración

### Solo Advertencia (Sin Bloqueo)

```lua
require('git_locker').setup({
  protection_level = 'warning',
  colors = {
    warning_bg = '#3a3a00',  -- Amarillo/naranja
  },
})
```

### Protección Agresiva

```lua
require('git_locker').setup({
  protected_branches = { 'main', 'master', 'develop', 'staging', 'production', 'release' },
  protection_level = 'strict',
  allow_force_unlock = false,  -- Sin escape hatch
  colors = {
    protected_bg = '#8a0000',  -- Rojo muy fuerte
  },
})
```

### Minimalista (Solo Statusline)

```lua
require('git_locker').setup({
  protection_level = 'warning',
  show_notifications = false,
  colors = {
    warning_bg = 'NONE',  -- Sin cambio de color
  },
  statusline = {
    enabled = true,
    show_icon = true,
  },
})
```

## 🐛 Troubleshooting

### El plugin no detecta mi repositorio git

Asegurate de que estás en un directorio con `.git/` o dentro de un repositorio git válido.

### Los colores no se ven bien

Ajustá los valores en `colors.protected_bg` según tu colorscheme. Ejemplos:
- Rojo oscuro: `#3a0000`
- Rojo medio: `#5a0000`
- Rojo fuerte: `#8a0000`

### Quiero desactivar temporalmente el plugin

```vim
:let g:loaded_git_locker = 1
```

O comentá el setup en tu `init.lua`.

## 📝 Licencia

MIT

## 🤝 Contribuciones

Este es un plugin personal, pero si encontrás bugs o querés sugerir mejoras, sos bienvenido!

---

**Hecho con ❤️ para evitar commits accidentales en main** 🔒
