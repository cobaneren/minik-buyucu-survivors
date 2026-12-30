extends Node

const SAVE_PATH := "user://save.json"

var best_time_sec: float = 0.0
var best_kills: int = 0
var best_level: int = 1
var total_runs: int = 0
var sound_enabled: bool = true

const SPELL_DEFS := {
	"star_bolt": {
		"id": "star_bolt",
		"name": "Yıldız Okları",
		"evo_name": "Süpernova Yağmuru",
		"icon": "✦",
		"color": Color(0.39, 0.90, 0.95),
		"evo_tome": "multicast",
		"desc": "En yakın düşmanlara ışıldayan yıldız okları fırlatır.",
		"evo_desc": "Her vuruşta 3 mini yıldıza bölünen prizmatik fırtına!",
		"levels": [
			"2 ok • Hızlı atış",
			"3 ok • +Hasar",
			"4 ok • +1 Delip geçme",
			"5 ok • Seri atış",
			"6 ok • +2 Delip geçme, yüksek hasar"
		]
	},
	"fireball": {
		"id": "fireball",
		"name": "Ateş Topu",
		"evo_name": "Ejderha Meteoru",
		"icon": "🔥",
		"color": Color(1.0, 0.56, 0.18),
		"evo_tome": "tome_area",
		"desc": "En kalabalık sürüye patlayan ateş topu savurur.",
		"evo_desc": "Gökten dev meteorlar indirir, yeri 3.5 sn lavla yakar!",
		"levels": [
			"Kalabalık hedefli ateş patlaması",
			"+35% patlama alanı & hasar",
			"2 ateş topu aynı anda!",
			"+45% hasar & daha hızlı",
			"3 dev ateş topu & sarsıntı!"
		]
	},
	"frost_shards": {
		"id": "frost_shards",
		"name": "Buzul Kristalleri",
		"evo_name": "Mutlak Sıfır Fırtınası",
		"icon": "❄",
		"color": Color(0.48, 0.85, 1.0),
		"evo_tome": "boots",
		"desc": "Leo'nun etrafında dönen buz kristalleri düşmanı yavaşlatır.",
		"evo_desc": "Çift ters halka + düşmanları donduran buz novası!",
		"levels": [
			"2 dönen buz kristali • %40 yavaşlatma",
			"3 kristal • +Hasar",
			"4 kristal • Daha hızlı dönüş",
			"5 kristal • Geniş yörünge",
			"6 kristal • Güçlü geri itme & donma!"
		]
	},
	"chain_lightning": {
		"id": "chain_lightning",
		"name": "Zincirleme Yıldırım",
		"evo_name": "Fırtına Hükümdarı",
		"icon": "⚡",
		"color": Color(0.95, 0.90, 0.35),
		"evo_tome": "wizard_hat",
		"desc": "Asadan fırlayıp düşmandan düşmana sıçrayan şimşek.",
		"evo_desc": "2 kat hızlı çarpar, uçlarda patlayan yıldırım küresi bırakır!",
		"levels": [
			"3 düşmana sıçrayan şimşek",
			"4 hedef • +Hasar",
			"5 hedef • Daha hızlı",
			"6 hedef • Yüksek kritik şansı",
			"8 hedef • Devasa elektrik zinciri!"
		]
	},
	"arcane_tornado": {
		"id": "arcane_tornado",
		"name": "Büyülü Kasırga",
		"evo_name": "Karadelik Hortumu",
		"icon": "🌀",
		"color": Color(0.56, 0.96, 0.72),
		"evo_tome": "magnet",
		"desc": "Düşmanları içine çekip savuran mistik rüzgar hortumu.",
		"evo_desc": "Devasa çekim alanı; sonunda patlayan büyü şoku!",
		"levels": [
			"1 çekim hortumu",
			"+Genişlik & çekim gücü",
			"2 hortum aynı anda!",
			"+Hasar & uzun süre",
			"3 dev hortum • Süper çekim!"
		]
	},
	"star_aura": {
		"id": "star_aura",
		"name": "Yıldız Kalkanı",
		"evo_name": "Güneş Tapınağı",
		"icon": "☀",
		"color": Color(1.0, 0.85, 0.42),
		"evo_tome": "crystal_heart",
		"desc": "Etrafına kutsal dalgalar yayar ve yenilenen kalkan verir.",
		"evo_desc": "Can yenileyen dev aura; kalkan kırılınca dev şok dalgası!",
		"levels": [
			"Kutsal hale + 12 sn yenilenen kalkan",
			"+Alan & hasar • 10 sn kalkan",
			"+Geri itme • 8.5 sn kalkan",
			"+Yüksek hasar • 7 sn kalkan",
			"Dev altın hale • 5 sn kalkan!"
		]
	}
}

