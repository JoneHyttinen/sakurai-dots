-- Window rules wiki https://wiki.hypr.land/Configuring/Basics/Window-Rules/

-- Generic floating position
-- (FL Studio is excluded: centering breaks its popups and tool windows)
local flStudio = "^(fl64\\.exe)$"
hl.window_rule({
	match = { float = true, class = "negative:" .. flStudio, title = "negative:^$" },
	center = true,
	persistent_size = true,
})

-- Picture-in-Picture
hl.window_rule({
	match = { title = "^([Pp]icture[-\\s]?[Ii]n[-\\s]?[Pp]icture)(.*)$" },
	float = true,
	keep_aspect_ratio = true,
	size = { "max(monitor_w, monitor_h)*0.25", "min(monitor_w, monitor_h)*0.25" },
	pin = true,
})

-- Gaming
local gamingApps = "^(steam_app.*|gamescope)$"
local gamingWorkspace = "name:gaming"

hl.window_rule({ match = { content = "game" }, workspace = gamingWorkspace })
hl.window_rule({
	match = { xdg_tag = "^(.*game.*)$" },
	workspace = gamingWorkspace,
	fullscreen_state = 2,
	content = "game",
	sync_fullscreen = true,
})
hl.window_rule({ match = { class = gamingApps }, workspace = gamingWorkspace })
hl.window_rule({ match = { class = "^(steam)$", title = "^(Friends List)$" }, float = true })
hl.window_rule({
	match = { class = "^(steam)$", title = "^(Launching\\.{3})$" },
	float = true,
	center = true,
	workspace = gamingWorkspace,
})
hl.window_rule({
	match = {
		class = gamingApps,
		title = "^(.+)$",
		initial_title = "negative:^(.*\\\\home\\\\.*)$",
	},
	content = "game",
	decorate = false,
	fullscreen_state = 2,
	size = { "monitor_w", "monitor_h" },
	sync_fullscreen = true,
})
hl.window_rule({
	match = {
		class = "^(steam_app.*)$",
		initial_title = "^$",
	},
	center = true,
	float = true,
	fullscreen = false,
	fullscreen_state = 0,
	workspace = gamingWorkspace,
})

-- Apps
hl.window_rule({
	match = { class = "^(.*\\.exe)$", initial_class = "negative:" .. flStudio, float = true },
	monitor = PRIMARY_MONITOR,
	center = true,
	fullscreen_state = 0,
})
hl.window_rule({ match = { class = "^(.*[Ll]auncher.*)$" }, float = true, monitor = PRIMARY_MONITOR })
hl.window_rule({ match = { class = "^(vesktop|discord|Spotify)$" }, monitor = MONITOR2 })
hl.window_rule({ match = { class = "^(Spotify)$" }, opacity = "0.95 override" })
hl.window_rule({
	match = { class = "^(.*[Cc]alc.*)$" },
	float = true,
	size = { "max(monitor_w, monitor_h)*0.17", "min(monitor_w, monitor_h)*0.43" },
})
hl.window_rule({ match = { class = "^(org\\.kde\\.keditfiletype)$" }, float = true })
hl.window_rule({
	match = { class = "^(org\\.kde\\.ark)$" },
	size = { "max(monitor_w, monitor_h)*0.40", "min(monitor_w, monitor_h)*0.40" },
})
hl.window_rule({
	match = { class = "^(.*satty.*)$", title = "^(Satty)$" },
	min_size = { "max(monitor_w, monitor_h)*0.35", "min(monitor_w, monitor_h)*0.35" },
	float = true,
})
hl.window_rule({
	match = {
		class = "^(org\\.kde\\.dolphin)$",
		title = "negative:^(Moving.*|Create New.*|Extract.*|Compress.*|Copying.*|Progress.*|Configure.*|Properties.*|Choose\\sApplication.*)$",
	},
	float = true,
	size = { "max(monitor_w, monitor_h)*0.50", "min(monitor_w, monitor_h)*0.55" },
	move = {
		"max(20, min(cursor_x - (window_w*0.50), monitor_w - window_w + 20))", -- X axis clamping
		"max(20, min(cursor_y - 50, monitor_h - window_h + 20))", -- Y axis clamping
	},
})

