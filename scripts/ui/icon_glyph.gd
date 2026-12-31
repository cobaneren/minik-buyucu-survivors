class_name IconGlyph
extends Control

var glyph_id: String = "seal"
var glyph_color: Color = Color(0.12, 0.13, 0.17)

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
	var ink := Color(0.12, 0.13, 0.17, col.a)
	var ivory := Color(0.97, 0.94, 0.86, col.a)
	var lw := maxf(1.8, r * 0.20)

	match glyph_id:
		"ember_chalk":
			# Angled chalk stick + bold flame tongue
			var p0 := c + Vector2(-r * 0.72, r * 0.72)
			var p1 := c + Vector2(r * 0.12, -r * 0.12)
			draw_line(p0, p1, col.darkened(0.18), lw * 2.1)
			draw_line(p0, p1, ivory, lw * 1.1)
			draw_colored_polygon(PackedVector2Array([
				c + Vector2(-r * 0.05, -r * 0.02),
				c + Vector2(0.0, -r * 0.82),
				c + Vector2(r * 0.34, -r * 0.45),
				c + Vector2(r * 0.78, -r * 0.92),
				c + Vector2(r * 0.74, -r * 0.06),
				c + Vector2(r * 0.22, r * 0.18)
			]), col)
			draw_circle(c + Vector2(r * 0.30, -r * 0.24), r * 0.18, Color(0.96, 0.78, 0.26, col.a))
		"echo_seal", "seal":
			# Geometric wax/chalk seal: circle + rotated square + cardinal spikes
			draw_arc(c, r * 0.76, 0.0, TAU, 24, col, lw * 1.05)
			var sq := PackedVector2Array([
				c + Vector2(0, -r * 0.62),
				c + Vector2(r * 0.62, 0),
				c + Vector2(0, r * 0.62),
				c + Vector2(-r * 0.62, 0),
				c + Vector2(0, -r * 0.62)
			])
			draw_polyline(sq, col, lw * 0.95)
			draw_circle(c, r * 0.22, col)
			for i in range(4):
				var ang := float(i) * PI * 0.5
				var d := Vector2(cos(ang), sin(ang))
				draw_line(c + d * r * 0.76, c + d * r * 1.04, col, lw)
		"master_chalk":
			# Self-intersecting chalk loop (infinity/lasso knot)
			draw_arc(c + Vector2(0, -r * 0.14), r * 0.58, -PI * 1.18, PI * 0.18, 20, col, lw * 1.25)
			draw_line(c + Vector2(-r * 0.48, r * 0.18), c + Vector2(r * 0.58, r * 0.80), col, lw * 1.25)
			draw_line(c + Vector2(r * 0.48, r * 0.18), c + Vector2(-r * 0.58, r * 0.80), col, lw * 1.25)
			draw_circle(c + Vector2(0, r * 0.48), r * 0.20, Color(0.85, 0.31, 0.20, col.a))
		"brass_pendulum":
			# Swing arc + heavy censer flail ball
			draw_arc(c, r * 0.82, -2.5, -0.4, 14, col.lightened(0.15), lw * 0.85)
			draw_line(c + Vector2(-r * 0.65, -r * 0.65), c + Vector2(r * 0.22, r * 0.22), ink, lw * 0.95)
			draw_circle(c + Vector2(r * 0.28, r * 0.28), r * 0.52, col)
			draw_arc(c + Vector2(r * 0.28, r * 0.28), r * 0.52, 0.0, TAU, 18, ink, lw * 0.7)
			draw_circle(c + Vector2(r * 0.14, r * 0.12), r * 0.14, ivory)
		"clay_wand":
			# Wooden staff + three crisp terracotta pellets
			draw_line(c + Vector2(-r * 0.82, r * 0.78), c + Vector2(r * 0.05, -r * 0.08), col, lw * 1.6)
			draw_circle(c + Vector2(r * 0.38, -r * 0.48), r * 0.24, Color(0.85, 0.31, 0.20, col.a))
			draw_circle(c + Vector2(r * 0.72, -r * 0.12), r * 0.19, Color(0.85, 0.31, 0.20, col.a))
			draw_circle(c + Vector2(r * 0.05, -r * 0.74), r * 0.19, Color(0.85, 0.31, 0.20, col.a))
		"kiln_armor":
			# Glazed porcelain shield emblem
			var sh := PackedVector2Array([
				c + Vector2(0.0, -r * 0.88),
				c + Vector2(r * 0.74, -r * 0.52),
				c + Vector2(r * 0.64, r * 0.24),
				c + Vector2(0.0, r * 0.92),
				c + Vector2(-r * 0.64, r * 0.24),
				c + Vector2(-r * 0.74, -r * 0.52)
			])
			draw_colored_polygon(sh, col)
			draw_line(c + Vector2(0, -r * 0.60), c + Vector2(0, r * 0.62), ivory, lw * 0.95)
			draw_line(c + Vector2(-r * 0.44, -r * 0.10), c + Vector2(r * 0.44, -r * 0.10), ivory, lw * 0.95)
		"ink_drop":
			# Ink monster silhouette with porcelain eyes
			draw_circle(c + Vector2(0, r * 0.18), r * 0.64, col)
			draw_colored_polygon(PackedVector2Array([
				c + Vector2(-r * 0.56, r * 0.02),
				c + Vector2(0.0, -r * 0.86),
				c + Vector2(r * 0.56, r * 0.02)
			]), col)
			draw_circle(c + Vector2(-r * 0.22, r * 0.18), r * 0.13, ivory)
			draw_circle(c + Vector2(r * 0.22, r * 0.18), r * 0.13, ivory)
		"heal":
			draw_rect(Rect2(c.x - r * 0.24, c.y - r * 0.76, r * 0.48, r * 1.52), col, true)
			draw_rect(Rect2(c.x - r * 0.76, c.y - r * 0.24, r * 1.52, r * 0.48), col, true)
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
			]), col.lightened(0.25))
			draw_line(c + Vector2(r * 0.34, -r * 0.34), c + Vector2(r * 0.84, r * 0.34), Color(0.80, 0.24, 0.18), lw * 1.15)
			draw_line(c + Vector2(r * 0.84, -r * 0.34), c + Vector2(r * 0.34, r * 0.34), Color(0.80, 0.24, 0.18), lw * 1.15)
		"pause":
			draw_rect(Rect2(c.x - r * 0.56, c.y - r * 0.68, r * 0.38, r * 1.36), col, true)
			draw_rect(Rect2(c.x + r * 0.18, c.y - r * 0.68, r * 0.38, r * 1.36), col, true)
		"clock":
			draw_arc(c, r * 0.80, 0.0, TAU, 22, col, lw)
			draw_line(c, c + Vector2(0.0, -r * 0.48), col, lw)
			draw_line(c, c + Vector2(r * 0.36, r * 0.12), col, lw)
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
			draw_arc(c, r * 0.74, 0.0, TAU, 20, col, lw)
			draw_circle(c, r * 0.28, col)
