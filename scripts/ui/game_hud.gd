class_name GameHUD
extends CanvasLayer

signal start_requested()
signal upgrade_chosen(id: String)
signal reroll_requested()
signal chest_closed()
signal pause_toggled(paused: bool)
signal restart_requested()
signal mute_toggled()

var joystick: FloatingJoystick

# Strict Tactile Print & Ceramic Palette (Zero Neon, Zero Dark-SaaS Cards, Zero Emojis)
const COL_PAPER := Color(0.96, 0.93, 0.85, 0.97)
const COL_CARD := Color(0.93, 0.89, 0.79, 0.99)
const COL_PAPER_CHIP := Color(0.96, 0.93, 0.85, 0.93)
const COL_SCRIM := Color(0.14, 0.13, 0.11, 0.54)
const COL_INK := Color(0.12, 0.13, 0.17, 1.0)
const COL_INK_MUTED := Color(0.33, 0.30, 0.26, 1.0)
const COL_SAND_EDGE := Color(0.76, 0.69, 0.57, 1.0)
const COL_VERMILION := Color(0.82, 0.28, 0.19, 1.0)
const COL_OCHRE := Color(0.84, 0.58, 0.14, 1.0)
const COL_SAGE := Color(0.26, 0.50, 0.33, 1.0)
const COL_IVORY_TEXT := Color(0.98, 0.95, 0.89, 1.0)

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
var _seals_label: Label
var _hp_label: Label
var _hp_bar: ProgressBar
var _slots_box: HBoxContainer
var _hint_panel: PanelContainer
var _hint_fading: bool = false
var _boss_box: PanelContainer
var _boss_name_lbl: Label
var _boss_bar: ProgressBar
var _boss_banner: PanelContainer
var _boss_banner_lbl: Label
var _mute_glyph: IconGlyph
var _title_mute_glyph: IconGlyph
var _record_lbl: Label

var _cards_grid: GridContainer
var _reroll_btn: Button
var _chest_items_box: VBoxContainer
var _summary_stats_lbl: Label
var _summary_record_row: HBoxContainer
var _summary_stamps_box: HFlowContainer

var _title_top_margin: MarginContainer
var _title_bot_margin: MarginContainer
var _title_card: PanelContainer
var _title_footer_card: PanelContainer
var _level_panel: PanelContainer
var _chest_panel: PanelContainer
var _pause_panel: PanelContainer
var _gameover_panel: PanelContainer

const ROMAN_LV := ["", "I", "II", "III", "IV"]

func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()
	get_tree().root.size_changed.connect(_on_viewport_resized)
	_on_viewport_resized()

func _on_viewport_resized() -> void:
	var win_sz := Vector2(get_tree().root.size)
	var is_land := win_sz.x > win_sz.y
	var target_scale := Vector2i(1280, 720) if is_land else Vector2i(720, 1280)
	if get_tree().root.content_scale_size != target_scale:
		get_tree().root.content_scale_size = target_scale

	var sz := get_viewport().get_visible_rect().size
	if _title_top_margin:
		_title_top_margin.add_theme_constant_override("margin_top", 16 if is_land else 44)
	if _title_bot_margin:
		_title_bot_margin.offset_top = -152.0 if is_land else -210.0
		_title_bot_margin.add_theme_constant_override("margin_bottom", 16 if is_land else 40)
	if _title_card:
		_title_card.custom_minimum_size = Vector2(minf(sz.x - 140.0, 560.0), 0)
	if _title_footer_card:
		_title_footer_card.custom_minimum_size = Vector2(minf(sz.x - 64.0, 460.0), 0)
	if _cards_grid:
		_cards_grid.columns = 3 if is_land else 1
	if _level_panel:
		var max_w := 1120.0 if is_land else 620.0
		_level_panel.custom_minimum_size = Vector2(minf(sz.x - 36.0, max_w), 0)
	if _chest_panel:
		_chest_panel.custom_minimum_size = Vector2(minf(sz.x - 40.0, 520.0), 0)
	if _pause_panel:
		_pause_panel.custom_minimum_size = Vector2(minf(sz.x - 40.0, 420.0), 0)
	if _gameover_panel:
		_gameover_panel.custom_minimum_size = Vector2(minf(sz.x - 40.0, 560.0), 0)

func _paper_box(bg: Color, border: Color, border_w: int = 2, bottom_bevel: int = 4, radius: int = 10, pad: int = 12) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.border_width_left = border_w
	sb.border_width_top = border_w
	sb.border_width_right = border_w
	sb.border_width_bottom = maxi(border_w, bottom_bevel)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad
	sb.content_margin_right = pad
	sb.content_margin_top = pad
	sb.content_margin_bottom = pad
	sb.shadow_color = Color(0.14, 0.12, 0.10, 0.18)
	sb.shadow_size = 5
	sb.shadow_offset = Vector2(0, 3)
	return sb

