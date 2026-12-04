-- Rex config, migrated from tmux, zellij, Herdr, Ghostty and kitty.
-- Conflict priority chosen by the user: Herdr > zellij > tmux.

---------------------------------------------------------------------------
-- tmux (~/.tmux.conf, ~/.tmux.conf.local), prefix ctrl+o
---------------------------------------------------------------------------
rex.bind("ctrl+o>ctrl+a", "pane.send_key", { key = "ctrl+o" })
rex.bind("ctrl+o>e", "client.tab.new")
rex.bind("ctrl+l", "pane.send_key", { key = "ctrl+l" })
rex.bind("ctrl+o>ctrl+c", "session.new")
rex.bind("ctrl+o>j", "pane.focus", { direction = "down" })
rex.bind("ctrl+o>k", "pane.focus", { direction = "up" })
rex.bind("ctrl+o>h", "pane.focus", { direction = "left" })
rex.bind("ctrl+o>shift+.", "pane.move", { direction = "down" })
rex.bind("ctrl+o>shift+,", "pane.move", { direction = "up" })
rex.bind("ctrl+o>shift+h", "pane.resize", { amount = 2, direction = "left" })
rex.bind("ctrl+o>shift+j", "pane.resize", { amount = 2, direction = "down" })
rex.bind("ctrl+o>shift+k", "pane.resize", { amount = 2, direction = "up" })
rex.bind("ctrl+o>shift+l", "pane.resize", { amount = 2, direction = "right" })
rex.bind("ctrl+o>ctrl+h", "client.tab.previous")
rex.bind("ctrl+o>a", "pane.send_key", { key = "ctrl+o" })

-- tmux `bind -r` bindings, repeatable in mode "repeat"
rex.mode("repeat", { exclusive = true })
rex.bind("ctrl+o>r", "client.mode.enter", { name = "repeat" })
rex.bind("repeat/enter", "client.mode.exit")
rex.bind("repeat/escape", "client.mode.exit")
rex.bind("repeat/h", "pane.focus", { direction = "left" })
rex.bind("repeat/j", "pane.focus", { direction = "down" })
rex.bind("repeat/k", "pane.focus", { direction = "up" })
rex.bind("repeat/l", "pane.focus", { direction = "right" })
rex.bind("repeat/shift+h", "pane.resize", { amount = 2, direction = "left" })
rex.bind("repeat/shift+j", "pane.resize", { amount = 2, direction = "down" })
rex.bind("repeat/shift+k", "pane.resize", { amount = 2, direction = "up" })
rex.bind("repeat/shift+l", "pane.resize", { amount = 2, direction = "right" })
rex.bind("repeat/ctrl+h", "client.tab.previous")
rex.bind("repeat/ctrl+l", "client.tab.next")

---------------------------------------------------------------------------
-- Herdr (~/.config/herdr/config.toml), prefix ctrl+o
---------------------------------------------------------------------------
rex.bind("ctrl+cmd+;", "session.previous")
rex.bind("ctrl+o>l", "session.previous")
rex.bind("ctrl+o>ctrl+l", "session.previous")
rex.bind("ctrl+shift+cmd+[", "session.previous")
rex.bind("ctrl+;", "session.next")
rex.bind("ctrl+o>;", "session.next")
rex.bind("ctrl+o>shift+;", "session.next")
rex.bind("ctrl+o>ctrl+;", "session.next")
rex.bind("ctrl+shift+cmd+]", "session.next")
rex.bind("ctrl+o>,", "client.tab.rename")
rex.bind("ctrl+u", "client.tab.previous")
rex.bind("ctrl+y", "client.tab.next")
rex.bind("ctrl+n", "pane.focus_next")
rex.bind("ctrl+o>shift+-", "pane.split", { direction = "right" })
rex.bind("ctrl+o>-", "pane.split", { direction = "down" })

---------------------------------------------------------------------------
-- kitty (~/.config/kitty/kitty.conf)
---------------------------------------------------------------------------
rex.bind("alt+backspace", "pane.send_key", { key = "ctrl+w" })
rex.bind("alt+delete", "pane.send_key", { key = "alt+d" })
rex.bind("cmd+backspace", "pane.send_key", { key = "ctrl+u" })
rex.bind("cmd+left", "pane.send_key", { key = "ctrl+a" })
rex.bind("cmd+right", "pane.send_key", { key = "ctrl+e" })
rex.bind("alt+left", "pane.send_key", { key = "alt+b" })
rex.bind("alt+right", "pane.send_key", { key = "alt+f" })
rex.bind("ctrl+m", "pane.send_key", { key = "ctrl+h" })

---------------------------------------------------------------------------
-- zellij (~/.config/zellij/config.kdl, clear-defaults=true)
---------------------------------------------------------------------------
rex.action{
  name  = "then_normal",
  title = "Run an action and return to normal mode",
  args  = { action = "string", args = "object?" },
  run   = function(ctx, args)
    rex.client.queue(args.action, args.args or {})
    rex.client.queue("client.mode.exit_all")
  end,
}

rex.mode("resize", { exclusive = true })
rex.mode("pane", { exclusive = true })
rex.mode("move", { exclusive = true })
rex.mode("tab", { exclusive = true })
rex.mode("scroll", { exclusive = true })
rex.mode("tmux", { exclusive = true })

-- shared_except blocks: keys that enter a mode, in normal and in every
-- other mode they apply to. ctrl+o (session mode) lost to Herdr's prefix.
local zellij_modes = { "", "resize", "pane", "move", "tab", "scroll", "tmux" }
local function key_in(mode, key)
  if mode == "" then return key end
  return mode .. "/" .. key
