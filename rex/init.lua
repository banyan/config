-- Rex's pane.close is unavailable on a tab's last pane,
-- so that case closes the tab instead.
rex.action{
  name = "kill_pane",
  title = "Close Pane, or Tab on Its Last Pane",
  run = function()
    local view = assert(rex.session.view{})
    local panes = 0
    for _, window in ipairs(view.windows) do
      if window.window_id == view.active_window_id then
        for _, layer in ipairs(window.layers) do
          panes = panes + #layer.blocks
        end
      end
    end
    if panes == 0 then
      error("kill_pane: the active tab has no panes")
    end
    rex.client.queue(panes > 1 and "pane.close" or "client.tab.close")
  end,
}

-- prefix: ctrl+t

-- back to the pane focused before this one, in any tab or session
rex.bind("ctrl+t>ctrl+t", "client.navigate.back")
rex.bind("ctrl+t>a", "client.navigate.back")

rex.bind("ctrl+t>s", "pane.split", { direction = "down" })
rex.bind("ctrl+t>v", "pane.split", { direction = "right" })

rex.bind("ctrl+t>h", "pane.focus", { direction = "left" })
rex.bind("ctrl+t>j", "pane.focus", { direction = "down" })
rex.bind("ctrl+t>k", "pane.focus", { direction = "up" })
rex.bind("ctrl+t>l", "pane.focus", { direction = "right" })

rex.bind("ctrl+t>ctrl+h", "pane.resize", { amount = 9, direction = "left" })
rex.bind("ctrl+t>ctrl+j", "pane.resize", { amount = 7, direction = "down" })
rex.bind("ctrl+t>ctrl+k", "pane.resize", { amount = 7, direction = "up" })
rex.bind("ctrl+t>ctrl+l", "pane.resize", { amount = 9, direction = "right" })

rex.bind("ctrl+t>shift+n", "session.next")
rex.bind("ctrl+t>shift+p", "session.previous")

rex.bind("ctrl+t>shift+\\", "pane.balance")
rex.bind("ctrl+t>shift+-", "pane.balance")
rex.bind("ctrl+t>shift+8", "pane.balance")

rex.bind("ctrl+t>ctrl+c", "client.tab.new")
rex.bind("ctrl+t>ctrl+n", "client.tab.next")
rex.bind("ctrl+t>ctrl+p", "client.tab.previous")
rex.bind("ctrl+t>shift+q", "pane.move_to_new_tab")
rex.bind("ctrl+t>x", "kill_pane")
rex.bind("ctrl+t>shift+x", "session.undo_close")
rex.bind("ctrl+t>c", "client.tab.new")
rex.bind("ctrl+t>r", "client.config.reload")

-- repeat mode (ctrl+t ctrl+r enters, enter/escape leaves)
rex.mode("repeat", { exclusive = true })
rex.bind("ctrl+t>ctrl+r", "client.mode.enter", { name = "repeat" })
rex.bind("repeat/enter", "client.mode.exit")
rex.bind("repeat/escape", "client.mode.exit")
rex.bind("repeat/ctrl+h", "pane.resize", { amount = 9, direction = "left" })
rex.bind("repeat/ctrl+j", "pane.resize", { amount = 7, direction = "down" })
rex.bind("repeat/ctrl+k", "pane.resize", { amount = 7, direction = "up" })
rex.bind("repeat/ctrl+l", "pane.resize", { amount = 9, direction = "right" })

-- tabs
rex.bind("ctrl+t>n", "client.tab.next")
rex.bind("ctrl+t>p", "client.tab.previous")
for index = 1, 9 do
  rex.bind("ctrl+t>" .. index, "client.tab.goto", { index = index })
end
rex.bind("ctrl+t>,", "client.tab.rename")

-- Claude Code names a conversation once, early on, and the tab shows that
-- name. This types /rename, which names it again from the whole history.
-- A draft in the input survives: ctrl+s stashes it before the command and
-- puts it back after. On an empty input ctrl+s would instead bring back an
-- older stash and send it along, so an "x" goes in first and is deleted
-- last. Claude Code keeps one stash, so an older one is lost.
rex.action{
  name = "agent_rename",
  title = "Rename Claude Code Conversation from Its History",
  run = function(ctx)
    local terminal = "com.superlogical.terminal"
    local status = assert(rex.block.call(terminal, "program_status", {
      block_id = ctx.block_id,
    }))
    local state
    for _, record in ipairs(status.records) do
      if record.app == "claude-code" then
        state = record.state
      end
    end
    if state == nil then
      error("agent_rename: the focused pane is not running Claude Code", 0)
    end
    -- a dialog has the keyboard then, and Enter would answer it
    if state == "blocked" then
      error("agent_rename: Claude Code is waiting for an answer", 0)
    end
    assert(rex.block.call(terminal, "write", {
      block_id = ctx.block_id,
      data = "x\19/rename\r\19\127",
    }))
  end,
}
rex.bind("ctrl+t>shift+,", "agent_rename")
rex.bind("ctrl+t>shift+7", "client.tab.close")