func _make_label(txt: String, size_px: int, col: Color, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_CENTER, _auto_fit: bool = false, _min_sz: int = 12) -> Label:
	var l := Label.new()
	l.text = txt
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size_px)
	l.add_theme_color_override("font_color", col)
	return l

func _make_btn(txt: String, bg: Color, border: Color, txt_col: Color, font_sz: int = 23, min_h: int = 60) -> Button:
	var b := Button.new()
	b.text = txt
	b.custom_minimum_size = Vector2(0, min_h)
	b.add_theme_font_size_override("font_size", font_sz)
	b.add_theme_color_override("font_color", txt_col)
	b.add_theme_color_override("font_hover_color", txt_col)
	b.add_theme_color_override("font_pressed_color", txt_col)
	b.add_theme_color_override("font_disabled_color", COL_INK_MUTED)
	b.add_theme_stylebox_override("normal", _paper_box(bg, border, 2, 5, 10, 12))
	b.add_theme_stylebox_override("hover", _paper_box(bg.lightened(0.06), border, 2, 5, 10, 12))
	b.add_theme_stylebox_override("pressed", _paper_box(bg.darkened(0.07), border, 2, 2, 10, 12))
	b.add_theme_stylebox_override("disabled", _paper_box(COL_CARD.darkened(0.06), COL_SAND_EDGE, 2, 2, 10, 12))
	b.focus_mode = Control.FOCUS_NONE
	return b

