class_name GameHUD
extends CanvasLayer

signal start_requested()
signal upgrade_chosen(kind: String, id: String)
signal reroll_requested()
signal chest_closed()
signal pause_toggled(paused: bool)
signal restart_requested()
signal mute_toggled()

var joystick: FloatingJoystick

var _root: Control
var _title_overlay: Control
var _play_hud: Control
var _level_modal: Control
var _chest_modal: Control
var _pause_modal: Control
var _gameover_modal: Control

var _xp_bar: ProgressBar
var _lvl_label: Label
var _timer_label: Label
var _kills_label: Label
var _hp_label: Label
var _hp_bar: ProgressBar
var _slots_box: HBoxContainer
var _hint_label: Label
var _boss_box: VBoxContainer
var _boss_name_lbl: Label
var _boss_bar: ProgressBar
var _boss_banner: Label
var _mute_glyph: IconGlyph
var _title_mute_glyph: IconGlyph
var _record_lbl: Label

var _cards_box: VBoxContainer
var _reroll_btn: Button
var _chest_items_box: VBoxContainer
var _summary_stats_lbl: Label
var _summary_record_row: HBoxContainer
var _summary_dmg_box: VBoxContainer

const COL_BG := Color(0.06, 0.085, 0.175, 0.90)
const COL_CARD := Color(0.095, 0.13, 0.255, 0.96)
const COL_GOLD := Color(1.0, 0.83, 0.34)
const COL_CYAN := Color(0.39, 0.90, 0.94)
const COL_CREAM := Color(1.0, 0.97, 0.90)
const COL_MUTED := Color(0.76, 0.82, 0.94)
const COL_HP := Color(0.30, 0.92, 0.56)

var _level_panel: PanelContainer
var _chest_panel: PanelContainer
var _pause_panel: PanelContainer
var _gameover_panel: PanelContainer
var _title_top_bar: ColorRect
var _title_bot_bar: ColorRect
var _title_top_margin: MarginContainer
var _title_bot_margin: MarginContainer

func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()
	get_viewport().size_changed.connect(_on_viewport_resized)
	_on_viewport_resized()

func _on_viewport_resized() -> void:
	var sz := get_viewport().get_visible_rect().size
	var is_land := sz.x > sz.y
	if _title_top_bar:
		_title_top_bar.offset_bottom = 175.0 if is_land else 260.0
	if _title_bot_bar:
		_title_bot_bar.offset_top = -155.0 if is_land else -240.0
	if _title_top_margin:
		_title_top_margin.add_theme_constant_override("margin_top", 22 if is_land else 56)
	if _title_bot_margin:
		_title_bot_margin.offset_top = -148.0 if is_land else -215.0
		_title_bot_margin.add_theme_constant_override("margin_bottom", 22 if is_land else 46)
	if _level_panel:
		_level_panel.custom_minimum_size = Vector2(minf(sz.x - 40.0, 620.0), 0)
	if _chest_panel:
		_chest_panel.custom_minimum_size = Vector2(minf(sz.x - 40.0, 560.0), 0)
	if _pause_panel:
		_pause_panel.custom_minimum_size = Vector2(minf(sz.x - 40.0, 440.0), 0)
	if _gameover_panel:
		_gameover_panel.custom_minimum_size = Vector2(minf(sz.x - 40.0, 560.0), 0)

func _style_box(bg: Color, border: Color, border_w: int = 2, radius: int = 18, pad: int = 12) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad
	sb.content_margin_right = pad
	sb.content_margin_top = pad
	sb.content_margin_bottom = pad
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.38)
	sb.shadow_size = 8
	sb.shadow_offset = Vector2(0, 4)
	return sb

func _make_label(txt: String, size_px: int, col: Color, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_CENTER, auto_fit: bool = false, min_sz: int = 12) -> Label:
	var l := Label.new()
	l.text = txt
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size_px)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_shadow_color", Color(0.02, 0.03, 0.08, 0.72))
	l.add_theme_constant_override("shadow_offset_y", 2)
	if auto_fit:
		l.clip_text = true
		l.resize_font_to_fit = true
		l.minimum_font_size = min_sz
		l.maximum_font_size = size_px
	return l

