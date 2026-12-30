class_name IconGlyph
extends Control

var glyph_id: String = "star"
var glyph_color: Color = Color(1.0, 0.85, 0.35)

func setup(id: String, col: Color, sz: Vector2 = Vector2(28, 28)) -> IconGlyph:
	glyph_id = id
	glyph_color = col
	custom_minimum_size = sz
	size = sz
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	queue_redraw()
	return self

func set_glyph(id: String, col: Color) -> void:
	glyph_id = id
	glyph_color = col
	queue_redraw()

func _draw() -> void:
	var w := size.x
	var h := size.y
	var c := Vector2(w * 0.5, h * 0.5)
	var r := minf(w, h) * 0.42
	var col := glyph_color
	var hi := col.lightened(0.35)
	var lw := maxf(1.8, r * 0.20)

	match glyph_id:
		"star_bolt", "star":
			_draw_star(c, r, r * 0.44, 4, col)
			_draw_star(c, r * 0.55, r * 0.24, 4, Color(1, 1, 1, 0.9))
		"fireball":
			draw_circle(c + Vector2(0, r * 0.14), r * 0.62, col)
			draw_colored_polygon(PackedVector2Array([
				c + Vector2(-r * 0.52, r * 0.05),
				c + Vector2(-r * 0.12, -r * 0.95),
				c + Vector2(r * 0.20, -r * 0.35),
				c + Vector2(r * 0.42, -r * 0.72),
				c + Vector2(r * 0.56, r * 0.10)
			]), col)
			draw_circle(c + Vector2(0, r * 0.22), r * 0.34, Color(1.0, 0.94, 0.55))
		"frost_shards":
			for i in range(3):
				var ang := float(i) * PI / 3.0
				var dir := Vector2(cos(ang), sin(ang)) * r * 0.95
				draw_line(c - dir, c + dir, col, lw * 1.15)
				var perp := Vector2(-dir.y, dir.x).normalized() * r * 0.24
				draw_line(c + dir * 0.55, c + dir * 0.8 + perp, hi, lw * 0.7)
				draw_line(c + dir * 0.55, c + dir * 0.8 - perp, hi, lw * 0.7)
				draw_line(c - dir * 0.55, c - dir * 0.8 + perp, hi, lw * 0.7)
				draw_line(c - dir * 0.55, c - dir * 0.8 - perp, hi, lw * 0.7)
			draw_circle(c, r * 0.22, Color(0.92, 0.99, 1.0))
		"chain_lightning":
			draw_colored_polygon(PackedVector2Array([
				c + Vector2(r * 0.18, -r * 0.98),
				c + Vector2(-r * 0.48, r * 0.08),
				c + Vector2(r * 0.04, r * 0.08),
				c + Vector2(-r * 0.22, r * 0.98),
				c + Vector2(r * 0.52, -r * 0.12),
				c + Vector2(-r * 0.02, -r * 0.12)
			]), col)
		"arcane_tornado":
			for i in range(4):
				var y := c.y - r * 0.72 + float(i) * r * 0.44
				var rr := lerpf(r * 0.88, r * 0.26, float(i) / 3.0)
				draw_arc(Vector2(c.x, y), rr, 0.2, PI - 0.2, 16, col.lerp(hi, float(i) * 0.22), lw)
		"star_aura":
			draw_arc(c, r * 0.58, 0.0, TAU, 20, col, lw * 0.9)
			draw_circle(c, r * 0.34, hi)
			for i in range(8):
				var ang := float(i) * TAU / 8.0
				draw_line(c + Vector2(cos(ang), sin(ang)) * r * 0.72, c + Vector2(cos(ang), sin(ang)) * r * 1.02, col, lw * 0.85)
		"wizard_hat":
			draw_colored_polygon(PackedVector2Array([
				c + Vector2(-r * 0.65, r * 0.42),
				c + Vector2(0.0, -r * 0.95),
				c + Vector2(r * 0.68, r * 0.42)
			]), col)
			draw_line(c + Vector2(-r * 0.95, r * 0.44), c + Vector2(r * 0.95, r * 0.44), col, lw * 1.7)
			draw_line(c + Vector2(-r * 0.52, r * 0.26), c + Vector2(r * 0.52, r * 0.26), Color(1.0, 0.84, 0.30), lw * 1.2)
		"multicast":
			draw_circle(c + Vector2(-r * 0.32, r * 0.22), r * 0.38, col)
			draw_circle(c + Vector2(r * 0.32, r * 0.22), r * 0.38, col)
			draw_circle(c + Vector2(0, -r * 0.32), r * 0.42, hi)
			draw_circle(c + Vector2(-r * 0.12, -r * 0.44), r * 0.12, Color.WHITE)
		"tome_area":
			draw_rect(Rect2(c.x - r * 0.64, c.y - r * 0.72, r * 1.28, r * 1.44), col, true)
			draw_rect(Rect2(c.x - r * 0.64, c.y - r * 0.72, r * 0.28, r * 1.44), col.darkened(0.32), true)
			draw_line(c + Vector2(-r * 0.18, -r * 0.24), c + Vector2(r * 0.42, -r * 0.24), Color(1, 0.96, 0.82), lw * 0.8)
			draw_line(c + Vector2(-r * 0.18, r * 0.14), c + Vector2(r * 0.32, r * 0.14), Color(1, 0.96, 0.82), lw * 0.8)
		"boots":
			draw_colored_polygon(PackedVector2Array([
				c + Vector2(-r * 0.42, -r * 0.75),
				c + Vector2(r * 0.18, -r * 0.75),
				c + Vector2(r * 0.20, r * 0.15),
				c + Vector2(r * 0.82, r * 0.28),
				c + Vector2(r * 0.82, r * 0.68),
				c + Vector2(-r * 0.48, r * 0.68)
			]), col)
			draw_line(c + Vector2(-r * 0.45, -r * 0.48), c + Vector2(r * 0.18, -r * 0.48), hi, lw)
		"magnet":
			draw_arc(c + Vector2(0, -r * 0.05), r * 0.56, 0.0, PI, 18, col, lw * 1.8)
			draw_line(c + Vector2(-r * 0.56, -r * 0.05), c + Vector2(-r * 0.56, -r * 0.68), col, lw * 1.8)
			draw_line(c + Vector2(r * 0.56, -r * 0.05), c + Vector2(r * 0.56, -r * 0.68), col, lw * 1.8)
			draw_line(c + Vector2(-r * 0.56, -r * 0.46), c + Vector2(-r * 0.56, -r * 0.72), Color(0.95, 0.97, 1.0), lw * 1.8)
			draw_line(c + Vector2(r * 0.56, -r * 0.46), c + Vector2(r * 0.56, -r * 0.72), Color(0.95, 0.97, 1.0), lw * 1.8)
		"crystal_heart", "heal":
			draw_circle(c + Vector2(-r * 0.34, -r * 0.22), r * 0.38, col)
			draw_circle(c + Vector2(r * 0.34, -r * 0.22), r * 0.38, col)
			draw_colored_polygon(PackedVector2Array([
				c + Vector2(-r * 0.70, -r * 0.10),
				c + Vector2(r * 0.70, -r * 0.10),
				c + Vector2(0.0, r * 0.85)
			]), col)
			draw_circle(c + Vector2(-r * 0.32, -r * 0.32), r * 0.12, Color(1, 1, 1, 0.75))
		"sound_on":
			draw_colored_polygon(PackedVector2Array([
				c + Vector2(-r * 0.72, -r * 0.30),
				c + Vector2(-r * 0.28, -r * 0.30),
				c + Vector2(r * 0.18, -r * 0.72),
				c + Vector2(r * 0.18, r * 0.72),
				c + Vector2(-r * 0.28, r * 0.30),
				c + Vector2(-r * 0.72, r * 0.30)
			]), col)
			draw_arc(c + Vector2(r * 0.18, 0), r * 0.38, -0.8, 0.8, 12, col, lw * 0.9)
			draw_arc(c + Vector2(r * 0.18, 0), r * 0.68, -0.75, 0.75, 14, col, lw * 0.9)
		"sound_off":
			draw_colored_polygon(PackedVector2Array([
				c + Vector2(-r * 0.72, -r * 0.30),
				c + Vector2(-r * 0.28, -r * 0.30),
				c + Vector2(r * 0.18, -r * 0.72),
				c + Vector2(r * 0.18, r * 0.72),
				c + Vector2(-r * 0.28, r * 0.30),
				c + Vector2(-r * 0.72, r * 0.30)
			]), col.darkened(0.2))
			draw_line(c + Vector2(r * 0.34, -r * 0.32), c + Vector2(r * 0.84, r * 0.32), Color(1.0, 0.42, 0.45), lw * 1.1)
			draw_line(c + Vector2(r * 0.84, -r * 0.32), c + Vector2(r * 0.34, r * 0.32), Color(1.0, 0.42, 0.45), lw * 1.1)
		"pause":
			draw_rect(Rect2(c.x - r * 0.56, c.y - r * 0.68, r * 0.38, r * 1.36), col, true)
			draw_rect(Rect2(c.x + r * 0.18, c.y - r * 0.68, r * 0.38, r * 1.36), col, true)
		"clock":
			draw_arc(c, r * 0.80, 0.0, TAU, 22, col, lw)
			draw_line(c, c + Vector2(0.0, -r * 0.48), hi, lw)
			draw_line(c, c + Vector2(r * 0.36, r * 0.12), hi, lw)
		"trophy":
			draw_colored_polygon(PackedVector2Array([
				c + Vector2(-r * 0.62, -r * 0.72),
				c + Vector2(r * 0.62, -r * 0.72),
				c + Vector2(r * 0.36, r * 0.18),
				c + Vector2(-r * 0.36, r * 0.18)
			]), col)
			draw_rect(Rect2(c.x - r * 0.16, c.y + r * 0.16, r * 0.32, r * 0.40), col, true)
			draw_rect(Rect2(c.x - r * 0.48, c.y + r * 0.52, r * 0.96, r * 0.24), col, true)
		"crown":
			draw_colored_polygon(PackedVector2Array([
				c + Vector2(-r * 0.82, r * 0.52),
				c + Vector2(-r * 0.82, -r * 0.38),
				c + Vector2(-r * 0.32, 0.05),
				c + Vector2(0.0, -r * 0.68),
				c + Vector2(r * 0.32, 0.05),
				c + Vector2(r * 0.82, -r * 0.38),
				c + Vector2(r * 0.82, r * 0.52)
			]), col)
		"arrow_loop":
			draw_arc(c, r * 0.68, -2.3, 2.3, 18, col, lw * 1.15)
			draw_colored_polygon(PackedVector2Array([
				c + Vector2(r * 0.32, -r * 0.96),
				c + Vector2(r * 0.88, -r * 0.44),
				c + Vector2(r * 0.18, -r * 0.30)
			]), col)
		_:
			_draw_star(c, r, r * 0.48, 5, col)

func _draw_star(center: Vector2, outer_r: float, inner_r: float, points: int, color: Color) -> void:
	var pts := PackedVector2Array()
	for i in range(points * 2):
		var ang := -PI * 0.5 + float(i) * PI / float(points)
		var rr := outer_r if i % 2 == 0 else inner_r
		pts.append(center + Vector2(cos(ang), sin(ang)) * rr)
	draw_colored_polygon(pts, color)