func _make_icon_btn(glyph_id: String, icon_col: Color, sz: Vector2 = Vector2(44, 42)) -> Dictionary:
	var b := _make_btn("", COL_PAPER_CHIP, COL_INK, COL_INK, 16, int(sz.y))
	b.custom_minimum_size = sz
	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var g := IconGlyph.new().setup(glyph_id, icon_col, Vector2(22, 22))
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

	# Top-center printed parchment plaque (leaves sunlit ceramic courtyard open!)
	var top_margin := MarginContainer.new()
	_title_top_margin = top_margin
	top_margin.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_margin.add_theme_constant_override("margin_top", 44)
	top_margin.add_theme_constant_override("margin_left", 24)
	top_margin.add_theme_constant_override("margin_right", 24)
	top_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_overlay.add_child(top_margin)

	var top_center := CenterContainer.new()
	top_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_margin.add_child(top_center)

	var plaque := PanelContainer.new()
	_title_card = plaque
	plaque.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plaque.add_theme_stylebox_override("panel", _paper_box(COL_PAPER, COL_INK, 3, 6, 12, 16))
	top_center.add_child(plaque)

	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", 6)
	tv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plaque.add_child(tv)

	var crest_row := HBoxContainer.new()
	crest_row.alignment = BoxContainer.ALIGNMENT_CENTER
	crest_row.add_theme_constant_override("separation", 10)
	crest_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	crest_row.add_child(IconGlyph.new().setup("seal", COL_VERMILION, Vector2(26, 26)))
	crest_row.add_child(_make_label("GÜNEŞ AVLUSU GÜNLÜĞÜ", 14, COL_VERMILION))
	crest_row.add_child(IconGlyph.new().setup("seal", COL_VERMILION, Vector2(26, 26)))
	tv.add_child(crest_row)

	var title := _make_label("MÜHÜR ÇIRAĞI", 44, COL_INK, HORIZONTAL_ALIGNMENT_CENTER, true, 24)
	title.custom_minimum_size = Vector2(0, 50)
	tv.add_child(title)

	var tagline := _make_label("Yürüyerek tebeşir izi çiz • Çizgini kesiştirip sürüleri mühürle!", 16, COL_INK_MUTED, HORIZONTAL_ALIGNMENT_CENTER, true, 12)
	tagline.custom_minimum_size = Vector2(0, 24)
	tv.add_child(tagline)

	var tmb := _make_icon_btn("sound_on" if SoundManager.is_enabled() else "sound_off", COL_INK, Vector2(48, 46))
	var title_mute_btn: Button = tmb["button"]
	_title_mute_glyph = tmb["glyph"]
	title_mute_btn.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	title_mute_btn.offset_left = -66
	title_mute_btn.offset_top = 18
	title_mute_btn.offset_right = -18
	title_mute_btn.offset_bottom = 64
	title_mute_btn.pressed.connect(func():
		SoundManager.play_ui_click()
		mute_toggled.emit()
	)
	_title_overlay.add_child(title_mute_btn)

	# Bottom-center parchment start card
	var bot_margin := MarginContainer.new()
	_title_bot_margin = bot_margin
	bot_margin.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bot_margin.offset_top = -210
	bot_margin.add_theme_constant_override("margin_bottom", 40)
	bot_margin.add_theme_constant_override("margin_left", 24)
	bot_margin.add_theme_constant_override("margin_right", 24)
	bot_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_overlay.add_child(bot_margin)

	var bot_center := CenterContainer.new()
	bot_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bot_margin.add_child(bot_center)

	var fcard := PanelContainer.new()
	_title_footer_card = fcard
	fcard.add_theme_stylebox_override("panel", _paper_box(COL_PAPER, COL_INK, 2, 5, 12, 14))
	bot_center.add_child(fcard)

	var bv := VBoxContainer.new()
	bv.add_theme_constant_override("separation", 10)
	fcard.add_child(bv)

	_record_lbl = _make_label("", 15, COL_INK_MUTED, HORIZONTAL_ALIGNMENT_CENTER, true, 11)
	_record_lbl.custom_minimum_size = Vector2(0, 22)
	bv.add_child(_record_lbl)

	var play_btn := _make_btn("AVLUYA GİR", COL_VERMILION, COL_INK, COL_IVORY_TEXT, 26, 66)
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
	top_m.add_theme_constant_override("margin_top", 12)
	top_m.add_theme_constant_override("margin_left", 14)
	top_m.add_theme_constant_override("margin_right", 14)
	top_m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_play_hud.add_child(top_m)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_m.add_child(v)

	# Row 1: Compact Level Stamp + Ochre XP Bar + Mute + Pause
	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 8)
	top_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(top_row)

	var lvl_panel := PanelContainer.new()
	lvl_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lvl_panel.add_theme_stylebox_override("panel", _paper_box(COL_INK, COL_INK, 2, 3, 8, 6))
	lvl_panel.custom_minimum_size = Vector2(78, 36)
	_lvl_label = _make_label("SV. 1", 16, COL_IVORY_TEXT)
	lvl_panel.add_child(_lvl_label)
	top_row.add_child(lvl_panel)

	var bars_col := VBoxContainer.new()
	bars_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bars_col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bars_col.add_theme_constant_override("separation", 4)
	bars_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_row.add_child(bars_col)

	_xp_bar = ProgressBar.new()
	_xp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_xp_bar.custom_minimum_size = Vector2(0, 14)
	_xp_bar.show_percentage = false
	_xp_bar.add_theme_stylebox_override("background", _paper_box(COL_PAPER_CHIP, COL_INK, 2, 2, 6, 0))
	var xp_fill := StyleBoxFlat.new()
	xp_fill.bg_color = COL_OCHRE
	xp_fill.set_corner_radius_all(4)
	_xp_bar.add_theme_stylebox_override("fill", xp_fill)
	bars_col.add_child(_xp_bar)

	_hp_bar = ProgressBar.new()
	_hp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hp_bar.custom_minimum_size = Vector2(0, 16)
	_hp_bar.show_percentage = false
	_hp_bar.add_theme_stylebox_override("background", _paper_box(COL_PAPER_CHIP, COL_INK, 2, 2, 6, 0))
	var hp_fill := StyleBoxFlat.new()
	hp_fill.bg_color = COL_VERMILION
	hp_fill.set_corner_radius_all(4)
	_hp_bar.add_theme_stylebox_override("fill", hp_fill)
	bars_col.add_child(_hp_bar)

	var mb := _make_icon_btn("sound_on" if SoundManager.is_enabled() else "sound_off", COL_INK, Vector2(42, 38))
	var mute_btn: Button = mb["button"]
	_mute_glyph = mb["glyph"]
	mute_btn.pressed.connect(func():
		SoundManager.play_ui_click()
		mute_toggled.emit()
	)
	top_row.add_child(mute_btn)

	var pb := _make_icon_btn("pause", COL_INK, Vector2(42, 38))
	var pause_btn: Button = pb["button"]
	pause_btn.pressed.connect(func():
		SoundManager.play_ui_click()
		pause_toggled.emit(true)
	)
	top_row.add_child(pause_btn)

	# Row 2: Compact Parchment Stat Chips (Time, Kills, Seals, HP numeric) + Stamp Badges
	var info_row := HBoxContainer.new()
	info_row.add_theme_constant_override("separation", 6)
	info_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(info_row)

	var timer_chip := PanelContainer.new()
	timer_chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	timer_chip.add_theme_stylebox_override("panel", _paper_box(COL_PAPER_CHIP, COL_INK, 1, 2, 7, 5))
	var t_hb := HBoxContainer.new()
	t_hb.add_theme_constant_override("separation", 4)
	t_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t_hb.add_child(IconGlyph.new().setup("clock", COL_INK, Vector2(15, 15)))
	_timer_label = _make_label("00:00", 14, COL_INK)
	t_hb.add_child(_timer_label)
	timer_chip.add_child(t_hb)
	info_row.add_child(timer_chip)

	var kill_chip := PanelContainer.new()
	kill_chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	kill_chip.add_theme_stylebox_override("panel", _paper_box(COL_PAPER_CHIP, COL_INK, 1, 2, 7, 5))
	var k_hb := HBoxContainer.new()
	k_hb.add_theme_constant_override("separation", 4)
	k_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	k_hb.add_child(IconGlyph.new().setup("ink_drop", COL_INK, Vector2(15, 15)))
	_kills_label = _make_label("0", 14, COL_INK)
	k_hb.add_child(_kills_label)
	kill_chip.add_child(k_hb)
	info_row.add_child(kill_chip)

	var seal_chip := PanelContainer.new()
	seal_chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	seal_chip.add_theme_stylebox_override("panel", _paper_box(COL_PAPER_CHIP, COL_INK, 1, 2, 7, 5))
	var s_hb := HBoxContainer.new()
	s_hb.add_theme_constant_override("separation", 4)
	s_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	s_hb.add_child(IconGlyph.new().setup("seal", COL_VERMILION, Vector2(15, 15)))
	_seals_label = _make_label("0", 14, COL_VERMILION)
	s_hb.add_child(_seals_label)
	seal_chip.add_child(s_hb)
	info_row.add_child(seal_chip)

	var hp_chip := PanelContainer.new()
	hp_chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hp_chip.add_theme_stylebox_override("panel", _paper_box(COL_PAPER_CHIP, COL_INK, 1, 2, 7, 5))
	_hp_label = _make_label("100/100", 13, COL_INK)
	hp_chip.add_child(_hp_label)
	info_row.add_child(hp_chip)

	_slots_box = HBoxContainer.new()
	_slots_box.add_theme_constant_override("separation", 5)
	_slots_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info_row.add_child(_slots_box)

	# Boss bar plaque
	_boss_box = PanelContainer.new()
	_boss_box.visible = false
	_boss_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boss_box.add_theme_stylebox_override("panel", _paper_box(COL_PAPER_CHIP, COL_INK, 2, 3, 8, 8))
	var bvb := VBoxContainer.new()
	bvb.add_theme_constant_override("separation", 4)
	bvb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bhb := HBoxContainer.new()
	bhb.alignment = BoxContainer.ALIGNMENT_CENTER
	bhb.add_theme_constant_override("separation", 6)
	bhb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bhb.add_child(IconGlyph.new().setup("crown", COL_VERMILION, Vector2(18, 18)))
	_boss_name_lbl = _make_label("MÜREKKEP DEVİ", 16, COL_INK, HORIZONTAL_ALIGNMENT_CENTER, true, 12)
	bhb.add_child(_boss_name_lbl)
	bvb.add_child(bhb)
	_boss_bar = ProgressBar.new()
	_boss_bar.custom_minimum_size = Vector2(0, 14)
	_boss_bar.show_percentage = false
	_boss_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boss_bar.add_theme_stylebox_override("background", _paper_box(COL_CARD, COL_INK, 1, 1, 5, 0))
	var bfill := StyleBoxFlat.new()
	bfill.bg_color = COL_VERMILION
	bfill.set_corner_radius_all(4)
	_boss_bar.add_theme_stylebox_override("fill", bfill)
	bvb.add_child(_boss_bar)
	_boss_box.add_child(bvb)
	v.add_child(_boss_box)

	# Boss arrival stamp banner
	_boss_banner = PanelContainer.new()
	_boss_banner.add_theme_stylebox_override("panel", _paper_box(COL_VERMILION, COL_INK, 3, 5, 10, 12))
	_boss_banner.set_anchors_preset(Control.PRESET_CENTER)
	_boss_banner.offset_left = -210
	_boss_banner.offset_right = 210
	_boss_banner.offset_top = -135
	_boss_banner.offset_bottom = -75
	_boss_banner.visible = false
	_boss_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boss_banner_lbl = _make_label("MÜREKKEP DEVİ AVLuda!", 24, COL_IVORY_TEXT, HORIZONTAL_ALIGNMENT_CENTER, true, 16)
	_boss_banner.add_child(_boss_banner_lbl)
	_play_hud.add_child(_boss_banner)

	# Bottom tactile tutorial ribbon
	var hint_center := CenterContainer.new()
	hint_center.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	hint_center.offset_top = -94
	hint_center.offset_bottom = -24
	hint_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_play_hud.add_child(hint_center)

	_hint_panel = PanelContainer.new()
	_hint_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint_panel.add_theme_stylebox_override("panel", _paper_box(COL_PAPER_CHIP, COL_INK, 2, 4, 10, 10))
	var hlbl := _make_label("Parmağını kaydırarak yürü • Tebeşir çizgini kesiştirip yaratıkları halka içine al!", 15, COL_INK, HORIZONTAL_ALIGNMENT_CENTER, true, 11)
	_hint_panel.add_child(hlbl)
	hint_center.add_child(_hint_panel)