func _make_btn(txt: String, bg: Color, border: Color, txt_col: Color, font_sz: int = 24, min_h: int = 62) -> Button:
	var b := Button.new()
	b.text = txt
	b.custom_minimum_size = Vector2(0, min_h)
	b.add_theme_font_size_override("font_size", font_sz)
	b.add_theme_color_override("font_color", txt_col)
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_color_override("font_pressed_color", Color.WHITE)
	b.add_theme_stylebox_override("normal", _style_box(bg, border, 2, 18, 12))
	b.add_theme_stylebox_override("hover", _style_box(bg.lightened(0.14), border.lightened(0.15), 3, 18, 12))
	b.add_theme_stylebox_override("pressed", _style_box(bg.darkened(0.12), COL_GOLD, 3, 18, 12))
	b.focus_mode = Control.FOCUS_NONE
	return b

func _make_icon_btn(glyph_id: String, icon_col: Color, bg: Color, border: Color, sz: Vector2 = Vector2(46, 42)) -> Dictionary:
	var b := _make_btn("", bg, border, COL_CREAM, 16, int(sz.y))
	b.custom_minimum_size = sz
	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var g := IconGlyph.new().setup(glyph_id, icon_col, Vector2(24, 24))
	cc.add_child(g)
	b.add_child(cc)
	return {"button": b, "glyph": g}

func _build_ui() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	joystick = FloatingJoystick.new()
	joystick.name = "FloatingJoystick"
	_root.add_child(joystick)

	_build_play_hud()
	_build_title_overlay()
	_build_level_modal()
	_build_chest_modal()
	_build_pause_modal()
	_build_gameover_modal()
	show_title()

func _build_title_overlay() -> void:
	_title_overlay = Control.new()
	_title_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_title_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(_title_overlay)

	var top_bar := ColorRect.new()
	_title_top_bar = top_bar
	top_bar.color = Color(0.04, 0.055, 0.13, 0.56)
	top_bar.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	top_bar.offset_bottom = 260
	top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_overlay.add_child(top_bar)

	var bot_bar := ColorRect.new()
	_title_bot_bar = bot_bar
	bot_bar.color = Color(0.04, 0.055, 0.13, 0.68)
	bot_bar.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	bot_bar.offset_top = -240
	bot_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_overlay.add_child(bot_bar)

	var top_margin := MarginContainer.new()
	_title_top_margin = top_margin
	top_margin.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_margin.add_theme_constant_override("margin_top", 56)
	top_margin.add_theme_constant_override("margin_left", 28)
	top_margin.add_theme_constant_override("margin_right", 28)
	top_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_overlay.add_child(top_margin)

	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", 10)
	tv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_margin.add_child(tv)

	var title := _make_label("MİNİK BÜYÜCÜ", 50, COL_GOLD, HORIZONTAL_ALIGNMENT_CENTER, true, 26)
	title.custom_minimum_size = Vector2(0, 62)
	tv.add_child(title)

	var sub := _make_label("YILDIZ MUHAFIZI", 24, COL_CYAN, HORIZONTAL_ALIGNMENT_CENTER, true, 14)
	sub.custom_minimum_size = Vector2(0, 32)
	tv.add_child(sub)

	var tagline := _make_label("Tek parmağınla kaydır • Büyüler otomatik • Evrimleş!", 17, COL_CREAM, HORIZONTAL_ALIGNMENT_CENTER, true, 12)
	tagline.custom_minimum_size = Vector2(0, 28)
	tv.add_child(tagline)

	var tmb := _make_icon_btn("sound_on" if SoundManager.is_enabled() else "sound_off", COL_CREAM, COL_BG, COL_CYAN, Vector2(54, 48))
	var title_mute_btn: Button = tmb["button"]
	_title_mute_glyph = tmb["glyph"]
	title_mute_btn.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	title_mute_btn.offset_left = -74
	title_mute_btn.offset_top = 20
	title_mute_btn.offset_right = -20
	title_mute_btn.offset_bottom = 68
	title_mute_btn.pressed.connect(func():
		SoundManager.play_ui_click()
		mute_toggled.emit()
	)
	_title_overlay.add_child(title_mute_btn)

	var bot_margin := MarginContainer.new()
	_title_bot_margin = bot_margin
	bot_margin.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bot_margin.offset_top = -215
	bot_margin.add_theme_constant_override("margin_bottom", 46)
	bot_margin.add_theme_constant_override("margin_left", 42)
	bot_margin.add_theme_constant_override("margin_right", 42)
	bot_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_overlay.add_child(bot_margin)

	var bv := VBoxContainer.new()
	bv.add_theme_constant_override("separation", 14)
	bv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bot_margin.add_child(bv)

	_record_lbl = _make_label("", 17, COL_GOLD, HORIZONTAL_ALIGNMENT_CENTER, true, 12)
	_record_lbl.custom_minimum_size = Vector2(0, 30)
	bv.add_child(_record_lbl)

	var play_btn := _make_btn("OYUNA BAŞLA", Color(0.16, 0.36, 0.78), COL_GOLD, Color(1.0, 0.98, 0.88), 28, 76)
	play_btn.name = "StartButton"
	play_btn.pressed.connect(func():
		SoundManager.play_ui_click()
		start_requested.emit()
	)
	bv.add_child(play_btn)

