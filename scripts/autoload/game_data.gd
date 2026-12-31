extends Node

const SAVE_PATH := "user://muhur_ciragi_save.json"

var best_time_sec: float = 0.0
var best_kills: int = 0
var best_loop_combo: int = 0
var sound_enabled: bool = true

# Strictly 6 handcrafted, mechanically distinct Grimoire Stamps (zero filler bloat)
const UPGRADE_ORDER: Array[String] = [
	"ember_chalk",
	"echo_seal",
	"master_chalk",
	"brass_pendulum",
	"clay_wand",
	"kiln_armor"
]

const UPGRADE_DEFS := {
	"ember_chalk": {
		"id": "ember_chalk",
		"name": "Kor Tebeşiri",
		"tag": "ÇİZGİ YAKAR",
		"color": Color(0.85, 0.31, 0.20),
		"max_lv": 4,
		"levels": [
			"Çizdiğin tebeşir izi üzerinden geçenleri yakar ve %35 yavaşlatır.",
			"Mühürlenen alan 3 sn korlaşır, içine girenleri sürekli yakar.",
			"Kor çizgi hasarı +%60 artar, yavaşlatma %50 olur.",
			"Çember kapandığında merkezde dev bir fırın sütunu patlar!"
		]
	},
	"echo_seal": {
		"id": "echo_seal",
		"name": "Yankı Mührü",
		"tag": "ÇEMBER GÜCÜ",
		"color": Color(0.88, 0.64, 0.20),
		"max_lv": 4,
		"levels": [
			"Mühür hasarı +%40 artar ve 0.45 sn sonra ikinci kez vurur.",
			"Çember merkezinden dışarı 6 taş dikeni fırlar.",
			"Yankı vuruşu düşmanları merkeze doğru vakumlar (+8 diken).",
			"Çifte yankı + 12 taş dikeni • Dev mühür sarsıntısı!"
		]
	},
	"master_chalk": {
		"id": "master_chalk",
		"name": "Usta Tebeşiri",
		"tag": "HIZ & MENZİL",
		"color": Color(0.12, 0.48, 0.55),
		"max_lv": 4,
		"levels": [
			"Tebeşir izi +%35 uzar, yürüme hızı +%14 artar.",
			"Tebeşir izi +%70 uzar, boncuk çekim alanı ikiye katlanır.",
			"Yürüme hızı +%28 • Geniş sürüleri tek halkada sar!",
			"Dev tebeşir menzili • Çember kapatınca 2 sn hız patlaması!"
		]
	},
	"brass_pendulum": {
		"id": "brass_pendulum",
		"name": "Pirinç Sarkaç",
		"tag": "SÜRÜ GÜTME",
		"color": Color(0.72, 0.52, 0.18),
		"max_lv": 4,
		"levels": [
			"Etrafında dönen ağır pirinç gülle yaratıkları savurup toplar.",
			"2 pirinç sarkaç • Daha sert geri itme ve hasar.",
			"3 pirinç sarkaç • Zırhlı muhafızları sersemletir.",
			"4 ağır gülle • Çember içine sürü gütmek çok kolaylaşır!"
		]
	},
	"clay_wand": {
		"id": "clay_wand",
		"name": "Kil Bilyesi",
		"tag": "ASA ATIŞI",
		"color": Color(0.42, 0.36, 0.30),
		"max_lv": 4,
		"levels": [
			"Asa 2 kil bilyesi birden fırlatır, atış hızı +%25 artar.",
			"Bilyeler 1 düşmanı delip geçer ve geri iter.",
			"3 kil bilyesi • Yüksek sersemletme ve kırılma hasarı.",
			"4 ağır bilye • Çarpınca şarapnel parçalarına ayrılır!"
		]
	},
	"kiln_armor": {
		"id": "kiln_armor",
		"name": "Sırlı Zırh",
		"tag": "KORUMA & CAN",
		"color": Color(0.32, 0.54, 0.34),
		"max_lv": 4,
		"levels": [
			"+30 Maks Can, anında iyileşme ve 10 sn'de yenilenen porselen kalkan.",
			"+30 Maks Can • Kalkan kırılınca etraftaki düşmanları uzağa savurur.",
			"+40 Maks Can • Kalkan 7 sn'de yenilenir, saniyede +1.2 Can.",
			"+50 Maks Can • Kalkan 5 sn'de yenilenir ve kırılınca taş halkası saçar!"
		]
	}
}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	load_save()

func load_save() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return
	var txt := f.get_as_text()
	f.close()
	var parsed: Variant = JSON.parse_string(txt)
	if typeof(parsed) == TYPE_DICTIONARY:
		var d: Dictionary = parsed
		best_time_sec = float(d.get("best_time_sec", 0.0))
		best_kills = int(d.get("best_kills", 0))
		best_loop_combo = int(d.get("best_loop_combo", 0))
		sound_enabled = bool(d.get("sound_enabled", true))

func save_data() -> void:
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify({
		"best_time_sec": best_time_sec,
		"best_kills": best_kills,
		"best_loop_combo": best_loop_combo,
		"sound_enabled": sound_enabled
	}))
	f.close()

func record_run(time_sec: float, kills: int, max_combo: int) -> bool:
	var is_rec := false
	if time_sec > best_time_sec:
		best_time_sec = time_sec
		is_rec = true
	if kills > best_kills:
		best_kills = kills
		is_rec = true
	if max_combo > best_loop_combo:
		best_loop_combo = max_combo
		is_rec = true
	save_data()
	return is_rec

func format_time(sec: float) -> String:
	var t := int(max(sec, 0.0))
	return "%02d:%02d" % [t / 60, t % 60]
