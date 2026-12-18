local config = require("perf_lens.config")

local M = {}

M._buf = nil
M._win = nil
M._line_actions = {}
M._ns = vim.api.nvim_create_namespace("perf_lens_help")
M._augroup = vim.api.nvim_create_augroup("PerfLensCheatsheet", { clear = true })

local function hl_fg(name, fallback)
  local ok, hl = pcall(vim.api.nvim_get_hl, 0, { name = name, link = false })
  return (ok and hl and hl.fg) or fallback
end

function M.setup_highlights()
  local normal_fg = hl_fg("NormalFloat", hl_fg("Normal", nil))
  local defs = {
    PerfLensHelpIcon = { fg = hl_fg("Keyword", 0xbe95ff), bold = true },
    PerfLensHelpTitle = { fg = hl_fg("Title", 0x8cb6ff), bold = true },
    PerfLensHelpRule = { fg = hl_fg("FloatBorder", hl_fg("Comment", 0x6e6f70)) },
    PerfLensHelpSec1 = { fg = hl_fg("DiagnosticInfo", 0x78a9ff), bold = true },
    PerfLensHelpSec2 = { fg = hl_fg("DiagnosticOk", 0x25be6a), bold = true },
    PerfLensHelpSec3 = { fg = hl_fg("DiagnosticWarn", 0xe0af68), bold = true },
    PerfLensHelpSec4 = { fg = hl_fg("DiagnosticHint", 0x3ddbd9), bold = true },
    PerfLensHelpKey = { fg = hl_fg("Identifier", 0x33b1ff), bold = true },
    PerfLensHelpSpecialKey = { fg = hl_fg("Constant", 0x5ae0df), bold = true },
    PerfLensHelpCmd = { fg = hl_fg("Keyword", 0xbe95ff), bold = true },
    PerfLensHelpSep = { fg = hl_fg("Comment", 0x6e6f70) },
    PerfLensHelpDesc = { fg = normal_fg },
    PerfLensHelpNote = { fg = hl_fg("Comment", 0x8890a0), italic = true },
    PerfLensHelpFooterKey = { fg = hl_fg("DiagnosticOk", 0x25be6a), bold = true },
    PerfLensHelpFooterText = { fg = hl_fg("Comment", 0x8890a0) },
  }
  for group, spec in pairs(defs) do
    pcall(vim.api.nvim_set_hl, 0, group, spec)
  end
end

vim.api.nvim_create_autocmd("ColorScheme", {
  group = M._augroup,
  callback = M.setup_highlights,
})

local function add_hl(buf, row0, cs, ce, group)
  if ce > cs then
    pcall(vim.api.nvim_buf_set_extmark, buf, M._ns, row0, cs, { end_row = row0, end_col = ce, hl_group = group })
  end
end

local function highlight_key(buf, row0, start_col, key_str)
  local ke = start_col + #key_str
  if key_str:sub(1, 1) == ":" then
    add_hl(buf, row0, start_col, ke, "PerfLensHelpCmd")
    return
  end
  add_hl(buf, row0, start_col, ke, "PerfLensHelpKey")
  local pos = 1
  while true do
    local s, e = key_str:find("<[^>]+>", pos)
    if not s then break end
    add_hl(buf, row0, start_col + s - 1, start_col + e, "PerfLensHelpSpecialKey")
    pos = e + 1
  end
  pos = 1
  while true do
    local s, e = key_str:find(" / ", pos, true)
    if not s then break end
    add_hl(buf, row0, start_col + s - 1, start_col + e, "PerfLensHelpSep")
    pos = e + 1
  end
end