func _build_play_hud() -> void:
	_play_hud = Control.new()
	_play_hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	_play_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_play_hud)

	var top_m := MarginContainer.new()
	top_m.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_m.add_theme_constant_override("margin_top", 16)
	top_m.add_theme_constant_override("margin_left", 14)
	top_m.add_theme_constant_override("margin_right", 14)
	top_m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_play_hud.add_child(top_m)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_m.add_child(v)

	# Row 1: XP Bar + Level Pill
	var xp_row := HBoxContainer.new()
	xp_row.add_theme_constant_override("separation", 10)
	xp_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(xp_row)

	var lvl_panel := PanelContainer.new()
	lvl_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lvl_panel.add_theme_stylebox_override("panel", _style_box(Color(0.15, 0.25, 0.56, 0.95), COL_GOLD, 2, 14, 6))
	lvl_panel.custom_minimum_size = Vector2(92, 34)
	_lvl_label = _make_label("SV. 1", 18, COL_GOLD)
	lvl_panel.add_child(_lvl_label)
	xp_row.add_child(lvl_panel)

	_xp_bar = ProgressBar.new()
	_xp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_xp_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_xp_bar.custom_minimum_size = Vector2(0, 24)
	_xp_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_xp_bar.show_percentage = false
	_xp_bar.add_theme_stylebox_override("background", _style_box(Color(0.06, 0.08, 0.16, 0.92), Color(0.28, 0.42, 0.62), 2, 12, 0))
	var xp_fill := StyleBoxFlat.new()
	xp_fill.bg_color = COL_CYAN
	xp_fill.set_corner_radius_all(10)
	_xp_bar.add_theme_stylebox_override("fill", xp_fill)
	xp_row.add_child(_xp_bar)

	# Row 2: Timer, Kills, HP pill, Sound, Pause
	var info_row := HBoxContainer.new()
	info_row.add_theme_constant_override("separation", 8)
	info_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(info_row)

	var timer_card := PanelContainer.new()
	timer_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	timer_card.add_theme_stylebox_override("panel", _style_box(COL_BG, Color(0.32, 0.46, 0.68), 1, 12, 6))
	var t_hb := HBoxContainer.new()
	t_hb.add_theme_constant_override("separation", 5)
	t_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t_hb.add_child(IconGlyph.new().setup("clock", COL_CYAN, Vector2(18, 18)))
	_timer_label = _make_label("00:00", 18, COL_CREAM)
	t_hb.add_child(_timer_label)
	timer_card.add_child(t_hb)
	info_row.add_child(timer_card)

	var kill_card := PanelContainer.new()
	kill_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	kill_card.add_theme_stylebox_override("panel", _style_box(COL_BG, Color(0.32, 0.46, 0.68), 1, 12, 6))
	var k_hb := HBoxContainer.new()
	k_hb.add_theme_constant_override("separation", 5)
	k_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	k_hb.add_child(IconGlyph.new().setup("star", COL_GOLD, Vector2(18, 18)))
	_kills_label = _make_label("0", 18, COL_GOLD)
	k_hb.add_child(_kills_label)
	kill_card.add_child(k_hb)
	info_row.add_child(kill_card)

	var hp_wrap := VBoxContainer.new()
	hp_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hp_wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hp_wrap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hp_wrap.add_theme_constant_override("separation", 2)
	_hp_bar = ProgressBar.new()
	_hp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hp_bar.custom_minimum_size = Vector2(0, 18)
	_hp_bar.show_percentage = false
	_hp_bar.add_theme_stylebox_override("background", _style_box(Color(0.10, 0.06, 0.08, 0.92), Color(0.42, 0.50, 0.62), 1, 9, 0))
	var hp_fill := StyleBoxFlat.new()
	hp_fill.bg_color = COL_HP
	hp_fill.set_corner_radius_all(8)
	_hp_bar.add_theme_stylebox_override("fill", hp_fill)
	hp_wrap.add_child(_hp_bar)
	_hp_label = _make_label("120 / 120", 13, COL_CREAM)
	hp_wrap.add_child(_hp_label)
	info_row.add_child(hp_wrap)

	var mb := _make_icon_btn("sound_on" if SoundManager.is_enabled() else "sound_off", COL_CREAM, COL_BG, Color(0.35, 0.55, 0.72), Vector2(44, 40))
	var mute_btn: Button = mb["button"]
	_mute_glyph = mb["glyph"]
	mute_btn.pressed.connect(func():
		SoundManager.play_ui_click()
		mute_toggled.emit()
	)
	info_row.add_child(mute_btn)

	var pb := _make_icon_btn("pause", COL_CREAM, COL_BG, Color(0.35, 0.55, 0.72), Vector2(44, 40))
	var pause_btn: Button = pb["button"]
	pause_btn.pressed.connect(func():
		SoundManager.play_ui_click()
		pause_toggled.emit(true)
	)
	info_row.add_child(pause_btn)

	# Row 3: Active spell & tome slots
	_slots_box = HBoxContainer.new()
	_slots_box.add_theme_constant_override("separation", 6)
	_slots_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(_slots_box)

	# Boss bar
	_boss_box = VBoxContainer.new()
	_boss_box.visible = false
	_boss_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boss_box.add_theme_constant_override("separation", 4)
	var bhb := HBoxContainer.new()
	bhb.alignment = BoxContainer.ALIGNMENT_CENTER
	bhb.add_theme_constant_override("separation", 6)
	bhb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bhb.add_child(IconGlyph.new().setup("crown", COL_GOLD, Vector2(22, 22)))
	_boss_name_lbl = _make_label("BOSS", 19, Color(1.0, 0.44, 0.52), HORIZONTAL_ALIGNMENT_CENTER, true, 12)
	bhb.add_child(_boss_name_lbl)
	_boss_box.add_child(bhb)
	_boss_bar = ProgressBar.new()
	_boss_bar.custom_minimum_size = Vector2(0, 20)
	_boss_bar.show_percentage = false
	_boss_bar.add_theme_stylebox_override("background", _style_box(Color(0.12, 0.04, 0.06, 0.94), Color(1.0, 0.36, 0.48), 2, 10, 0))
	var bfill := StyleBoxFlat.new()
	bfill.bg_color = Color(1.0, 0.28, 0.42)
	bfill.set_corner_radius_all(8)
	_boss_bar.add_theme_stylebox_override("fill", bfill)
	_boss_box.add_child(_boss_bar)
	v.add_child(_boss_box)

	_boss_banner = _make_label("BOSS GELDİ!", 36, Color(1.0, 0.36, 0.46), HORIZONTAL_ALIGNMENT_CENTER, true, 20)
	_boss_banner.set_anchors_preset(Control.PRESET_CENTER)
	_boss_banner.offset_left = -260
	_boss_banner.offset_right = 260
	_boss_banner.offset_top = -120
	_boss_banner.offset_bottom = -60
	_boss_banner.visible = false
	_boss_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_play_hud.add_child(_boss_banner)

	_hint_label = _make_label("Yürümek için parmağını ekranda kaydır\nBüyüler otomatik atılır!", 19, COL_CREAM, HORIZONTAL_ALIGNMENT_CENTER, true, 13)
	_hint_label.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_hint_label.offset_top = -135
	_hint_label.offset_bottom = -55
	_hint_label.offset_left = 24
	_hint_label.offset_right = -24
	_hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_play_hud.add_child(_hint_label)

