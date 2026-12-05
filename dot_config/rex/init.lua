local function focused_cwd(ctx)
  if not ctx.session_id or not ctx.block_id then
    error("Run this action from a focused terminal pane.", 0)
  end
  local proc, err = rex.block.call("com.superlogical.terminal", "process", {
    session_id = ctx.session_id,
    block_id = ctx.block_id,
  })
  if err ~= nil then error(err, 0) end
  local cwd = proc and proc.foreground and proc.foreground.cwd
  if not cwd then error("Could not determine the focused terminal's working directory.", 0) end
  return cwd
end

local function open_float(ctx, label, command)
  return rex.session.new_layer{
    session_id = ctx.session_id,
    bounds = { 0.05, 0.05, 0.90, 0.90 },
    focus = true,
    layout = rex.layout.block{
      flavor = "com.superlogical.terminal.shell",
      label = label,
      options = { command = command, cwd = focused_cwd(ctx) },
    },
  }
end

local function open_split(ctx, label, command)
  return rex.session.new_split{
    session_id = ctx.session_id,
    direction = "horizontal",
    side = "after",
    focus = true,
    layout = rex.layout.block{
      flavor = "com.superlogical.terminal.shell",
      label = label,
      options = { command = command, cwd = focused_cwd(ctx) },
    },
  }
end

rex.action{
  name = "lazygit_float",
  title = "LazyGit",
  category = "Tools",
  keywords = "git popup floating",
  run = function(ctx) return open_float(ctx, "lazygit", { "/bin/zsh", "-lic", "exec lazygit" }) end,
}
rex.action{
  name = "yazi_float",
  title = "File Viewer (Yazi)",
  category = "Tools",
  run = function(ctx) return open_float(ctx, "yazi", { "/bin/zsh", "-lic", "exec yazi" }) end,
}
rex.action{
  name = "hunk_review_all",
  title = "Review Viewer (all changed files)",
  category = "Tools",
  run = function(ctx) return open_split(ctx, "hunk", { "/bin/zsh", "-lic", "exec hunk diff HEAD --watch" }) end,
}
rex.action{
  name = "hunk_review_staged",
  title = "Review Viewer (staged files)",
  category = "Tools",
  run = function(ctx) return open_split(ctx, "hunk", { "/bin/zsh", "-lic", "exec hunk diff --staged --watch" }) end,
}
rex.action{
  name = "zed_here",
  title = "Open Editor (Zed)",
  category = "Tools",
  run = function(ctx)
    local cwd = focused_cwd(ctx)
    return rex.session.new_split{
      session_id = ctx.session_id,
      direction = "horizontal",
      side = "after",
      focus = true,
      layout = rex.layout.block{
        flavor = "com.superlogical.terminal.shell",
        label = "zed",
        options = { command = { "/bin/zsh", "-lic", "exec zed ." }, cwd = cwd },
      },
    }
  end,
}

rex.bind("ctrl+b>ctrl+alt+d", "hunk_review_all")
rex.bind("ctrl+b>ctrl+d", "hunk_review_staged")
rex.bind("ctrl+b>ctrl+f", "yazi_float")
rex.bind("ctrl+b>ctrl+g", "lazygit_float")
rex.bind("ctrl+b>ctrl+e", "zed_here")