func _build_level_modal() -> void:
	_level_modal = ColorRect.new()
	_level_modal.color = COL_SCRIM
	_level_modal.set_anchors_preset(Control.PRESET_FULL_RECT)
	_level_modal.visible = false
	_level_modal.process_mode = Node.PROCESS_MODE_ALWAYS
	_root.add_child(_level_modal)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_level_modal.add_child(center)

	var panel := PanelContainer.new()
	_level_panel = panel
	panel.add_theme_stylebox_override("panel", _paper_box(COL_PAPER, COL_INK, 3, 6, 14, 18))
	panel.custom_minimum_size = Vector2(600, 0)
	center.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	panel.add_child(vb)

	var hdr_row := HBoxContainer.new()
	hdr_row.alignment = BoxContainer.ALIGNMENT_CENTER
	hdr_row.add_theme_constant_override("separation", 8)
	hdr_row.add_child(IconGlyph.new().setup("seal", COL_VERMILION, Vector2(24, 24)))
	hdr_row.add_child(_make_label("YENİ MÜHÜR DAMGASI SEÇ", 26, COL_INK, HORIZONTAL_ALIGNMENT_CENTER, true, 18))
	vb.add_child(hdr_row)

	_cards_grid = GridContainer.new()
	_cards_grid.columns = 1
	_cards_grid.add_theme_constant_override("h_separation", 12)
	_cards_grid.add_theme_constant_override("v_separation", 10)
	vb.add_child(_cards_grid)

	_reroll_btn = _make_btn("Sayfayı Çevir (1 Hak)", COL_CARD, COL_INK, COL_INK, 17, 48)
	_reroll_btn.pressed.connect(func():
		SoundManager.play_ui_click()
		reroll_requested.emit()
	)
	vb.add_child(_reroll_btn)