func _build_level_modal() -> void:
	_level_modal = ColorRect.new()
	_level_modal.color = Color(0.03, 0.045, 0.11, 0.78)
	_level_modal.set_anchors_preset(Control.PRESET_FULL_RECT)
	_level_modal.visible = false
	_level_modal.process_mode = Node.PROCESS_MODE_ALWAYS
	_root.add_child(_level_modal)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_level_modal.add_child(center)

	var panel := PanelContainer.new()
	_level_panel = panel
	panel.add_theme_stylebox_override("panel", _style_box(COL_BG, COL_GOLD, 3, 24, 22))
	panel.custom_minimum_size = Vector2(610, 0)
	center.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 14)
	panel.add_child(vb)

	var hdr := _make_label("SEVİYE ATLADIN!", 34, COL_GOLD, HORIZONTAL_ALIGNMENT_CENTER, true, 20)
	vb.add_child(hdr)
	var sub := _make_label("Büyünü veya tılsımını seç", 18, COL_CYAN, HORIZONTAL_ALIGNMENT_CENTER, true, 12)
	vb.add_child(sub)

	_cards_box = VBoxContainer.new()
	_cards_box.add_theme_constant_override("separation", 12)
	vb.add_child(_cards_box)

	_reroll_btn = _make_btn("Seçenekleri Yenile (1)", Color(0.14, 0.22, 0.42), COL_CYAN, COL_CREAM, 18, 52)
	_reroll_btn.pressed.connect(func():
		SoundManager.play_ui_click()
		reroll_requested.emit()
	)
	vb.add_child(_reroll_btn)

