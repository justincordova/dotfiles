-- [[ Scrollbar ]]
return {
  'petertriho/nvim-scrollbar',
  event = 'VeryLazy',
  opts = {
    providers = {
      cursor = true,
      diagnostic = false,
      gitsigns = false,
      search = false,
    },
    scrollbar = {
      show = true,
      thumb = {
        highlight = { bg = '#3b4261' },
      },
    },
  },
}