func _build_chest_modal() -> void:
	_chest_modal = ColorRect.new()
	_chest_modal.color = COL_SCRIM
	_chest_modal.set_anchors_preset(Control.PRESET_FULL_RECT)
	_chest_modal.visible = false
	_chest_modal.process_mode = Node.PROCESS_MODE_ALWAYS
	_root.add_child(_chest_modal)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_chest_modal.add_child(center)

	var panel := PanelContainer.new()
	_chest_panel = panel
	panel.add_theme_stylebox_override("panel", _paper_box(COL_PAPER, COL_INK, 3, 6, 14, 20))
	panel.custom_minimum_size = Vector2(520, 0)
	center.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	panel.add_child(vb)

	var ch_hdr := HBoxContainer.new()
	ch_hdr.alignment = BoxContainer.ALIGNMENT_CENTER
	ch_hdr.add_theme_constant_override("separation", 10)
	ch_hdr.add_child(IconGlyph.new().setup("trophy", COL_OCHRE, Vector2(28, 28)))
	ch_hdr.add_child(_make_label("USTA SANDIĞI AÇILDI", 26, COL_INK, HORIZONTAL_ALIGNMENT_CENTER, true, 18))
	vb.add_child(ch_hdr)

	_chest_items_box = VBoxContainer.new()
	_chest_items_box.add_theme_constant_override("separation", 8)
	vb.add_child(_chest_items_box)

	var ok_btn := _make_btn("MÜHÜRLERİ KUŞAN", COL_VERMILION, COL_INK, COL_IVORY_TEXT, 21, 58)
	ok_btn.pressed.connect(func():
		SoundManager.play_ui_click()
		_chest_modal.visible = false
		chest_closed.emit()
	)
	vb.add_child(ok_btn)

func _build_pause_modal() -> void:
	_pause_modal = ColorRect.new()
	_pause_modal.color = COL_SCRIM
	_pause_modal.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause_modal.visible = false
	_pause_modal.process_mode = Node.PROCESS_MODE_ALWAYS
	_root.add_child(_pause_modal)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause_modal.add_child(center)

	var panel := PanelContainer.new()
	_pause_panel = panel
	panel.add_theme_stylebox_override("panel", _paper_box(COL_PAPER, COL_INK, 3, 6, 14, 22))
	panel.custom_minimum_size = Vector2(420, 0)
	center.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 14)
	panel.add_child(vb)

	vb.add_child(_make_label("MOLA", 30, COL_INK))
	var res_btn := _make_btn("DEVAM ET", COL_VERMILION, COL_INK, COL_IVORY_TEXT, 22, 58)
	res_btn.pressed.connect(func():
		SoundManager.play_ui_click()
		pause_toggled.emit(false)
	)
	vb.add_child(res_btn)

	var rst_btn := _make_btn("BAŞTAN BAŞLA", COL_CARD, COL_INK, COL_INK, 20, 54)
	rst_btn.pressed.connect(func():
		SoundManager.play_ui_click()
		_pause_modal.visible = false
		restart_requested.emit()
	)
	vb.add_child(rst_btn)