func _build_chest_modal() -> void:
	_chest_modal = ColorRect.new()
	_chest_modal.color = Color(0.04, 0.04, 0.11, 0.80)
	_chest_modal.set_anchors_preset(Control.PRESET_FULL_RECT)
	_chest_modal.visible = false
	_chest_modal.process_mode = Node.PROCESS_MODE_ALWAYS
	_root.add_child(_chest_modal)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_chest_modal.add_child(center)

	var panel := PanelContainer.new()
	_chest_panel = panel
	panel.add_theme_stylebox_override("panel", _style_box(COL_BG, COL_GOLD, 3, 24, 24))
	panel.custom_minimum_size = Vector2(560, 0)
	center.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 14)
	panel.add_child(vb)

	var ch_hdr := HBoxContainer.new()
	ch_hdr.alignment = BoxContainer.ALIGNMENT_CENTER
	ch_hdr.add_theme_constant_override("separation", 10)
	ch_hdr.add_child(IconGlyph.new().setup("trophy", COL_GOLD, Vector2(30, 30)))
	ch_hdr.add_child(_make_label("KADİM BÜYÜ SANDIĞI!", 30, COL_GOLD, HORIZONTAL_ALIGNMENT_CENTER, true, 18))
	vb.add_child(ch_hdr)
	_chest_items_box = VBoxContainer.new()
	_chest_items_box.add_theme_constant_override("separation", 10)
	vb.add_child(_chest_items_box)

	var ok_btn := _make_btn("HARİKA! DEVAM ET", Color(0.16, 0.42, 0.62), COL_GOLD, Color.WHITE, 22, 62)
	ok_btn.pressed.connect(func():
		SoundManager.play_ui_click()
		_chest_modal.visible = false
		chest_closed.emit()
	)
	vb.add_child(ok_btn)

func _build_pause_modal() -> void:
	_pause_modal = ColorRect.new()
	_pause_modal.color = Color(0.03, 0.045, 0.11, 0.78)
	_pause_modal.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause_modal.visible = false
	_pause_modal.process_mode = Node.PROCESS_MODE_ALWAYS
	_root.add_child(_pause_modal)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause_modal.add_child(center)

	var panel := PanelContainer.new()
	_pause_panel = panel
	panel.add_theme_stylebox_override("panel", _style_box(COL_BG, COL_CYAN, 3, 24, 28))
	panel.custom_minimum_size = Vector2(460, 0)
	center.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 16)
	panel.add_child(vb)

	vb.add_child(_make_label("DURAKLATILDI", 32, COL_GOLD))
	var res_btn := _make_btn("DEVAM ET", Color(0.16, 0.38, 0.74), COL_CYAN, Color.WHITE, 24, 64)
	res_btn.pressed.connect(func():
		SoundManager.play_ui_click()
		pause_toggled.emit(false)
	)
	vb.add_child(res_btn)

	var rst_btn := _make_btn("YENİDEN BAŞLA", Color(0.24, 0.18, 0.32), COL_GOLD, COL_CREAM, 22, 60)
	rst_btn.pressed.connect(func():
		SoundManager.play_ui_click()
		_pause_modal.visible = false
		restart_requested.emit()
	)
	vb.add_child(rst_btn)

