return {
  "nvim-lsp-file-operations",
  auto_enable = true,
  dep_of = "nvim-lspconfig",
  after = function()
    -- TODO: Revert this workaround when an upstream fix is available
    -- See https://github.com/antosha417/nvim-lsp-file-operations/issues/65 for details

    -- WORKAROUND: nvim-tree sends `folder_name` (not `fname`) for FolderCreated
    -- and FolderRemoved, but lsp-file-operations 1.6.0 expects `fname`.
    -- Normalise the payload until this is fixed upstream.
    local events = require("nvim-tree.api").events
    local orig_subscribe = events.subscribe
    events.subscribe = function(event, handler)
      return orig_subscribe(event, function(data)
        if type(data) == "table" and data.fname == nil and data.folder_name ~= nil then
          data.fname = data.folder_name:gsub("/+$", "")
        end
        return handler(data)
      end)
    end

    require("lsp-file-operations").setup({
      -- used to see debug logs in file `vim.fn.stdpath("cache") .. lsp-file-operations.log`
      debug = false,
      -- select which file operations to enable
      operations = {
        willRenameFiles = true,
        didRenameFiles = true,
        willCreateFiles = true,
        didCreateFiles = true,
        willDeleteFiles = true,
        didDeleteFiles = true,
      },
      -- how long to wait (in milliseconds) for file rename information before cancelling
      timeout_ms = 10000,
    })
  end,
}
