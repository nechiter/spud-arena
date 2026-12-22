class_name UITheme
extends RefCounted
## Премиальная мобильная тема Spud Arena 3.0: тактильные 3D-кнопки с фаской, стеклянные панели,
## кэш PNG-иконок и точный расчёт Safe Area для вырезов/камер/жестов Android.

static var _icon_cache: Dictionary = {}

static func get_icon(name: String) -> Texture2D:
	if _icon_cache.has(name):
		return _icon_cache[name]
	var path: String = "res://assets/ui/%s.png" % name
	if ResourceLoader.exists(path):
		var tex: Texture2D = load(path)
		_icon_cache[name] = tex
		return tex
	return null

static func make_icon_rect(name: String, sz: int = 24) -> TextureRect:
	var tr := TextureRect.new()
	tr.texture = get_icon(name)
	tr.custom_minimum_size = Vector2(sz, sz)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return tr

static func make_box(
	bg: Color,
	border: Color = Color(1, 1, 1, 0.14),
	radius: int = 14,
	pad_h: int = 14,
	pad_v: int = 10,
	bottom_bevel: int = 0
) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.border_width_left = 2
	sb.border_width_top = 2
	sb.border_width_right = 2
	sb.border_width_bottom = 2 + bottom_bevel
	sb.set_corner_radius_all(radius)
	sb.shadow_color = Color(0, 0, 0, 0.30)
	sb.shadow_size = 5
	sb.shadow_offset = Vector2(0, 3)
	sb.content_margin_left = pad_h
	sb.content_margin_right = pad_h
	sb.content_margin_top = pad_v
	sb.content_margin_bottom = pad_v
	return sb

static func make_pill(bg: Color, border: Color = Color(1, 1, 1, 0.18), pad_h: int = 12, pad_v: int = 5) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(18)
	sb.content_margin_left = pad_h
	sb.content_margin_right = pad_h
	sb.content_margin_top = pad_v
	sb.content_margin_bottom = pad_v
	return sb

static func style_btn(
	btn: Button,
	bg: Color,
	border: Color = Color(1, 1, 1, 0.25),
	font_size: int = 18,
	radius: int = 12,
	icon_name: String = ""
) -> void:
	btn.add_theme_font_size_override("font_size", font_size)
	btn.add_theme_color_override("font_color", Color("#f8fafc"))
	btn.add_theme_color_override("font_hover_color", Color("#ffffff"))
	btn.add_theme_color_override("font_pressed_color", Color("#e2e8f0"))
	btn.add_theme_color_override("font_disabled_color", Color(0.60, 0.66, 0.76, 0.65))
	btn.add_theme_constant_override("icon_max_width", maxi(20, font_size + 6))
	btn.add_theme_constant_override("h_separation", 8)

	var normal := make_box(bg, border, radius, 14, 9, 4)
	var hover := make_box(bg.lightened(0.11), border.lightened(0.22), radius, 14, 9, 4)
	var pressed := make_box(bg.darkened(0.12), border.darkened(0.1), radius, 14, 11, 0)
	pressed.shadow_size = 1
	var disabled := make_box(Color(0.11, 0.13, 0.19, 0.60), Color(1, 1, 1, 0.08), radius, 14, 9, 1)
	disabled.shadow_size = 0

	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", pressed)
	btn.add_theme_stylebox_override("disabled", disabled)
	btn.add_theme_stylebox_override("focus", hover)

	if icon_name != "":
		var tex := get_icon(icon_name)
		if tex != null:
			btn.icon = tex

static func get_safe_margins(viewport: Viewport) -> Dictionary:
	var out := {"left": 14.0, "top": 10.0, "right": 14.0, "bottom": 10.0}
	if OS.get_name() != "Android" and OS.get_name() != "iOS":
		return out
	var safe: Rect2i = DisplayServer.get_display_safe_area()
	var win_size: Vector2i = DisplayServer.window_get_size()
	if win_size.x <= 0 or win_size.y <= 0 or safe.size.x <= 0 or safe.size.y <= 0:
		return out
	var vp_size: Vector2 = viewport.get_visible_rect().size
	var sx: float = vp_size.x / float(win_size.x)
	var sy: float = vp_size.y / float(win_size.y)
	out["left"] = maxf(14.0, float(safe.position.x) * sx)
	out["top"] = maxf(10.0, float(safe.position.y) * sy)
	out["right"] = maxf(14.0, float(win_size.x - safe.end.x) * sx)
	out["bottom"] = maxf(10.0, float(win_size.y - safe.end.y) * sy)
	return out

static func apply_safe_area(margin: MarginContainer, viewport: Viewport, extra_h: int = 8, extra_v: int = 6) -> void:
	var m := get_safe_margins(viewport)
	margin.add_theme_constant_override("margin_left", int(m["left"]) + extra_h)
	margin.add_theme_constant_override("margin_top", int(m["top"]) + extra_v)
	margin.add_theme_constant_override("margin_right", int(m["right"]) + extra_h)
	margin.add_theme_constant_override("margin_bottom", int(m["bottom"]) + extra_v)

static func format_stats_dict(stats: Dictionary) -> String:
	var parts: PackedStringArray = []
	for k in stats.keys():
		var v: float = float(stats[k])
		if absf(v) < 0.01:
			continue
		var sign_str: String = "+" if v > 0.0 else ""
		var val_str: String = "%d" % int(roundf(v)) if absf(v - roundf(v)) < 0.05 else "%.1f" % v
		parts.append("%s%s %s" % [sign_str, val_str, Loc.stat_label(String(k))])
	return ", ".join(parts)