func _build_gameover_modal() -> void:
	_gameover_modal = ColorRect.new()
	_gameover_modal.color = Color(0.03, 0.04, 0.10, 0.84)
	_gameover_modal.set_anchors_preset(Control.PRESET_FULL_RECT)
	_gameover_modal.visible = false
	_gameover_modal.process_mode = Node.PROCESS_MODE_ALWAYS
	_root.add_child(_gameover_modal)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_gameover_modal.add_child(center)

	var panel := PanelContainer.new()
	_gameover_panel = panel
	panel.add_theme_stylebox_override("panel", _style_box(COL_BG, COL_GOLD, 3, 24, 24))
	panel.custom_minimum_size = Vector2(580, 0)
	center.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	panel.add_child(vb)

	vb.add_child(_make_label("OYUN BİTTİ", 38, Color(1.0, 0.48, 0.48)))
	_summary_record_row = HBoxContainer.new()
	_summary_record_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_summary_record_row.add_theme_constant_override("separation", 8)
	_summary_record_row.add_child(IconGlyph.new().setup("trophy", COL_GOLD, Vector2(24, 24)))
	_summary_record_row.add_child(_make_label("YENİ REKOR!", 22, COL_GOLD))
	_summary_record_row.visible = false
	vb.add_child(_summary_record_row)

	_summary_stats_lbl = _make_label("", 20, COL_CREAM)
	vb.add_child(_summary_stats_lbl)

	vb.add_child(_make_label("Büyü Hasar Dağılımı", 17, COL_CYAN))
	_summary_dmg_box = VBoxContainer.new()
	_summary_dmg_box.add_theme_constant_override("separation", 8)
	vb.add_child(_summary_dmg_box)

	var retry_btn := _make_btn("TEKRAR OYNA", Color(0.16, 0.38, 0.78), COL_GOLD, Color.WHITE, 26, 70)
	retry_btn.pressed.connect(func():
		SoundManager.play_ui_click()
		_gameover_modal.visible = false
		restart_requested.emit()
	)
	vb.add_child(retry_btn)

func show_title() -> void:
	_title_overlay.visible = true
	_play_hud.visible = false
	_level_modal.visible = false
	_chest_modal.visible = false
	_pause_modal.visible = false
	_gameover_modal.visible = false
	joystick.set_active(false)
	update_mute_icons()
	if GameData.best_time_sec > 0.0:
		_record_lbl.text = "En İyi: %s  •  %d Yaratık  •  Sv. %d" % [GameData.format_time(GameData.best_time_sec), GameData.best_kills, GameData.best_level]
	else:
		_record_lbl.text = "6 Büyü • 6 Evrim • Sınırsız Dalga!"
	_record_lbl.visible = true

func show_playing() -> void:
	_title_overlay.visible = false
	_play_hud.visible = true
	_level_modal.visible = false
	_chest_modal.visible = false
	_pause_modal.visible = false
	_gameover_modal.visible = false
	_boss_box.visible = false
	_boss_banner.visible = false
	_hint_label.visible = true
	_hint_label.modulate.a = 1.0
	joystick.reset_hint()
	joystick.set_active(true)
	update_mute_icons()

func set_pause_visible(vis: bool) -> void:
	_pause_modal.visible = vis
	joystick.set_active(not vis)

func update_mute_icons() -> void:
	var gid := "sound_on" if SoundManager.is_enabled() else "sound_off"
	if _mute_glyph:
		_mute_glyph.set_glyph(gid, COL_CREAM)
	if _title_mute_glyph:
		_title_mute_glyph.set_glyph(gid, COL_CREAM)

func update_stats(elapsed_sec: float, kills: int, hp: float, max_hp: float, xp: float, xp_needed: float, lvl: int) -> void:
	_timer_label.text = GameData.format_time(elapsed_sec)
	_kills_label.text = "%d" % kills
	_lvl_label.text = "SV. %d" % lvl
	_xp_bar.max_value = maxf(xp_needed, 1.0)
	_xp_bar.value = xp
	_hp_bar.max_value = maxf(max_hp, 1.0)
	_hp_bar.value = hp
	_hp_label.text = "%d / %d" % [int(ceilf(hp)), int(roundf(max_hp))]
	var fill_sb := _hp_bar.get_theme_stylebox("fill") as StyleBoxFlat
	if fill_sb:
		var ratio := hp / maxf(max_hp, 1.0)
		fill_sb.bg_color = COL_HP if ratio > 0.5 else (Color(1.0, 0.78, 0.24) if ratio > 0.26 else Color(1.0, 0.34, 0.38))

	if _hint_label.visible and (joystick.has_moved_once or elapsed_sec > 7.0):
		var tw := create_tween()
		tw.tween_property(_hint_label, "modulate:a", 0.0, 0.5)
		tw.tween_callback(func(): _hint_label.visible = false)

