# 🔒 Git Locker

A Neovim plugin that automatically protects main branches (main, master, develop, etc.) by locking file editing to prevent accidental changes.

## ✨ Features

- 🔐 **Automatic protection** of configurable branches
- 🎨 **Visual alerts** (background color change)
- 🔔 **Clear notifications** when you're on a protected branch
- 🌿 **Quick branch creation** from within Neovim
- 🔄 **Branch switching** without leaving the editor
- 📊 **Lualine integration** (and other statuslines)
- ⚙️ **Highly configurable**

## 📦 Installation

### With lazy.nvim

```lua
{
  'aclCMNK/git_locker.nvim',
  config = function()
    require('git_locker').setup({
      -- Optional config (these are the defaults)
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

### With Packer

```lua
use {
  'aclCMNK/git_locker.nvim',
  config = function()
    require('git_locker').setup()
  end,
}
```

### Manual (without a plugin manager)

Add this to your `init.lua`:

```lua
vim.opt.runtimepath:append('git_locker')

require('git_locker').setup({
  -- Your config here
})
```

## 🎯 Usage

### Automatic Behavior

When you open a file on a protected branch:

1. The file becomes **read-only**
2. The background changes to **red** (#5a0000)
3. A **warning notification** appears
4. An **interactive menu** is shown with options:
   - 🌿 Create a new branch
   - 📋 Switch to an existing branch
   - 🔓 Temporarily unlock
   - ❌ Close file

### Available Commands

| Command | Description |
|---------|-------------|
| `:GitSwitchBranch` | Switch to another existing branch |
| `:GitNewBranch [name]` | Create and switch to a new branch |
| `:GitForceUnlock` | Unlock a protected buffer (not recommended) |
| `:GitLockerStatus` | View current status (branch, protection) |

### Lualine Integration

```lua
require('lualine').setup {
  sections = {
    lualine_b = {
      require('git_locker').lualine_component(),
    },
  },
}
```

This will show:
- 🔒 in **red** when you're on a protected branch
- 🌿 in **green** when you're on a normal branch

## ⚙️ Configuration

### Available Options

```lua
require('git_locker').setup({
  -- Branches that will be automatically protected
  protected_branches = { 'main', 'master', 'develop', 'staging', 'production' },
  
  -- Protection level:
  -- 'strict': Fully locks, shows menu
  -- 'warning': Only warns, allows editing
  -- 'interactive': Asks what to do each time
  protection_level = 'strict',
  
  -- Prefix for new branches:
  -- 'ask': Asks each time (feature/, bugfix/, etc.)
  -- 'feature/': Always uses this prefix
  -- '': No prefix
  branch_prefix = 'ask',
  
  -- Background colors
  colors = {
    protected_bg = '#5a0000',  -- Protected branch
    warning_bg = '#3a3a00',    -- Warning mode
    normal_bg = 'NONE',        -- Normal
  },
  
  -- Behavior
  auto_check = true,              -- Auto-check when opening buffers
  show_notifications = true,      -- Show notifications
  allow_force_unlock = true,      -- Allow force unlock
  
  -- Custom command names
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

## 🔧 Advanced API

If you want to integrate Git Locker with your own scripts:

```lua
local git_locker = require('git_locker')

-- Get current status
local status = git_locker.git.get_status()
-- { is_repo = true, current_branch = 'main', is_protected = true }

-- Check if you're on a protected branch
local is_protected = git_locker.git.is_protected_branch()

-- Manually protect/unprotect
git_locker.protection.protect_buffer('main', 'strict')
git_locker.protection.unlock_buffer()

-- Get component for custom statusline
local statusline_text = git_locker.get_statusline_component()
```

## 🎨 Configuration Examples

### Warning Only (No Locking)

```lua
require('git_locker').setup({
  protection_level = 'warning',
  colors = {
    warning_bg = '#3a3a00',  -- Yellow/orange
  },
})
```

### Aggressive Protection

```lua
require('git_locker').setup({
  protected_branches = { 'main', 'master', 'develop', 'staging', 'production', 'release' },
  protection_level = 'strict',
  allow_force_unlock = false,  -- No escape hatch
  colors = {
    protected_bg = '#8a0000',  -- Very strong red
  },
})
```

### Minimalist (Statusline Only)

```lua
require('git_locker').setup({
  protection_level = 'warning',
  show_notifications = false,
  colors = {
    warning_bg = 'NONE',  -- No color change
  },
  statusline = {
    enabled = true,
    show_icon = true,
  },
})
```

## 🐛 Troubleshooting

### The plugin doesn't detect my git repository

Make sure you're in a directory with a `.git/` folder or inside a valid git repository.

### The colors don't look right

Adjust the values in `colors.protected_bg` to match your colorscheme. Examples:
- Dark red: `#3a0000`
- Medium red: `#5a0000`
- Strong red: `#8a0000`

### I want to temporarily disable the plugin

```vim
:let g:loaded_git_locker = 1
```

Or comment out the setup call in your `init.lua`.

## 📝 License

MIT

## 🤝 Contributing

This is a personal plugin, but if you find bugs or want to suggest improvements, you're more than welcome!

---

**Made with ❤️ to avoid accidental commits to main** 🔒