func _build_gameover_modal() -> void:
	_gameover_modal = ColorRect.new()
	_gameover_modal.color = COL_SCRIM
	_gameover_modal.set_anchors_preset(Control.PRESET_FULL_RECT)
	_gameover_modal.visible = false
	_gameover_modal.process_mode = Node.PROCESS_MODE_ALWAYS
	_root.add_child(_gameover_modal)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_gameover_modal.add_child(center)

	var panel := PanelContainer.new()
	_gameover_panel = panel
	panel.add_theme_stylebox_override("panel", _paper_box(COL_PAPER, COL_INK, 3, 6, 14, 22))
	panel.custom_minimum_size = Vector2(540, 0)
	center.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	panel.add_child(vb)

	vb.add_child(_make_label("TEBEŞİR KIRILDI", 34, COL_VERMILION))

	_summary_record_row = HBoxContainer.new()
	_summary_record_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_summary_record_row.add_theme_constant_override("separation", 8)
	_summary_record_row.add_child(IconGlyph.new().setup("trophy", COL_OCHRE, Vector2(22, 22)))
	_summary_record_row.add_child(_make_label("YENİ AVLU REKORU!", 20, COL_OCHRE))
	_summary_record_row.visible = false
	vb.add_child(_summary_record_row)

	var stats_card := PanelContainer.new()
	stats_card.add_theme_stylebox_override("panel", _paper_box(COL_CARD, COL_SAND_EDGE, 2, 3, 10, 12))
	_summary_stats_lbl = _make_label("", 18, COL_INK)
	_summary_stats_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	stats_card.add_child(_summary_stats_lbl)
	vb.add_child(stats_card)

	_summary_stamps_box = HFlowContainer.new()
	_summary_stamps_box.alignment = FlowContainer.ALIGNMENT_CENTER
	_summary_stamps_box.add_theme_constant_override("h_separation", 8)
	_summary_stamps_box.add_theme_constant_override("v_separation", 8)
	vb.add_child(_summary_stamps_box)

	var retry_btn := _make_btn("YENİDEN ÇİZ", COL_VERMILION, COL_INK, COL_IVORY_TEXT, 24, 64)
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
	if GameData.best_time_sec > 0.0 or GameData.best_kills > 0:
		_record_lbl.text = "En İyi: %s  •  %d Yaratık  •  En Büyük Halka: x%d" % [
			GameData.format_time(GameData.best_time_sec),
			GameData.best_kills,
			GameData.best_loop_combo
		]
	else:
		_record_lbl.text = "Tek Parmak Tebeşir Mührü  •  6 Özgün Damga"

func show_playing() -> void:
	_title_overlay.visible = false
	_play_hud.visible = true
	_level_modal.visible = false
	_chest_modal.visible = false
	_pause_modal.visible = false
	_gameover_modal.visible = false
	_boss_box.visible = false
	_boss_banner.visible = false
	_hint_fading = false
	_hint_panel.visible = true
	_hint_panel.modulate.a = 1.0
	joystick.reset_hint()
	joystick.set_active(true)
	update_mute_icons()

func dismiss_hint() -> void:
	if not _hint_panel or not _hint_panel.visible or _hint_fading:
		return
	_hint_fading = true
	var tw := create_tween()
	tw.tween_property(_hint_panel, "modulate:a", 0.0, 0.38)
	tw.tween_callback(func(): _hint_panel.visible = false)

func set_pause_visible(vis: bool) -> void:
	_pause_modal.visible = vis
	joystick.set_active(not vis)

func update_mute_icons() -> void:
	var gid := "sound_on" if SoundManager.is_enabled() else "sound_off"
	if _mute_glyph:
		_mute_glyph.set_glyph(gid, COL_INK)
	if _title_mute_glyph:
		_title_mute_glyph.set_glyph(gid, COL_INK)

