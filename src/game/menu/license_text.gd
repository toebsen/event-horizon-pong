class_name LicenseText
extends RefCounted
## The text of the Licenses screen: this game's credits, then Godot's notice, then every
## component Godot bundles with its license.

## This game's own credits. `test_licenses` checks that every component `CREDITS.md` lists under
## "Shipped with the game" appears here.
const GAME_CREDITS := (
	"Event Horizon Pong is made by toebsen. The code is MIT licensed; assets and branding are reserved.\n\n"
	+ "Godot Engine (MIT)\n"
	+ "Every build contains the Godot Engine. Its notice follows below, with the components Godot "
	+ "bundles under their own licenses: FreeType, HarfBuzz, ICU, Mbed TLS, OggVorbis, libpng, zlib, "
	+ "Zstandard, Jolt Physics, ENet, SDL, and the Open Sans, Noto Sans and Inter fonts.\n\n"
	+ "The game uses no other third-party code, fonts, images or sounds. "
	+ "All sounds are rendered from the project's own script."
)

const _HEADING_SIZE := 30


## BBCode for a RichTextLabel: credits, `Engine.get_license_text()`, then
## `Engine.get_copyright_info()` grouped by component, each followed by its license from
## `Engine.get_license_info()`.
static func build() -> String:
	var out := _heading("Event Horizon Pong") + "\n" + _escape(GAME_CREDITS) + "\n\n"
	out += _heading("Godot Engine") + "\n" + _escape(Engine.get_license_text()) + "\n\n"
	out += _heading("Third-party components") + "\n"
	for part in Engine.get_copyright_info():
		var info := part as Dictionary
		out += "\n[b]%s[/b]\n" % _escape(str(info.get("name", "")))
		for entry in info.get("parts", []) as Array:
			var item := entry as Dictionary
			for line in item.get("copyright", []) as Array:
				out += "(c) %s\n" % _escape(str(line))
			out += "License: %s\n" % _escape(str(item.get("license", "")))
	out += "\n" + _heading("Licenses") + "\n"
	var licenses := Engine.get_license_info()
	var ids := licenses.keys()
	ids.sort()
	for id in ids:
		out += "\n[b]%s[/b]\n%s\n" % [_escape(str(id)), _escape(str(licenses[id]))]
	return out


static func _heading(text: String) -> String:
	return (
		"[font_size=%d][color=#%s]%s[/color][/font_size]"
		% [_HEADING_SIZE, Settings.palette().player_text.to_html(false), text]
	)


## `[lb]` is BBCode's escape for a literal `[`; a lone `]` is already literal.
static func _escape(text: String) -> String:
	return text.replace("[", "[lb]")