func update_slots(spells: Dictionary, evolved: Dictionary, tomes: Dictionary) -> void:
	for ch in _slots_box.get_children():
		ch.queue_free()
	for sid in GameData.SPELL_ORDER:
		var lv := int(spells.get(sid, 0))
		if lv <= 0:
			continue
		var def: Dictionary = GameData.SPELL_DEFS[sid]
		var is_evo := bool(evolved.get(sid, false))
		var chip := PanelContainer.new()
		chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		chip.add_theme_stylebox_override("panel", _style_box(
			Color(0.28, 0.22, 0.08, 0.94) if is_evo else COL_BG,
			COL_GOLD if is_evo else (def["color"] as Color),
			2, 10, 5
		))
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 4)
		hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_child(IconGlyph.new().setup(sid, COL_GOLD if is_evo else (def["color"] as Color), Vector2(18, 18)))
		hb.add_child(_make_label("EV" if is_evo else str(lv), 14, COL_GOLD if is_evo else COL_CREAM))
		chip.add_child(hb)
		_slots_box.add_child(chip)
	for tid in GameData.TOME_ORDER:
		var lv := int(tomes.get(tid, 0))
		if lv <= 0:
			continue
		var tdef: Dictionary = GameData.TOME_DEFS[tid]
		var chip := PanelContainer.new()
		chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		chip.add_theme_stylebox_override("panel", _style_box(Color(0.08, 0.12, 0.22, 0.88), Color(0.50, 0.60, 0.82), 1, 10, 4))
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 4)
		hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_child(IconGlyph.new().setup(tid, tdef["color"] as Color, Vector2(16, 16)))
		hb.add_child(_make_label(str(lv), 13, COL_MUTED))
		chip.add_child(hb)
		_slots_box.add_child(chip)

func show_boss_bar(boss_name: String, max_hp: float) -> void:
	_boss_box.visible = true
	_boss_name_lbl.text = boss_name
	_boss_bar.max_value = max_hp
	_boss_bar.value = max_hp
	_boss_banner.visible = true
	_boss_banner.modulate.a = 1.0
	_boss_banner.scale = Vector2(0.75, 0.75)
	var tw := create_tween()
	tw.tween_property(_boss_banner, "scale", Vector2(1.06, 1.06), 0.22).set_trans(Tween.TRANS_BACK)
	tw.tween_interval(1.6)
	tw.tween_property(_boss_banner, "modulate:a", 0.0, 0.45)
	tw.tween_callback(func(): _boss_banner.visible = false)

func update_boss_bar(hp: float, max_hp: float) -> void:
	_boss_bar.max_value = maxf(max_hp, 1.0)
	_boss_bar.value = maxf(0.0, hp)

func hide_boss_bar() -> void:
	_boss_box.visible = false