func update_stats(elapsed_sec: float, kills: int, seals: int, max_combo: int, hp: float, max_hp: float, xp: float, xp_needed: float, lvl: int) -> void:
	_timer_label.text = GameData.format_time(elapsed_sec)
	_kills_label.text = "%d" % kills
	if max_combo > 1:
		_seals_label.text = "%d (x%d)" % [seals, max_combo]
	else:
		_seals_label.text = "%d" % seals
	_lvl_label.text = "SV. %d" % lvl
	_xp_bar.max_value = maxf(xp_needed, 1.0)
	_xp_bar.value = xp
	_hp_bar.max_value = maxf(max_hp, 1.0)
	_hp_bar.value = hp
	_hp_label.text = "%d/%d" % [int(ceilf(hp)), int(roundf(max_hp))]

	if _hint_panel.visible and not _hint_fading and (seals > 0 or elapsed_sec > 8.5):
		dismiss_hint()

func update_slots(upgrades: Dictionary) -> void:
	for ch in _slots_box.get_children():
		ch.queue_free()
	for uid in GameData.UPGRADE_ORDER:
		var lv := int(upgrades.get(uid, 0))
		if lv <= 0:
			continue
		var def: Dictionary = GameData.UPGRADE_DEFS[uid]
		var accent: Color = def["color"]
		var chip := PanelContainer.new()
		chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		chip.add_theme_stylebox_override("panel", _paper_box(COL_PAPER_CHIP, accent, 2, 2, 7, 4))
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 3)
		hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_child(IconGlyph.new().setup(uid, accent, Vector2(16, 16)))
		var rtxt: String = ROMAN_LV[clampi(lv, 1, 4)]
		hb.add_child(_make_label(rtxt, 12, COL_INK))
		chip.add_child(hb)
		_slots_box.add_child(chip)

func show_boss_bar(boss_name: String, max_hp: float) -> void:
	_boss_box.visible = true
	_boss_name_lbl.text = boss_name
	_boss_bar.max_value = max_hp
	_boss_bar.value = max_hp
	_boss_banner_lbl.text = boss_name + " AVLUDA!"
	_boss_banner.visible = true
	_boss_banner.modulate.a = 1.0
	_boss_banner.scale = Vector2(0.85, 0.85)
	var tw := create_tween()
	tw.tween_property(_boss_banner, "scale", Vector2(1.02, 1.02), 0.20).set_trans(Tween.TRANS_BACK)
	tw.tween_interval(1.5)
	tw.tween_property(_boss_banner, "modulate:a", 0.0, 0.38)
	tw.tween_callback(func(): _boss_banner.visible = false)

func update_boss_bar(hp: float, max_hp: float) -> void:
	_boss_bar.max_value = maxf(max_hp, 1.0)
	_boss_bar.value = maxf(0.0, hp)

func hide_boss_bar() -> void:
	_boss_box.visible = false

