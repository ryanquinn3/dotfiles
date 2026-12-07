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
