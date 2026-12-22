class_name UITheme
extends RefCounted
## Общие помощники оформления мобильного UI и расчёта безопасной зоны (notch/вырезы/жесты).

static func make_box(bg: Color, border: Color = Color(1, 1, 1, 0.14), radius: int = 12, pad_h: int = 12, pad_v: int = 8) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad_h
	sb.content_margin_right = pad_h
	sb.content_margin_top = pad_v
	sb.content_margin_bottom = pad_v
	return sb

static func style_btn(btn: Button, bg: Color, border: Color = Color(1, 1, 1, 0.2), font_size: int = 18, radius: int = 10) -> void:
	btn.add_theme_font_size_override("font_size", font_size)
	btn.add_theme_stylebox_override("normal", make_box(bg, border, radius, 12, 8))
	btn.add_theme_stylebox_override("hover", make_box(bg.lightened(0.10), border.lightened(0.2), radius, 12, 8))
	btn.add_theme_stylebox_override("pressed", make_box(bg.darkened(0.14), border, radius, 12, 8))
	btn.add_theme_stylebox_override("disabled", make_box(Color(0.13, 0.15, 0.20, 0.55), Color(1, 1, 1, 0.08), radius, 12, 8))
	btn.add_theme_color_override("font_disabled_color", Color(0.55, 0.60, 0.68, 0.7))

static func get_safe_margins(viewport: Viewport) -> Dictionary:
	var out := {"left": 12.0, "top": 10.0, "right": 12.0, "bottom": 10.0}
	if OS.get_name() != "Android" and OS.get_name() != "iOS":
		return out
	var safe: Rect2i = DisplayServer.get_display_safe_area()
	var win_size: Vector2i = DisplayServer.window_get_size()
	if win_size.x <= 0 or win_size.y <= 0 or safe.size.x <= 0 or safe.size.y <= 0:
		return out
	var vp_size: Vector2 = viewport.get_visible_rect().size
	var sx: float = vp_size.x / float(win_size.x)
	var sy: float = vp_size.y / float(win_size.y)
	out["left"] = maxf(12.0, float(safe.position.x) * sx)
	out["top"] = maxf(10.0, float(safe.position.y) * sy)
	out["right"] = maxf(12.0, float(win_size.x - safe.end.x) * sx)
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