const TOME_DEFS := {
	"wizard_hat": {
		"id": "wizard_hat",
		"name": "Büyücünün Şapkası",
		"icon": "🎩",
		"color": Color(0.55, 0.72, 1.0),
		"stat": "Bekleme süresi -10%",
		"evo_pair": "chain_lightning"
	},
	"multicast": {
		"id": "multicast",
		"name": "Çoğaltma Küresi",
		"icon": "🔮",
		"color": Color(0.42, 0.95, 0.88),
		"stat": "Büyülere +1 mermi / atış",
		"evo_pair": "star_bolt"
	},
	"tome_area": {
		"id": "tome_area",
		"name": "Kadim Kitap",
		"icon": "📘",
		"color": Color(1.0, 0.68, 0.34),
		"stat": "Büyü alanı & yarıçapı +18%",
		"evo_pair": "fireball"
	},
	"boots": {
		"id": "boots",
		"name": "Hız Çizmesi",
		"icon": "🥾",
		"color": Color(0.52, 0.94, 0.65),
		"stat": "Yürüme hızı +12%",
		"evo_pair": "frost_shards"
	},
	"magnet": {
		"id": "magnet",
		"name": "Mana Mıknatısı",
		"icon": "🧲",
		"color": Color(1.0, 0.48, 0.68),
		"stat": "XP toplama menzili +35%, XP +15%",
		"evo_pair": "arcane_tornado"
	},
	"crystal_heart": {
		"id": "crystal_heart",
		"name": "Kristal Kalp",
		"icon": "💖",
		"color": Color(1.0, 0.42, 0.54),
		"stat": "+25 Maks Can & +0.6 Can/sn",
		"evo_pair": "star_aura"
	}
}

const SPELL_ORDER: Array[String] = [
	"star_bolt",
	"fireball",
	"frost_shards",
	"chain_lightning",
	"arcane_tornado",
	"star_aura"
]

const TOME_ORDER: Array[String] = [
	"wizard_hat",
	"multicast",
	"tome_area",
	"boots",
	"magnet",
	"crystal_heart"
]

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	load_save()

func load_save() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		return
	var txt := file.get_as_text()
	file.close()
	var parsed: Variant = JSON.parse_string(txt)
	if typeof(parsed) == TYPE_DICTIONARY:
		var d: Dictionary = parsed
		best_time_sec = float(d.get("best_time_sec", 0.0))
		best_kills = int(d.get("best_kills", 0))
		best_level = int(d.get("best_level", 1))
		total_runs = int(d.get("total_runs", 0))
		sound_enabled = bool(d.get("sound_enabled", true))

func save_data() -> void:
	var d := {
		"best_time_sec": best_time_sec,
		"best_kills": best_kills,
		"best_level": best_level,
		"total_runs": total_runs,
		"sound_enabled": sound_enabled
	}
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		return
	file.store_string(JSON.stringify(d))
	file.close()

func record_run(time_sec: float, kills: int, level: int) -> bool:
	total_runs += 1
	var is_record := false
	if time_sec > best_time_sec:
		best_time_sec = time_sec
		is_record = true
	if kills > best_kills:
		best_kills = kills
		is_record = true
	if level > best_level:
		best_level = level
	save_data()
	return is_record

func format_time(sec: float) -> String:
	var total := int(max(sec, 0.0))
	var mins := total / 60
	var rem := total % 60
	return "%02d:%02d" % [mins, rem]
