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
-- rex.log is a no-op in config actions. Keep a local trace without command
-- output (the environment listing and SSH diagnostics can contain private data).
local function ona_trace(message)
  local file = io.open(os.getenv("HOME") .. "/Library/Logs/rex-ona-connect.log", "a")
  if not file then return end
  file:write(os.date("!%Y-%m-%dT%H:%M:%SZ"), " ", message, "\n")
  file:close()
end

local function ona_exec(argv, timeout)
  -- The Mac app doesn't inherit the terminal's Homebrew and Rex CLI paths.
  local path = os.getenv("PATH") or "/usr/bin:/bin"
  local rex_bin = os.getenv("HOME") .. "/Library/Application Support/com.superlogical.rex/RexServer/Versions/Current/Rex Server.app/Contents/MacOS"
  local step = argv[1] == "ssh" and "ssh probe" or table.concat(argv, " ", 1, 3)
  if argv[2] == "-S" then step = "remote rex " .. argv[4] end
  ona_trace("start: " .. step)
  local result, err = rex.exec(argv, { timeout = timeout or 120,
    env = { PATH = path .. ":/opt/homebrew/bin:/usr/local/bin:" .. rex_bin } })
  ona_trace(step .. ": " .. (not result and "could not launch" or result.timed_out and "timed out" or "exit " .. tostring(result.code)))
  return result, err
end

local function ona_command(argv, timeout)
  local result, err = ona_exec(argv, timeout)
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
  name = "create_ona_environment",
  title = "Create Ona environment",
  category = "Ona",
  run = function()
    local choice, why = rex.ui.pick{
      title = "Create a new Ona environment?",
      items = {{ id = "create", title = "Create environment", subtitle = "Runs ona_create and adds a Rex host" }},
    }
    if not choice then
      if why == "cancelled" then return end
      error("Ona confirmation: " .. (why or "no selection"), 0)
    end
    ona_trace("--- Create Ona environment ---")
    -- ona_create sets the CLI context only after a successful creation.
    local output = ona_command({ "/bin/zsh", "-ic", 'ona_create || exit $?; id=$(ona env get -f id) || exit $?; printf "\\nREX_ONA_CREATED_ID=%s\\n" "$id"' }, 1800)
    local id = output:match("\nREX_ONA_CREATED_ID=([%w-]+)\n")
    if not id then error("Environment creation completed, but its ID could not be determined. Check Ona before retrying.", 0) end
    ona_trace("created env=" .. id)
    local label = id .. ".ona.environment"
    local endpoint = "ssh://" .. label
    local hosts = ona_json({ "rex", "hosts", "list", "--json" })
    local found = false
    for _, entry in ipairs(hosts.hosts or {}) do
      for _, address in ipairs((entry.host or {}).endpoints or {}) do
        if address == endpoint then label = entry.host.label; found = true; break end
      end
      if found then break end
    end
    if not found then
      local ok, err = pcall(ona_command, { "rex", "hosts", "add", label, endpoint })
      if not ok then error("Environment " .. id .. " was created, but adding its Rex host failed: " .. tostring(err), 0) end
    end
    ona_trace("created host=" .. label)
    rex.ui.pick{
      title = "Environment created — connect this host in Rex",
      items = {{ id = "ok", title = label, subtitle = "Connect in Remote Hosts; install Rex server if needed" }},
    }
  end,
}

rex.action{
  name = "connect_ona_environment",
  title = "Connect to Ona environment",
  category = "Ona",
  run = function()
    ona_trace("--- Connect to Ona environment ---")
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
      ona_trace("picker closed without a selection")
      if why == "cancelled" then return end
      error("Ona picker: " .. (why or "no selection"), 0)
    end
    if not id:match("^[%w-]+$") then error("Invalid Ona environment ID", 0) end
    ona_trace("selected env=" .. id)
    local host = id .. ".ona.environment"
    local endpoint = "ssh://" .. host

    -- SSH starts the Ona environment. Only install when rex is actually absent;
    -- SSH/authentication failures must not be mistaken for a missing install.
    local check, err = ona_exec({ "ssh", "-o", "BatchMode=yes", host,
      'command -v rex >/dev/null 2>&1 || test -x "$HOME/.local/bin/rex" || exit 42' }, 120)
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
    -- Rex.app currently rejects client.host.connect from actions. Make the
    -- remaining manual step visible instead of silently queuing a no-op.
    ona_trace("remote session=" .. session.session_id .. "; awaiting manual host connection")
    rex.ui.pick{
      title = "Environment ready — connect this host in Rex",
      items = {{ id = "ok", title = label, subtitle = "Connect in Remote Hosts, then open " .. (session.label or "the remote session") }},
    }
  end,
}
