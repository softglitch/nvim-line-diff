-- Register user commands
vim.api.nvim_create_user_command("LineDiffShow", function()
  require("nvim-line-diff").show()
end, { desc = "Show git diff popup for current line" })

vim.api.nvim_create_user_command("LineDiffClose", function()
  require("nvim-line-diff").close()
end, { desc = "Close git diff popup" })

vim.api.nvim_create_user_command("LineDiffToggle", function()
  require("nvim-line-diff").toggle()
end, { desc = "Toggle git diff popup for current line" })