end
local enters = {
  { key = "ctrl+p", mode = "pane" },
  { key = "ctrl+j", mode = "resize" },
  { key = "ctrl+s", mode = "scroll" },
  { key = "ctrl+t", mode = "tab" },
  { key = "ctrl+h", mode = "move" },
  { key = "ctrl+b", mode = "tmux" },
}
for _, m in ipairs(zellij_modes) do
  -- shared_except "locked"
  rex.bind(key_in(m, "ctrl+g"), "client.mode.enter", { name = "locked" })
  rex.bind(key_in(m, "ctrl+k"), "pane.split.auto")
  for _, e in ipairs(enters) do
    if e.mode ~= m then
      rex.bind(key_in(m, e.key), "client.mode.enter", { name = e.mode })
    end
  end
  -- shared_except "normal" "locked"
  if m ~= "" then
    rex.bind(m .. "/enter", "client.mode.exit_all")
    rex.bind(m .. "/esc", "client.mode.exit_all")
  end
end

-- locked
rex.bind("locked/ctrl+g", "client.mode.exit_all")

-- resize
rex.bind("resize/ctrl+j", "client.mode.exit_all")
for _, d in ipairs({ { "h", "left" }, { "j", "down" }, { "k", "up" }, { "l", "right" } }) do
  rex.bind("resize/" .. d[1], "pane.resize", { direction = d[2] })
  rex.bind("resize/" .. d[2], "pane.resize", { direction = d[2] })
end

-- pane
rex.bind("pane/ctrl+p", "client.mode.exit_all")
for _, d in ipairs({ { "h", "left" }, { "l", "right" }, { "j", "down" }, { "k", "up" } }) do
  rex.bind("pane/" .. d[1], "pane.focus", { direction = d[2] })
  rex.bind("pane/" .. d[2], "pane.focus", { direction = d[2] })
end
rex.bind("pane/p", "pane.focus_next")
rex.bind("pane/n", "then_normal", { action = "pane.split.auto" })
rex.bind("pane/d", "then_normal", { action = "pane.split", args = { direction = "down" } })
rex.bind("pane/r", "then_normal", { action = "pane.split", args = { direction = "right" } })
rex.bind("pane/x", "then_normal", { action = "pane.close" })
rex.bind("pane/f", "then_normal", { action = "pane.zoom" })
rex.bind("pane/c", "then_normal", { action = "pane.rename" })

-- move
rex.bind("move/ctrl+h", "client.mode.exit_all")
for _, d in ipairs({ { "h", "left" }, { "j", "down" }, { "k", "up" }, { "l", "right" } }) do
  rex.bind("move/" .. d[1], "pane.move", { direction = d[2] })
  rex.bind("move/" .. d[2], "pane.move", { direction = d[2] })
end

-- tab
rex.bind("tab/ctrl+t", "client.mode.exit_all")
rex.bind("tab/r", "then_normal", { action = "client.tab.rename" })
for _, k in ipairs({ "h", "left", "up", "k" }) do
  rex.bind("tab/" .. k, "client.tab.previous")
end
for _, k in ipairs({ "l", "right", "down", "j" }) do
  rex.bind("tab/" .. k, "client.tab.next")
end
rex.bind("tab/n", "then_normal", { action = "client.tab.new" })
rex.bind("tab/x", "then_normal", { action = "client.tab.close" })
rex.bind("tab/b", "then_normal", { action = "pane.move_to_new_tab" })
for i = 1, 9 do
  rex.bind("tab/" .. i, "then_normal", { action = "client.tab.goto", args = { index = i } })
end

-- scroll (ctrl+b enters tmux mode: the later shared_except line wins)
rex.bind("scroll/ctrl+s", "client.mode.exit_all")
rex.bind("scroll/ctrl+c", "then_normal", { action = "client.scroll.bottom" })
for _, k in ipairs({ "j", "down" }) do
  rex.bind("scroll/" .. k, "client.scroll.lines", { count = 1 })
end
for _, k in ipairs({ "k", "up" }) do
  rex.bind("scroll/" .. k, "client.scroll.lines", { count = -1 })
end
for _, k in ipairs({ "ctrl+f", "pagedown", "right", "l" }) do
  rex.bind("scroll/" .. k, "client.scroll.page_down")
end
for _, k in ipairs({ "pageup", "left", "h" }) do
  rex.bind("scroll/" .. k, "client.scroll.page_up")
end
rex.bind("scroll/d", "client.scroll.pages", { count = 0.5 })
rex.bind("scroll/u", "client.scroll.pages", { count = -0.5 })

-- tmux mode
rex.bind("tmux/[", "client.mode.enter", { name = "scroll" })
rex.bind("tmux/ctrl+b", "then_normal", { action = "pane.send_key", args = { key = "ctrl+b" } })
rex.bind("tmux/shift+'", "then_normal", { action = "pane.split", args = { direction = "down" } })
rex.bind("tmux/shift+5", "then_normal", { action = "pane.split", args = { direction = "right" } })
rex.bind("tmux/z", "then_normal", { action = "pane.zoom" })
rex.bind("tmux/c", "then_normal", { action = "client.tab.new" })
rex.bind("tmux/,", "then_normal", { action = "client.tab.rename" })
rex.bind("tmux/p", "then_normal", { action = "client.tab.previous" })
rex.bind("tmux/n", "then_normal", { action = "client.tab.next" })
for _, d in ipairs({ { "h", "left" }, { "l", "right" }, { "j", "down" }, { "k", "up" } }) do
  rex.bind("tmux/" .. d[1], "then_normal", { action = "pane.focus", args = { direction = d[2] } })
  rex.bind("tmux/" .. d[2], "then_normal", { action = "pane.focus", args = { direction = d[2] } })
end
rex.bind("tmux/o", "pane.focus_next")
rex.bind("tmux/x", "then_normal", { action = "pane.close" })