rex.bind("ctrl+t>z", "pane.zoom")
rex.bind("ctrl+t>o", "pane.focus_next")
rex.bind("ctrl+t>shift+1", "pane.move_to_new_tab")

-- back to the session focused before this one, like tmux's prefix L
rex.action{
  name = "last_session",
  title = "Go to Last Session",
  run = function(ctx)
    local result = assert(rex.call("focus_history.reverse", {
      not_session_id = assert(ctx.session_id, "last_session: no current session"),
    }))
    if result.reversed then
      rex.client.queue("session.select", { session_id = result.session_id })
    end
  end,
}
rex.bind("ctrl+t>shift+l", "last_session")
rex.bind("ctrl+t>w", "session.switch")
rex.bind("ctrl+t>shift+4", "session.rename")

-- copy mode (vi keys are Rex's default there)
rex.bind("ctrl+t>[", "pane.copy_mode.enter")
rex.bind("ctrl+t>ctrl+[", "pane.copy_mode.enter")
rex.bind("ctrl+t>]", "pane.paste")

rex.bind("ctrl+t>shift+;", "client.palette.toggle")
rex.bind("ctrl+t>shift+/", "client.key_hints.show")

-- Rex sends ctrl+i as CSI 105;5u, which zsh prints as "05;5u"; make it Tab again
rex.bind("ctrl+i", "pane.send_key", { key = "tab" })

-- yomux's notification hotkey: go to the pane whose agent is waiting for an
-- answer, else the one that finished or failed most recently, in any tab or
-- session. A pane counts until this key has shown it once or it is the pane
-- already in front, so pressing again goes to the next one, and with none
-- left the key does nothing.
local shown = {} -- block ID -> updated_at of the status report already shown

-- a waiting agent comes before a finished one; otherwise the newer report
-- does. updated_at is RFC 3339 from one server clock, so it sorts as text.
local function more_urgent(a, b)
  if (a.state == "blocked") ~= (b.state == "blocked") then
    return a.state == "blocked"
  end
  return a.updated_at > b.updated_at
end

rex.action{
  name = "next_attention",
  title = "Go to Next Pane Needing Attention",
  run = function(ctx)
    -- a CLI connection joins no session, and session calls fail until it does
    if ctx.origin == "api" then
      assert(rex.call("session.attach_all", { event_scope = "session" }))
    end
    local target
    for _, session in ipairs(assert(rex.call("session.list")).sessions) do
      local listed = assert(rex.call("session.list_blocks", {
        session_id = session.session_id,
      }))
      for _, block in ipairs(listed.blocks) do
        if block.creator_name == "com.superlogical.terminal"
          and block.placement == "placed" then
          local status = assert(rex.call("block.method", {
            session_id = session.session_id,
            block_id = block.block_id,
            method = "program_status",
          }))
          local report
          for _, record in ipairs(status.records) do
            if (record.state == "blocked" or record.state == "error"
                or record.state == "done")
              and (report == nil or more_urgent(record, report)) then
              report = record
            end
          end
          if report ~= nil and block.block_id == ctx.block_id then
            shown[block.block_id] = report.updated_at
          elseif report ~= nil and shown[block.block_id] ~= report.updated_at
            and (target == nil or more_urgent(report, target)) then
            target = {
              session_id = session.session_id,
              window_id = block.window_id,
              block_id = block.block_id,
              state = report.state,
              updated_at = report.updated_at,
            }
          end
        end
      end
    end
    if target == nil then
      return
    end
    shown[target.block_id] = target.updated_at
    assert(rex.call("session.focus_block", {
      session_id = target.session_id,
      block_id = target.block_id,
    }))
    rex.client.queue("session.select", {
      session_id = target.session_id,
      window_id = target.window_id,
    })
  end,
}
-- Rex only sees this key while it is the frontmost app. From other apps,
-- Karabiner-Elements catches cmd+' and runs this action through the CLI.
rex.bind("cmd+'", "next_attention")
