extends RefCounted
## One currency mark everywhere; vector tab icons remain sharp at every UI scale.
const TOKEN := "◈"
const PATHS := {
	"unknown": '<path d="M12 2l9 5v10l-9 5-9-5V7zM9 9a3 3 0 1 1 4 3l-1 2M12 17v.2"/>',
	"grenade": '<path d="M8 8h8l3 5v5l-3 4H8l-3-4v-5zM9 8V4h6v4M10 2h6l5 5M6 14h12M12 9v12"/>',
	"free": '<path d="M10 12H3m0 0 4-4m-4 4 4 4M14 12h7m0 0-4-4m4 4-4 4M12 10V2m0 0L9 5m3-3 3 3M12 14v8m0 0-3-3m3 3 3-3"/>',
	"hold": '<path d="M5 22V3h9l2 3h5v10h-8l-2-3H5M2 22h7"/>',
	"follow": '<path d="M3 10l9-7 9 7M3 18l9-7 9 7M12 16v6"/>',
	"play": '<path d="M3 4l10 8L3 20z M13 4l9 8-9 8"/>',
	"settings": '<path d="M4 5h16M4 12h16M4 19h16 M8 2v6 M16 9v6 M10 16v6"/>',
	"keyboard": '<rect x="2" y="5" width="20" height="14" rx="2"/><path d="M6 9h1M11 9h1M16 9h2M6 12h1M11 12h1M16 12h2M7 16h10"/>',
	"board": '<path d="M3 20V10h5v10M10 20V4h5v16M17 20v-7h4v7M2 21h20"/>',
	"exit": '<path d="M11 3H4v18h7M9 12h13M17 7l5 5-5 5"/>',
	"close": '<path d="M5 5l14 14M19 5L5 19"/>',
	"back": '<path d="M11 4l-8 8 8 8M4 12h17"/>',
	"test": '<path d="M3 8V3h5M16 3h5v5M3 16v5h5M16 21h5v-5M6 12h12M12 6v12M8 8h8v8H8z"/>',
	"notes": '<path d="M5 2h10l4 4v16H5zM14 2v6h5M8 11h8M8 15h8M8 19h5"/>',
	"skins": '<path d="M6 12V8a6 6 0 0 1 12 0v4l-3 4H9zM6 9h12M10 12h4M7 16l-4 2-1 4h20l-1-4-4-2M9 17l3 3 3-3"/>',
	"weapons": '<path d="M3 10h15l3 2-2 2h-7l-2 5H7l1-5H3zM14 8h4v2"/>',
	"sidearms": '<path d="M4 7h16v5H12l-2 7H6l2-9H4zM14 12v3h-4"/>',
	"heavy": '<path d="M2 8h20v6H10l-2 5H5l1-5H2zM12 14v5h7v-5M3 5v3M19 5v3"/>',
	"melee": '<path d="M5 20l5-5M8 13l3 3M10 14C17 12 20 8 20 3c-5 1-9 4-10 11z"/>',
	"class": '<path d="M4 3l8 3 8-3v11l-8 7-8-7zM7 9l5 3 5-3M7 13l5 3 5-3"/>',
	"mods": '<path d="M3 8l5-5h8l5 5v8l-5 5H8l-5-5zM9 9h6v6H9zM12 2v4M2 12h4M18 12h4M12 18v4"/>',
	"kill": '<circle cx="12" cy="12" r="7"/><path d="M12 2v6M12 16v6M2 12h6M16 12h6"/>',
	"headshot": '<path d="M7 14V8a5 5 0 0110 0v6l-2 3v4H9v-4zM12 5v4M5 11h5M14 11h5"/><circle cx="12" cy="11" r="4"/>',
	"downed": '<circle cx="7" cy="6" r="3"/><path d="M6 10l4 4H5l-3 6M10 14l2 6M16 7h4M18 5v4M18 13v8M15 18l3 3 3-3"/>',
	"gear": '<path d="M7 2l2 5h6l2-5 4 3-2 6v10H5V11L3 5zM8 11h8M8 15h8M8 18h8"/>',
	"use": '<path d="M10 3h6v4h-6zM10 7l-3 4v7l4 3h5l4-4-1-7-3-3M16 4h5v4"/>',
	"team": '<path d="M9 3a3 3 0 1 0 .1 0M16 5a2.5 2.5 0 1 1 0 5M2 20v-4l4-4h6l4 4v4zM17 13l4 3v4h-2"/>',
	"syringe": '<path d="M14 3l7 7M16 8l-3 3M10 7l7 7M11 9l-7 7 4 4 7-7M6 18l-4 4M9 12l2 2"/>',
	"heal": '<path d="M8 3h8v4l4 5v7l-3 3H7l-3-3v-7l4-5zM8 7h8M12 11v7M8.5 14.5h7"/>',
	"flashbang": '<path d="M7 8h10l1 13H6zM9 8V4h6v4M4 6L2 4M19 6l3-3M9 12h6M9 16h6M12 1v1"/>',
	"molotov": '<path d="M8 6h6v6l3 3v7H5v-7l3-3zM8 9h6M6 17h10M13 6l3-3 2 3 3-5"/>',
	"claymore": '<path d="M2 8q10-4 20 0v9q-10-4-20 0zM8 15l-4 7M16 15l4 7M8 10h8"/>',
	"medpack": '<path d="M3 7h18v14H3zM8 7V3h8v4M12 11v6M9 14h6M5 10v8M19 10v8"/>',
	"crate": '<path d="M2 7l10-4 10 4v11l-10 4-10-4zM2 7l10 4 10-4M2 11l10 4 10-4M12 11v11M7 5l10 4v11M7 9v11"/>',
	"locker": '<path d="M4 2h16v19H4zM12 2v19M7 6h2M15 6h2M7 9h2M15 9h2M9 13v3M15 13v3M6 21v1M18 21v1"/>',
	"mask": '<path d="M4 4l8-2 8 2 2 10-5 7H7l-5-7zM6 8h5v5H6zM13 8h5v5h-5zM9 17h6M12 16v4"/>',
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
		var path: String = PATHS.get(kind, PATHS.unknown)
		picture.load_svg_from_string('<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24"><g fill="none" stroke="#eef4f6" stroke-width="1.85" stroke-linecap="round" stroke-linejoin="round">%s</g></svg>' % path, 3.0)
		textures[kind] = ImageTexture.create_from_image(picture)
	return textures[kind]

## Baked, transparent renders of real items. Use one texture across all reward screens.
static func item(id: String) -> Texture2D:
	var key := "item/" + id
	if not textures.has(key):
		var path := "res://assets/menu/items/%s.res" % id
		textures[key] = load(path) if ResourceLoader.exists(path) else null
	return textures[key]