func show_level_up(choices: Array, rerolls_left: int) -> void:
	joystick.set_active(false)
	_on_viewport_resized()
	for ch in _cards_grid.get_children():
		ch.queue_free()
	_reroll_btn.text = "Sayfayı Çevir (%d Hak)" % rerolls_left
	_reroll_btn.disabled = (rerolls_left <= 0)
	_level_modal.visible = true

	var is_land := _cards_grid.columns > 1
	for c in choices:
		var id: String = c["id"]
		var title_txt: String = c["title"]
		var tag_txt: String = c["tag"]
		var badge_txt: String = c["badge"]
		var desc_txt: String = c["desc"]
		var accent: Color = c["color"]

		var btn := Button.new()
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0, 210 if is_land else 112)
		btn.focus_mode = Control.FOCUS_NONE
		btn.add_theme_stylebox_override("normal", _paper_box(COL_CARD, COL_INK, 2, 5, 11, 12))
		btn.add_theme_stylebox_override("hover", _paper_box(COL_PAPER, accent, 3, 5, 11, 12))
		btn.add_theme_stylebox_override("pressed", _paper_box(COL_CARD.darkened(0.05), accent, 3, 2, 11, 12))

		var hm := MarginContainer.new()
		hm.set_anchors_preset(Control.PRESET_FULL_RECT)
		hm.add_theme_constant_override("margin_left", 14)
		hm.add_theme_constant_override("margin_right", 14)
		hm.add_theme_constant_override("margin_top", 10)
		hm.add_theme_constant_override("margin_bottom", 10)
		hm.mouse_filter = Control.MOUSE_FILTER_IGNORE
		btn.add_child(hm)

		if is_land:
			var cv := VBoxContainer.new()
			cv.alignment = BoxContainer.ALIGNMENT_CENTER
			cv.add_theme_constant_override("separation", 8)
			cv.mouse_filter = Control.MOUSE_FILTER_IGNORE
			hm.add_child(cv)

			var top_h := HBoxContainer.new()
			top_h.alignment = BoxContainer.ALIGNMENT_CENTER
			top_h.add_theme_constant_override("separation", 10)
			top_h.mouse_filter = Control.MOUSE_FILTER_IGNORE
			top_h.add_child(_build_stamp_badge(id, accent, Vector2(52, 52)))
			var meta_v := VBoxContainer.new()
			meta_v.mouse_filter = Control.MOUSE_FILTER_IGNORE
			meta_v.add_child(_make_label(tag_txt, 12, accent, HORIZONTAL_ALIGNMENT_LEFT))
			meta_v.add_child(_make_label(badge_txt, 13, COL_INK_MUTED, HORIZONTAL_ALIGNMENT_LEFT))
			top_h.add_child(meta_v)
			cv.add_child(top_h)

			cv.add_child(_make_label(title_txt, 21, COL_INK, HORIZONTAL_ALIGNMENT_CENTER, true, 15))
			var d_lbl := _make_label(desc_txt, 14, COL_INK_MUTED, HORIZONTAL_ALIGNMENT_CENTER)
			d_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			d_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			cv.add_child(d_lbl)
		else:
			var hb := HBoxContainer.new()
			hb.add_theme_constant_override("separation", 14)
			hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
			hm.add_child(hb)

			hb.add_child(_build_stamp_badge(id, accent, Vector2(62, 62)))

			var tv := VBoxContainer.new()
			tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			tv.alignment = BoxContainer.ALIGNMENT_CENTER
			tv.add_theme_constant_override("separation", 4)
			tv.mouse_filter = Control.MOUSE_FILTER_IGNORE

			var th := HBoxContainer.new()
			th.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var t_lbl := _make_label(title_txt, 21, COL_INK, HORIZONTAL_ALIGNMENT_LEFT, true, 15)
			t_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			th.add_child(t_lbl)
			th.add_child(_make_label(tag_txt + " • " + badge_txt, 13, accent, HORIZONTAL_ALIGNMENT_RIGHT))
			tv.add_child(th)

			var d_lbl := _make_label(desc_txt, 14, COL_INK_MUTED, HORIZONTAL_ALIGNMENT_LEFT)
			d_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			d_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			tv.add_child(d_lbl)
			hb.add_child(tv)

		btn.pressed.connect(func():
			SoundManager.play_ui_click()
			_level_modal.visible = false
			joystick.set_active(true)
			upgrade_chosen.emit(id)
		)
		_cards_grid.add_child(btn)

func _build_stamp_badge(id: String, accent: Color, sz: Vector2) -> PanelContainer:
	var icon_panel := PanelContainer.new()
	icon_panel.custom_minimum_size = sz
	icon_panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon_panel.add_theme_stylebox_override("panel", _paper_box(COL_PAPER, accent, 2, 3, 10, 4))
	var ic := CenterContainer.new()
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ic.add_child(IconGlyph.new().setup(id, accent, sz * 0.62))
	icon_panel.add_child(ic)
	return icon_panel

func show_chest(rewards: Array[String]) -> void:
	joystick.set_active(false)
	for ch in _chest_items_box.get_children():
		ch.queue_free()
	for txt in rewards:
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", _paper_box(COL_CARD, COL_OCHRE, 2, 3, 10, 10))
		card.add_child(_make_label(txt, 19, COL_INK, HORIZONTAL_ALIGNMENT_CENTER, true, 13))
		_chest_items_box.add_child(card)
	_chest_modal.visible = true

func show_gameover(elapsed_sec: float, kills: int, seals: int, max_combo: int, level: int, is_record: bool, upgrades: Dictionary) -> void:
	joystick.set_active(false)
	_summary_record_row.visible = is_record
	_summary_stats_lbl.text = "Süre: %s   •   Mühürlenen: %d Yaratık\nÇizilen Halka: %d   •   En Büyük Halka: x%d   •   Sv. %d" % [
		GameData.format_time(elapsed_sec),
		kills,
		seals,
		max_combo,
		level
	]
	for ch in _summary_stamps_box.get_children():
		ch.queue_free()
	for uid in GameData.UPGRADE_ORDER:
		var lv := int(upgrades.get(uid, 0))
		if lv <= 0:
			continue
		var def: Dictionary = GameData.UPGRADE_DEFS[uid]
		var accent: Color = def["color"]
		var badge := PanelContainer.new()
		badge.add_theme_stylebox_override("panel", _paper_box(COL_CARD, accent, 2, 3, 8, 6))
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 5)
		hb.add_child(IconGlyph.new().setup(uid, accent, Vector2(18, 18)))
		hb.add_child(_make_label("%s %s" % [String(def["name"]), ROMAN_LV[clampi(lv, 1, 4)]], 14, COL_INK))
		badge.add_child(hb)
		_summary_stamps_box.add_child(badge)
	_gameover_modal.visible = true
