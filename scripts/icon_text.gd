extends RefCounted
## Text that shows relics and cores as icons. Write {relic} or {core} where one
## belongs.

const ICONS := {
	"{relic}": "res://assets/relic.png",
	"{core}": "res://assets/core_icon.png",
}


static func bbcode(text: String) -> String:
	for token: String in ICONS:
		text = text.replace(token, "[img]%s[/img]" % ICONS[token])
	return text


## A centred line or block of such text that lets clicks through.
static func label(area: Rect2, font_size: int) -> RichTextLabel:
	var made := RichTextLabel.new()
	made.bbcode_enabled = true
	made.scroll_active = false
	made.mouse_filter = Control.MOUSE_FILTER_IGNORE
	made.position = area.position
	made.size = area.size
	made.add_theme_font_size_override("normal_font_size", font_size)
	return made


static func set_text(target: RichTextLabel, text: String) -> void:
	target.text = "[center]%s[/center]" % bbcode(text)