local function highlight_desc(buf, row0, start_col, desc_str)
  add_hl(buf, row0, start_col, start_col + #desc_str, "PerfLensHelpDesc")
  local pos = 1
  while true do
    local s, e = desc_str:find("%b()", pos)
    if not s then break end
    add_hl(buf, row0, start_col + s - 1, start_col + e, "PerfLensHelpNote")
    pos = e + 1
  end
end

function M.close()
  if M._win and vim.api.nvim_win_is_valid(M._win) then
    pcall(vim.api.nvim_win_close, M._win, true)
  end
  M._win = nil
  if M._buf and vim.api.nvim_buf_is_valid(M._buf) then
    pcall(vim.api.nvim_buf_delete, M._buf, { force = true })
  end
  M._buf = nil
  M._line_actions = {}
end

function M.open()
  M.close()
  M.setup_highlights()

  local pl = require("perf_lens")

  local sections = {
    {
      title = "Performance Dashboard Views",
      icon = "󰓅",
      hl = "PerfLensHelpSec1",
      items = {
        { key = ":PerfLens / :PerfLens dashboard", desc = "Open Main Performance Dashboard (Startup, Runtime, Memory)", run = function() pl.toggle_dashboard("dashboard") end },
        { key = ":PerfLens waterfall", desc = "Open Startup & Require Waterfall Timeline", run = function() pl.toggle_dashboard("waterfall") end },
        { key = ":PerfLens advisor", desc = "Open Automated Optimization Advisor Recommendations", run = function() pl.toggle_dashboard("advisor") end },
        { key = ":PerfLens plugins", desc = "Open Interactive Plugin Toggle & Latency Manager", run = function() pl.toggle_dashboard("plugins") end },
      },
    },
    {
      title = "Profiling, Memory & Reports",
      icon = "󰍛",
      hl = "PerfLensHelpSec2",
      items = {
        { key = ":PerfLens gc", desc = "Run Lua Garbage Collection & Measure Freed Heap MB", run = function()
          local res = pl.run_gc()
          vim.notify(string.format("[PerfLens] Lua GC: Freed %.2f MB (Heap: %.2f MB)", res.freed_mb, res.after_mb), vim.log.levels.INFO)
        end },
        { key = ":PerfLens export [path]", desc = "Export Performance Report to JSON File", run = function() pl.export_report() end },
        { key = ":PerfLens disable <plugin>", desc = "Disable a Heavy Plugin (Persisted Across Restarts)" },
        { key = ":PerfLens enable <plugin>", desc = "Re-Enable a Previously Disabled Plugin" },
      },
    },
    {
      title = "Inside PerfLens Dashboard",
      icon = "󰌌",
      hl = "PerfLensHelpSec3",
      items = {
        { key = "d / p / a / w", desc = "Switch View: Dashboard / Plugins / Advisor / Waterfall" },
        { key = "<CR> / <Space> / x", desc = "Toggle Highlighted Plugin Enabled/Disabled (Plugins View)" },
        { key = "r", desc = "Refresh Live Metrics & Event Loop Jitter" },
        { key = "m", desc = "Trigger Lua GC & Refresh Memory Telemetry" },
        { key = "? / q / <Esc>", desc = "Open This Colorful Cheatsheet / Close Dashboard" },
      },
    },
    {
      title = "Global Shortcut",
      icon = "󰋽",
      hl = "PerfLensHelpSec4",
      items = {
        { key = "<leader>P? / :PerfLens help", desc = "Open This Colorful PerfLens Cheatsheet Anywhere", run = function() M.open() end },
      },
    },
  }

  local lines = {}
  local hl_ops = {}
  local first_action_row = nil
  M._line_actions = {}

  local icon = "󰓅"
  local header = "  " .. icon .. "  SuperPerf (PerfLens) Interactive Cheatsheet"
  table.insert(lines, header)
  table.insert(hl_ops, { kind = "header", row0 = #lines - 1, icon_end = 2 + #icon, len = #header })

  local rule = "  " .. string.rep("═", 76)
  table.insert(lines, rule)
  table.insert(hl_ops, { kind = "rule", row0 = #lines - 1, len = #rule })

  local key_col_w = 32
  local bullet = "•"
  local prefix = "    " .. bullet .. " "

  for _, sec in ipairs(sections) do
    table.insert(lines, "")
    local sec_line = string.format("  ▸ %s  %s", sec.icon, sec.title)
    table.insert(lines, sec_line)
    table.insert(hl_ops, { kind = "section", row0 = #lines - 1, hl = sec.hl, len = #sec_line })

    for _, item in ipairs(sec.items) do
      local pad = string.rep(" ", math.max(0, key_col_w - #item.key))
      local row_line = prefix .. item.key .. pad .. "  " .. item.desc
      table.insert(lines, row_line)
      local row1 = #lines
      if item.run then
        M._line_actions[row1] = item.run
        if not first_action_row then first_action_row = row1 end
      end
      table.insert(hl_ops, {
        kind = "item",
        row0 = row1 - 1,
        sec_hl = sec.hl,
        bullet_start = 4,
        bullet_end = 4 + #bullet,
        key_start = #prefix,
        key = item.key,
        desc_start = #prefix + #item.key + #pad + 2,
        desc = item.desc,
      })
    end
  end

  table.insert(lines, "")
  local bot_rule = "  " .. string.rep("─", 76)
  table.insert(lines, bot_rule)
  table.insert(hl_ops, { kind = "rule", row0 = #lines - 1, len = #bot_rule })

  local footer = "  <CR> Execute Selected Action  │  j/k Navigate  │  q / ? / <Esc> Close"
  table.insert(lines, footer)
  table.insert(hl_ops, { kind = "footer", row0 = #lines - 1, line = footer })

  local buf = vim.api.nvim_create_buf(false, true)
  vim.bo[buf].buftype = "nofile"
  vim.bo[buf].bufhidden = "wipe"
  vim.bo[buf].swapfile = false
  vim.bo[buf].filetype = "perf_lens_help"
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)

  for _, op in ipairs(hl_ops) do
    if op.kind == "header" then
      add_hl(buf, op.row0, 2, op.icon_end, "PerfLensHelpIcon")
      add_hl(buf, op.row0, op.icon_end, op.len, "PerfLensHelpTitle")
    elseif op.kind == "rule" then
      add_hl(buf, op.row0, 2, op.len, "PerfLensHelpRule")
    elseif op.kind == "section" then
      add_hl(buf, op.row0, 2, op.len, op.hl)
    elseif op.kind == "item" then
      add_hl(buf, op.row0, op.bullet_start, op.bullet_end, op.sec_hl)
      highlight_key(buf, op.row0, op.key_start, op.key)
      highlight_desc(buf, op.row0, op.desc_start, op.desc)
    elseif op.kind == "footer" then
      add_hl(buf, op.row0, 2, #op.line, "PerfLensHelpFooterText")
      for _, pat in ipairs({ "<CR>", "j/k", " q ", " ? ", "<Esc>" }) do
        local s, e = op.line:find(pat, 1, true)
        if s then
          local trim = (pat == " q " or pat == " ? ")
          add_hl(buf, op.row0, trim and s or (s - 1), trim and (e - 1) or e, "PerfLensHelpFooterKey")
        end
      end
      local pos = 1
      while true do
        local s, e = op.line:find("│", pos, true)
        if not s then break end
        add_hl(buf, op.row0, s - 1, e, "PerfLensHelpRule")
        pos = e + 1
      end
    end
  end

  vim.bo[buf].modifiable = false
  M._buf = buf

  local cols = vim.o.columns
  local rows = vim.o.lines - vim.o.cmdheight
  local width = math.min(96, math.max(84, math.floor(cols * 0.80)))
  local height = math.min(#lines + 1, math.max(18, math.floor(rows * 0.86)))

  M._win = vim.api.nvim_open_win(buf, true, {
    relative = "editor",
    width = width,
    height = height,
    row = math.floor((rows - height) / 2),
    col = math.floor((cols - width) / 2),
    style = "minimal",
    border = (config.options.ui and config.options.ui.border) or "rounded",
    title = " 󰓅 SuperPerf Help & Cheatsheet ",
    title_pos = "center",
  })
  vim.wo[M._win].cursorline = true

  if first_action_row then
    pcall(vim.api.nvim_win_set_cursor, M._win, { first_action_row, 0 })
  end

  local mopts = { buffer = buf, silent = true, nowait = true }
  vim.keymap.set("n", "q", M.close, mopts)
  vim.keymap.set("n", "?", M.close, mopts)
  vim.keymap.set("n", "<Esc>", M.close, mopts)
  vim.keymap.set("n", "<CR>", function()
    local row = vim.api.nvim_win_get_cursor(M._win)[1]
    local fn = M._line_actions[row]
    if fn then
      M.close()
      pcall(fn)
    end
  end, mopts)

  return M._win
end

function M.toggle()
  if M._win and vim.api.nvim_win_is_valid(M._win) then
    M.close()
    return nil
  end
  return M.open()
end

return M
