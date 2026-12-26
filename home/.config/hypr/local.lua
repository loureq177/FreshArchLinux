-- This laptop (Lenovo Legion): see local.lua.example in the dotfiles.
return {
	keyboard = {
		layout = "pl",
		-- Left Alt acts as Super and the other way round.
		options = "altwin:swap_lalt_lwin",
	},

	env = function(set)
		set("OCR_LANG", "pol+eng")
	end,

	binds = function(bind, exec)
		-- The Legion's PrtSc without Fn in hotkey mode: KEY_SELECTIVE_SCREENSHOT, no keysym.
		bind("code:642", "Screenshot", exec("~/.local/libexec/hal/screenshot region"))
		bind("SHIFT + code:642", "Screenshot of the screen", exec("~/.local/libexec/hal/screenshot fullscreen"))
	end,

	laptop = { output = "desc:BOE 0x0998" },

	-- `laptop`: where the panel goes while this monitor is connected. Under the
	-- 2560x1440 iiyama, centred ((2560 - 1920) / 2 = x 320), or left of the row
	-- of two 1920x1080 HPs.
	monitors = {
		{
			output = "desc:iiyama Corporation PL2792Q 1152011401936",
			position = "0x0",
			laptop = "320x1440",
		},
		{
			output = "desc:Hewlett Packard HP E231 6CM4310BTR",
			position = "0x0",
			laptop = "-1920x0",
		},
		{ output = "desc:Hewlett Packard HP E231 6CM3252T9W", position = "1920x0" },
	},

	-- Pin Legion internal ALC287 mic to 36% (+30 dB Capture, 0 dB Boost, +3.4 dB SW)
	-- directly by ALSA node so the noise-canceled virtual source stays at unity (100%).
	autostart = {
		"pactl set-source-volume alsa_input.pci-0000_06_00.6.analog-stereo 36%",
	},
}