-- Windowrule for stopping floating for menu windows for different apps

hl.window_rule({
	move = { "cursor_x", "cursor_y" },
	match = {
		class = "^(ghidra-.*)$",
		title = "^$",
		float = true,
	},
})

-- Correct flat structure for Hyprland Lua window rules
hl.window_rule({
	match = { class = "^(cs2)$" },
	immediate = true,
	fullscreen = true,
})

-- Opacity Overrides
-- local terminals = "^(kitty|ghostty|[Kk]onsole|Alacritty|gnome-terminal|xfce[0-9]?-terminal)$"

hl.window_rule({
	match = {
		class = "^(firefox|zen|firefox-developer-edition|org.wireshark.Wireshark|code|teams-for-linux|chromium|com.obsproject.Studio|VirtualBox Machine|urh|Godot)$",
	},
	opacity = "1.0 override",
})
-- hl.window_rule({ match = { class = terminals }, opacity = "1.0 override" }) -- Override opacity in favor of terminal settings for opacity. If your terminal doesn't support transparency, you can remove this rule.
hl.window_rule({
	match = { class = "^(mpv|org.kde.haruna|.*plex.*|org\\.kde\\.gwenview|.*vlc.*)$" },
	opacity = "1.0 override",
})
hl.window_rule({ match = { class = "^(Spotify|discord|vesktop)$" }, opacity = "0.98 override 0.88 override" })

-- The shell's own app windows (settings, keybinds): float, centered
hl.window_rule({
	name = "quickshell-windows",
	match = { title = "^(Quickshell Settings|Keybinds)$" },
	float = true,
	center = true,
})

hl.window_rule({ match = { class = "^(Emulator)$" }, float = true, center = true, opacity = "1.0 override" })
hl.window_rule({ match = { title = "^(DaVinci Resolve - demo_email)$" }, opacity = "1.0 override" })

-- Float Utility Windows
local floatApps = {
	{ class = "^(kvantummanager|qt[56]ct|nwg-look)$" },
	{ class = "^(org.pulseaudio.pavucontrol|blueman-manager|nm-applet|nm-connection-editor)$" },
	{ title = "^(Winetricks.*|Protontricks.*)$" },
}
for _, m in ipairs(floatApps) do
	hl.window_rule({ match = m, float = true })
end

-- Float Common Modals
local modalMatches = {
	{
		title = "^(Open|Authentication Required|Add Folder to Workspace|Choose Files|Save As|Confirm to replace files|File Operation Progress)$",
	},
	{ initial_title = "^(Open File)$" },
	{ class = "^([Xx]dg-desktop-portal-gtk)$" },
	{ title = "^(File Upload|Choose wallpaper|Library)(.*)$" },
	{ class = "^(.*dialog.*)$" },
	{ title = "^(.*dialog.*)$" },
	{ class = "^(hyprland-share-picker)$" },
}
for _, m in ipairs(modalMatches) do
	hl.window_rule({ match = m, float = true })
end

-- Ignore maximize requests from all apps. You'll probably like this.
hl.window_rule({
	name = "suppress-maximize-events",
	match = { class = ".*" },
	suppress_event = "maximize",
})

-- FL Studio (Wine). Must come after suppress-maximize-events so it wins.
-- Tile the main window so its floating tool windows always stay above it.
hl.window_rule({
	match = { class = flStudio, initial_title = "^(FL Studio.*)$" },
	float = false,
	opacity = "1.0 override",
})
-- Don't jump workspaces or steal focus when Wine re-activates a window
hl.window_rule({ match = { class = flStudio }, suppress_event = "maximize activate activatefocus" })
-- Untitled helper windows (drag icons etc.) must not take focus, or drag & drop breaks
hl.window_rule({ match = { class = flStudio, title = "^$" }, no_focus = true })

-- Fix some dragging issues with XWayland
hl.window_rule({
	name = "fix-xwayland-drags",
	match = {
		class = "^$",
		title = "^$",
		xwayland = true,
		float = true,
		fullscreen = false,
		pin = false,
	},
	no_focus = true,
})
