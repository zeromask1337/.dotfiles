# Neovim

Run `mise run editor` after bootstrap to restore the plugin lockfile and install missing Mason tools and Tree-sitter parsers. The tool lists live in [tools.lua](lua/config/tools.lua). Review changes to the lockfile after intentional updates with `:Lazy update`.

Use `:checkhealth`, `:Mason` and `:ConformInfo` to diagnose missing dependencies. Personal mappings live in [keymaps.lua](lua/config/keymaps.lua).
