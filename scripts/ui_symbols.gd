extends RefCounted
## One currency mark everywhere; vector tab icons remain sharp at every UI scale.
const TOKEN := "◈"
const PATHS := {
	"play": '<path d="M7 3l14 9-14 9z"/>',
	"settings": '<circle cx="12" cy="12" r="4"/><path d="M12 2v3M12 19v3M2 12h3M19 12h3M5 5l2 2M17 17l2 2M5 19l2-2M17 7l2-2"/>',
	"keyboard": '<rect x="2" y="5" width="20" height="14" rx="2"/><path d="M6 9h1M11 9h1M16 9h2M6 12h1M11 12h1M16 12h2M7 16h10"/>',
	"board": '<path d="M7 3h10v7a5 5 0 01-10 0zM7 5H3v3a4 4 0 004 4M17 5h4v3a4 4 0 01-4 4M12 15v5M7 21h10"/>',
	"exit": '<path d="M10 3H4v18h6M11 12h11M18 8l4 4-4 4"/>',
	"close": '<path d="M5 5l14 14M19 5L5 19"/>',
	"back": '<path d="M14 4l-8 8 8 8M6 12h16"/>',
	"test": '<circle cx="12" cy="12" r="8"/><circle cx="12" cy="12" r="3"/><path d="M12 1v4M12 19v4M1 12h4M19 12h4"/>',
	"notes": '<path d="M5 3h14v18H5zM8 8h8M8 12h8M8 16h5"/>',
	"skins": '<circle cx="12" cy="7" r="4"/><path d="M4 22v-4a8 8 0 0116 0v4M8 12l4 4 4-4"/>',
	"weapons": '<path d="M3 10h15l3 2-2 2h-7l-2 5H7l1-5H3zM14 8h4v2"/>',
	"sidearms": '<path d="M4 7h16v5H12l-2 7H6l2-9H4zM14 12v3h-4"/>',
	"heavy": '<path d="M2 8h20v6H10l-2 5H5l1-5H2zM12 14v5h7v-5M3 5v3M19 5v3"/>',
	"melee": '<path d="M5 20l5-5M8 13l3 3M10 14C17 12 20 8 20 3c-5 1-9 4-10 11z"/>',
	"class": '<path d="M12 3l3 6 6 1-4 5 1 6-6-3-6 3 1-6-4-5 6-1z"/>',
	"mods": '<circle cx="12" cy="12" r="5"/><path d="M12 2v5M12 17v5M2 12h5M17 12h5"/>',
	"kill": '<circle cx="12" cy="12" r="7"/><path d="M12 2v6M12 16v6M2 12h6M16 12h6"/>',
	"headshot": '<path d="M7 14V8a5 5 0 0110 0v6l-2 3v4H9v-4zM12 5v4M5 11h5M14 11h5"/><circle cx="12" cy="11" r="4"/>',
	"downed": '<circle cx="7" cy="6" r="3"/><path d="M6 10l4 4H5l-3 6M10 14l2 6M16 7h4M18 5v4M18 13v8M15 18l3 3 3-3"/>',
	"gear": '<path d="M8 3H5l-2 6 3 3v9h12v-9l3-3-2-6h-3l-1 5H9zM8 13h8M8 17h8"/>',
	"use": '<path d="M10 3h6v4h-6zM10 7l-3 4v7l4 3h5l4-4-1-7-3-3M16 4h5v4"/>',
	"team": '<circle cx="8" cy="7" r="3"/><circle cx="17" cy="8" r="2.5"/><path d="M2 21v-5a6 6 0 0112 0v5M15 14a5 5 0 017 4v3"/>',
	"syringe": '<path d="M6 3l5 5M3 6l5 5M8 8l9 9M6 10l4-4 10 10-4 4zM19 19l3 3"/>',
	"heal": '<path d="M9 3h6v6h6v6h-6v6H9v-6H3V9h6z"/>',
	"flashbang": '<path d="M9 7h7l3 14H7zM9 3h8v4M3 5L1 3M21 6l2-2M4 11H1"/>',
	"molotov": '<path d="M11 3h4v7l5 10-3 2H7l-2-2 6-10zM15 5l5-3 2 3"/>',
	"claymore": '<path d="M3 7h18v9H3zM7 16l-2 6M17 16l2 6M12 7V2M8 11h8"/>',
	"medpack": '<path d="M3 8h18v12H3zM9 8V5h6v3M12 11v6M9 14h6"/>',
	"crate": '<path d="M3 8l9-5 9 5v9l-9 5-9-5zM3 8l9 5 9-5M12 13v9M7.5 5.5l9 5"/>',
	"locker": '<path d="M5 2h14v20H5zM12 2v20M9 9v3M15 9v3M5 18h14"/>',
	"mask": '<path d="M4 4h16l2 10-5 7H7l-5-7zM6 8h5v4H6zM13 8h5v4h-5zM10 17a2 2 0 104 0 2 2 0 00-4 0"/>',
	"speed": '<path d="M9 3l1 8 8 4c2 1 3 2 3 5H6l-1-8 1-9zM6 20v2h15v-2M1 6h3M1 10h3M1 14h3"/>',
	"gloves": '<path d="M7 21v-5l-3-5 2-1 3 3V4h2v7V2h2v9V3h2v8V5h2v10l-2 6zM7 18h8"/>',
	"harness": '<path d="M7 2v20M17 2v20M7 6h10M7 11h10M7 16h10M3 19h18M7 3C3 5 3 9 5 12M17 3c4 2 4 6 2 9"/>',
	"helmet": '<path d="M4 14V11a8 8 0 0116 0v3l-2 5H6zM6 12h12v4H6zM12 3v5"/>',
	"drop": '<path d="M12 2c4 6 7 9 7 13a7 7 0 01-14 0c0-4 3-7 7-13zM9 15a3 3 0 003 3"/>',
	"cloud": '<path d="M7 18a5 5 0 010-10 6 6 0 0111-1 5 5 0 011 11zM8 22h2M13 22h3"/>',
	"eye": '<path d="M1 12c4-6 7-8 11-8s7 2 11 8c-4 6-7 8-11 8s-7-2-11-8z"/><circle cx="12" cy="12" r="3.5"/>',
	"shield": '<path d="M12 2l9 3v7c0 5-4 8-9 10-5-2-9-5-9-10V5zM12 6v12"/>',
	"bolt": '<path d="M14 2L4 14h7l-1 8 10-12h-7z"/>',
	"wave": '<circle cx="12" cy="12" r="2.5"/><path d="M7 7a7 7 0 000 10M17 7a7 7 0 010 10M4 4a11 11 0 000 16M20 4a11 11 0 010 16"/>',
	"ghost": '<path d="M4 22V11a8 8 0 0116 0v11l-3-2-2.500 2-2.500-2-2.500 2-2.500-2zM9 10v2M15 10v2"/>',
	"scan": '<path d="M3 8V3h5M16 3h5v5M21 16v5h-5M8 21H3v-5M3 12h18M8 8h8v8H8z"/>',
	"tag": '<path d="M8 2h8l4 5v11a4 4 0 01-4 4H8a4 4 0 01-4-4V7zM8 13h8M8 17h5"/><circle cx="12" cy="7.500" r="1.800"/>',
	"backpack": '<path d="M7 6h10a3 3 0 013 3v12H4V9a3 3 0 013-3zM9 6V3h6v3M8 13h8v5H8z"/>'
}
static var textures: Dictionary = {}

static func money(amount: int) -> String:
	return "%d %s" % [amount, TOKEN]

static func icon(kind: String) -> Texture2D:
	if not textures.has(kind):
		var picture := Image.new()
		var path: String = PATHS.get(kind, PATHS.use)
		picture.load_svg_from_string('<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24"><g fill="none" stroke="#eef4f6" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round">%s</g></svg>' % path, 2.0)
		textures[kind] = ImageTexture.create_from_image(picture)
	return textures[kind]
