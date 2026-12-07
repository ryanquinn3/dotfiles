-- Rex config migrated from tmux (~/.tmux.conf and the files it loads) and Ghostty.

-- tmux (prefix ctrl+s)
rex.bind("ctrl+s>ctrl+s", "pane.send_key", { key = "ctrl+s" })                -- ~/.tmux.conf:5
rex.bind("ctrl+s>shift+\\", "pane.split", { direction = "right" })            -- ~/.tmux.conf:8
rex.bind("ctrl+s>-", "pane.split", { direction = "down" })                    -- ~/.tmux.conf:9
rex.bind("ctrl+s>r", "client.config.reload")                                  -- ~/.tmux.conf:23
rex.bind("shift+left", "client.tab.previous")                                 -- ~/.tmux.conf:32
rex.bind("shift+right", "client.tab.next")                                    -- ~/.tmux.conf:33

-- Ghostty: text bindings that send a single key
rex.bind("cmd+s", "pane.send_key", { key = "ctrl+alt+shift+s" })              -- ghostty/config:18  \x1b[115;8u
rex.bind("shift+enter", "pane.send_key", { key = "alt+enter" })               -- ghostty/config:47  \x1b\r

-- Ona environments are Rex hosts, rather than local sessions wrapping tmux.
local function ona_command(argv, timeout)
  local result, err = rex.exec(argv, { timeout = timeout or 120 })
  if not result then error(err, 0) end
  if not result.ok then
    local detail = result.stderr ~= "" and result.stderr or result.stdout
    if result.timed_out then detail = "command timed out: " .. argv[1] .. "\n" .. detail end
    error(detail ~= "" and detail or (argv[1] .. " exited with code " .. result.code), 0)
  end
  return result.stdout
end

local function ona_json(argv, timeout)
  local value, err = rex.json.decode(ona_command(argv, timeout))
  if not value then error(err or "Invalid JSON response", 0) end
  return value
end

rex.action{
  name = "connect_ona_environment",
  title = "Connect to Ona environment",
  category = "Ona",
  run = function()
    local environments = ona_json({ "ona", "env", "list", "-o", "json" }, 60)
    table.sort(environments, function(a, b)
      return ((a.metadata or {}).lastStartedAt or "") > ((b.metadata or {}).lastStartedAt or "")
    end)
    local items = {}
    for _, env in ipairs(environments) do
      if env.id then
        local phase = ((env.status or {}).phase or "unknown"):gsub("^ENVIRONMENT_PHASE_", ""):lower()
        items[#items + 1] = { id = env.id, title = (env.metadata or {}).name or env.id:sub(1, 8), subtitle = phase }
      end
    end
    if #items == 0 then error("No Ona environments found", 0) end
    local id, why = rex.ui.pick{ title = "Connect to Ona environment", items = items }
    if not id then
      if why == "cancelled" then return end
      error("Ona picker: " .. (why or "no selection"), 0)
    end
    if not id:match("^[%w-]+$") then error("Invalid Ona environment ID", 0) end
    local host = id .. ".gitpod.environment"
    local endpoint = "ssh://" .. host

    -- SSH starts the Ona environment. Only install when rex is actually absent;
    -- SSH/authentication failures must not be mistaken for a missing install.
    local check, err = rex.exec({ "ssh", "-o", "BatchMode=yes", host,
      'command -v rex >/dev/null 2>&1 || test -x "$HOME/.local/bin/rex" || exit 42' }, { timeout = 120 })
    if not check then error(err, 0) end
    if not check.ok then
      if check.code == 42 and not check.timed_out then
        ona_command({ "rex", "server", "install", "--yes", endpoint }, 300)
      else
        error("Ona SSH failed: " .. (check.timed_out and "timed out" or check.stderr), 0)
      end
    end

    -- Use the CLI's home-aware host list, including hosts created by install.
    local hosts = ona_json({ "rex", "hosts", "list", "--json" })
    local label
    for _, entry in ipairs(hosts.hosts or {}) do
      local saved = entry.host or {}
      for _, address in ipairs(saved.endpoints or {}) do
        if address == endpoint then label = saved.label; break end
      end
      if label then break end
    end
    if not label then
      label = host
      ona_command({ "rex", "hosts", "add", label, endpoint })
    end

    local sessions = ona_json({ "rex", "-S", endpoint, "session", "ls", "--json" }).sessions or {}
    local session = sessions[1]
    for _, candidate in ipairs(sessions) do
      if candidate.label == "main" then session = candidate; break end
    end
    if not session then
      session = ona_json({ "rex", "-S", endpoint, "new", "main", "--json" })
    end
    if not session.session_id then error("Rex did not return a remote session ID", 0) end
    rex.client.queue("client.host.connect", { host = label })
    rex.client.queue("session.select", { session_id = session.session_id })
  end,
}