func show_level_up(choices: Array, rerolls_left: int) -> void:
	joystick.set_active(false)
	for ch in _cards_box.get_children():
		ch.queue_free()
	_reroll_btn.text = "Seçenekleri Yenile (%d)" % rerolls_left
	_reroll_btn.disabled = (rerolls_left <= 0)
	_level_modal.visible = true

	var delay := 0.0
	for c in choices:
		var kind: String = c["kind"]
		var id: String = c["id"]
		var title_txt: String = c["title"]
		var badge_txt: String = c["badge"]
		var desc_txt: String = c["desc"]
		var accent: Color = c["color"]

		var btn := Button.new()
		btn.custom_minimum_size = Vector2(0, 114)
		btn.focus_mode = Control.FOCUS_NONE
		var bg_col := Color(0.24, 0.18, 0.06, 0.96) if kind == "evolve" else COL_CARD
		btn.add_theme_stylebox_override("normal", _style_box(bg_col, accent, 3 if kind == "evolve" else 2, 18, 14))
		btn.add_theme_stylebox_override("hover", _style_box(bg_col.lightened(0.12), accent.lightened(0.18), 3, 18, 14))
		btn.add_theme_stylebox_override("pressed", _style_box(bg_col.darkened(0.1), COL_GOLD, 3, 18, 14))

		var hm := MarginContainer.new()
		hm.set_anchors_preset(Control.PRESET_FULL_RECT)
		hm.add_theme_constant_override("margin_left", 16)
		hm.add_theme_constant_override("margin_right", 16)
		hm.add_theme_constant_override("margin_top", 10)
		hm.add_theme_constant_override("margin_bottom", 10)
		hm.mouse_filter = Control.MOUSE_FILTER_IGNORE
		btn.add_child(hm)

		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 16)
		hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hm.add_child(hb)

		var icon_panel := PanelContainer.new()
		icon_panel.custom_minimum_size = Vector2(68, 68)
		icon_panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		icon_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon_panel.add_theme_stylebox_override("panel", _style_box(Color(accent.r * 0.22, accent.g * 0.22, accent.b * 0.22, 0.95), accent, 2, 16, 4))
		var ic := CenterContainer.new()
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ic.add_child(IconGlyph.new().setup(id, accent.lightened(0.25), Vector2(40, 40)))
		icon_panel.add_child(ic)
		hb.add_child(icon_panel)

		var tv := VBoxContainer.new()
		tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tv.alignment = BoxContainer.ALIGNMENT_CENTER
		tv.add_theme_constant_override("separation", 4)
		tv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var th := HBoxContainer.new()
		th.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var t_lbl := _make_label(title_txt, 22, COL_GOLD if kind == "evolve" else COL_CREAM, HORIZONTAL_ALIGNMENT_LEFT, true, 14)
		t_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		th.add_child(t_lbl)
		th.add_child(_make_label(badge_txt, 15, accent, HORIZONTAL_ALIGNMENT_RIGHT))
		tv.add_child(th)

		var d_lbl := _make_label(desc_txt, 15, COL_MUTED, HORIZONTAL_ALIGNMENT_LEFT)
		d_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		d_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tv.add_child(d_lbl)
		hb.add_child(tv)

		btn.pressed.connect(func():
			SoundManager.play_ui_click()
			_level_modal.visible = false
			joystick.set_active(true)
			upgrade_chosen.emit(kind, id)
		)
		btn.modulate.a = 0.0
		_cards_box.add_child(btn)
		var tw := _level_modal.create_tween()
		tw.tween_interval(delay)
		tw.tween_property(btn, "modulate:a", 1.0, 0.18)
		delay += 0.06

func show_chest(rewards: Array[String]) -> void:
	joystick.set_active(false)
	for ch in _chest_items_box.get_children():
		ch.queue_free()
	for txt in rewards:
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", _style_box(COL_CARD, COL_GOLD, 2, 14, 12))
		card.add_child(_make_label(txt, 20, COL_CREAM, HORIZONTAL_ALIGNMENT_CENTER, true, 13))
		_chest_items_box.add_child(card)
	_chest_modal.visible = true

func show_gameover(elapsed_sec: float, kills: int, level: int, is_record: bool, spell_damage: Dictionary) -> void:
	joystick.set_active(false)
	_summary_record_row.visible = is_record
	_summary_stats_lbl.text = "Süre: %s   •   %d Yaratık   •   Sv. %d" % [GameData.format_time(elapsed_sec), kills, level]
	for ch in _summary_dmg_box.get_children():
		ch.queue_free()
	var max_d := 1.0
	for k in spell_damage.keys():
		max_d = maxf(max_d, float(spell_damage[k]))
	for sid in GameData.SPELL_ORDER:
		if not spell_damage.has(sid):
			continue
		var dmg := float(spell_damage[sid])
		var def: Dictionary = GameData.SPELL_DEFS[sid]
		var row := VBoxContainer.new()
		row.add_theme_constant_override("separation", 3)
		var top := HBoxContainer.new()
		top.add_theme_constant_override("separation", 8)
		top.add_child(IconGlyph.new().setup(sid, def["color"] as Color, Vector2(18, 18)))
		var nl := _make_label(String(def["name"]), 15, COL_CREAM, HORIZONTAL_ALIGNMENT_LEFT)
		nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top.add_child(nl)
		top.add_child(_make_label("%d" % int(roundf(dmg)), 15, COL_GOLD, HORIZONTAL_ALIGNMENT_RIGHT))
		row.add_child(top)
		var bar := ProgressBar.new()
		bar.custom_minimum_size = Vector2(0, 12)
		bar.max_value = max_d
		bar.value = dmg
		bar.show_percentage = false
		bar.add_theme_stylebox_override("background", _style_box(Color(0.05, 0.07, 0.14), Color(0.24, 0.34, 0.50), 1, 6, 0))
		var bf := StyleBoxFlat.new()
		bf.bg_color = def["color"] as Color
		bf.set_corner_radius_all(6)
		bar.add_theme_stylebox_override("fill", bf)
		row.add_child(bar)
		_summary_dmg_box.add_child(row)
	_gameover_modal.visible = true
