extends RefCounted
## What stands on the pages of the settings: names, icons, values and one line of explanation.
## The values themselves are kept by game.gd (SETTING_DEFAULTS).

const Haptics := preload("res://scripts/haptics.gd")

## Settings with a few named values, and those that are only on or off.
const CHOICES := {
	"quality": {"name": "Kalite", "values": ["Düşük", "Orta", "Yüksek"]},
	"button_size": {"name": "Düğme boyutu", "values": ["Küçük", "Normal", "Büyük"]},
	"button_opacity": {"name": "Düğme görünürlüğü", "values": ["Soluk", "Normal", "Net"]},
	"game_speed": {"name": "Oyun hızı", "values": ["%100", "%85", "%70"]},
	"stick_size": {"name": "Kumanda boyu", "values": ["Küçük", "Normal", "Büyük"]},
	"haptic_strength": {"name": "Titreşim gücü", "values": ["Hafif", "Normal", "Güçlü"]},
	"cam_distance": {"name": "Uzaklık", "values": ["Yakın", "Normal", "Uzak"]},
	"fps_limit": {"name": "Kare sınırı", "values": ["30", "60", "En çok"]},
	"particles": {"name": "Parçacıklar", "values": ["Az", "Normal"]},
}
const TOGGLES := {"shake": "Sarsıntı", "cam_assist": "Kamera yardımı", "left_handed": "Sol el",
	"haptics": "Titreşim", "fall_assist": "Düşüş yardımı", "fixed_stick": "Sabit kumanda kolu",
	"invert_x": "Yatay ters kamera", "invert_y": "Dikey ters kamera", "reduce_motion": "Hareketi azalt",
	"ghost": "Hayalet", "landing_ring": "İniş halkası", "show_clock": "Bölüm saati",
	"auto_quality": "Otomatik kalite", "shadows": "Gölgeler", "show_fps": "Kare sayacı",
	"muted": "Bütün sesleri kapat", "room_players": "Diğer oyuncuları göster",
	"room_emotes": "Hareketlerini göster"}
## Step of one press on - / + for each numeric setting, with its limits.
const STEPS := {
	"sensitivity": {"name": "Kamera hızı", "step": 0.2, "min": 0.4, "max": 2.0},
	"sensitivity_y": {"name": "Dikey hız", "step": 0.1, "min": 0.5, "max": 1.5},
	"master": {"name": "Ana ses", "step": 0.1, "min": 0.0, "max": 1.0},
	"music": {"name": "Müzik", "step": 0.1, "min": 0.0, "max": 1.0},
	"sound": {"name": "Sesler", "step": 0.1, "min": 0.0, "max": 1.0},
	"ui_sound": {"name": "Menü sesleri", "step": 0.1, "min": 0.0, "max": 1.0},
	"pad_rest": {"name": "Oyun kolu boşluğu", "step": 0.05, "min": 0.1, "max": 0.4},
}
const COMFORT_STEPS := {
	"pad_sensitivity": {"name": "Oyun kolu kamerası", "step": 0.2, "min": 0.4, "max": 2.0},
}
## Rows that do something when they are pressed: name and icon.
const ACTIONS := {
	"ads_info": {"name": "Reklamlar ve gizlilik", "icon": &"globe"},
	"licences": {"name": "Lisanslar", "icon": &"data"},
	"show_code": {"name": "Kodu göster", "icon": &"data"},
	"enter_code": {"name": "Kod gir", "icon": &"data"},
	"undo_code": {"name": "Kayıt aktarımını geri al", "icon": &"restart"},
	"place_buttons": {"name": "Düğmelerin yerini değiştir", "icon": &"move"},
	"reset_all": {"name": "Bütün ayarları sıfırla", "icon": &"restart"},
	"erase_progress": {"name": "İlerlemeyi sil", "icon": &"trash"},
}
## Shown as a factor; every other number is a share in percent.
const FACTORS: Array[String] = ["sensitivity", "sensitivity_y", "pad_sensitivity"]
const ROOM_KEYS: Array[String] = ["room_name", "room_players", "room_emotes"]
## The pages in the order of their tabs, the rows left and right in turn.
const PAGES: Array[Dictionary] = [
	{"name": "Oyun", "icon": &"gear", "rows": ["language", "fall_assist", "game_speed", "ghost", "show_clock",
		"landing_ring", "shake", "room_name", "room_players", "room_emotes"]},
	{"name": "Kontroller", "icon": &"pad", "rows": ["button_size", "fixed_stick", "button_opacity", "left_handed", "stick_size", "haptics", "pad_rest", "place_buttons", "haptic_strength"]},
	{"name": "Kamera", "icon": &"camera", "rows": ["sensitivity", "cam_assist", "sensitivity_y", "invert_x", "pad_sensitivity", "invert_y", "cam_distance"]},
	{"name": "Görüntü", "icon": &"picture", "rows": ["quality", "auto_quality", "fps_limit", "shadows", "particles", "show_fps", "reduce_motion"]},
	{"name": "Ses", "icon": &"sound_on", "rows": ["master", "music", "sound", "ui_sound", "muted"]},
	{"name": "Veri", "icon": &"data", "rows": ["ads_info", "licences", "show_code", "enter_code", "undo_code", "reset_all", "erase_progress"]},
]
const ICONS := {"language": &"globe", "sensitivity": &"camera", "cam_assist": &"eye", "music": &"music", "shake": &"shake",
	"sound": &"sparkle", "quality": &"picture", "button_size": &"size", "button_opacity": &"button", "fixed_stick": &"stick",
	"left_handed": &"hand", "invert_x": &"across", "invert_y": &"upright", "game_speed": &"speed", "haptics": &"buzz",
	"pad_sensitivity": &"pad", "fall_assist": &"shield", "reduce_motion": &"motion", "ghost": &"ghost",
	"landing_ring": &"target", "show_clock": &"clock", "stick_size": &"stick", "haptic_strength": &"buzz", "pad_rest": &"pad",
	"sensitivity_y": &"upright", "cam_distance": &"far", "auto_quality": &"auto", "fps_limit": &"speed", "shadows": &"sun",
	"particles": &"sparkle", "show_fps": &"bars", "master": &"sound_on", "ui_sound": &"button", "muted": &"sound_off",
	"room_name": &"restart", "room_players": &"paw", "room_emotes": &"motion"}
const NOTES := {
	"ads_info": "Gizlilik politikası",
	"licences": "Açık kaynak lisansları",
	"room_players": "Odada diğer oyuncuları gör.",
	"room_emotes": "Oyuncuların gönderdiği hareketleri gör.",
	"room_name": "Oyunun senin için seçtiği oda adı.",
	"show_code": "Kayıt kodu: ilerlemeni sakla ya da başka cihazına taşı.",
	"enter_code": "Bir kayıt koduna bak, sonra istersen ilerlemeni değiştir.",
	"undo_code": "Son koddan önceki ilerlemene dön. Ayarların kalır.",
	"": "Bir ayara dokun, ne yaptığı burada yazar.",
	"language": "Oyunun bütün yazılarının dili.",
	"sensitivity": "Parmakla sürükleyince kameranın ne kadar hızlı döndüğü.",
	"sensitivity_y": "Yukarı ve aşağı bakışın hızı, yana dönüşe göre. 1.0 ikisi aynı demek.",
	"cam_assist": "Sen dokunmazken kamera yürüdüğün yöne kendiliğinden döner.",
	"cam_distance": "Kameranın hayvanından ne kadar uzakta durduğu.",
	"master": "Bütün seslerin yüksekliği, müzik de içinde.",
	"music": "Arkada çalan müziğin sesi.",
	"shake": "Çarpınca ve yere çakılınca görüntü sarsılır.",
	"sound": "Zıplama, vuruş ve toplama gibi seslerin yüksekliği.",
	"ui_sound": "Düğmelerin ve menülerin sesi, Sesler ayarına göre.",
	"muted": "Müzik ve sesler susar. Yukarıdaki değerler unutulmaz.",
	"quality": "Yüksek daha keskin görünür, düşük eski telefonlarda daha akıcıdır.",
	"auto_quality": "Oyun takılırsa kalite bir basamak düşer. Kendin seçersen karışmaz.",
	"fps_limit": "Saniyedeki en çok resim. 30 pili korur ve telefonu serin tutar.",
	"shadows": "Güneşin yaptığı gölgeler. Kapalıyken ayakların altında yuvarlak gölge kalır.",
	"particles": "Toz, yıldız ve konfeti miktarı.",
	"show_fps": "Oynarken saniyede kaç resim çizildiğini köşede gösterir.",
	"button_size": "Zıpla, Vur ve Yuvarlan düğmelerinin büyüklüğü.",
	"button_opacity": "Dokunmatik düğmelerin ne kadar belirgin göründüğü.",
	"stick_size": "Büyük kolda parmağın daha uzağa gider, küçük kolda daha az.",
	"fixed_stick": "Açıkken kumanda kolu hep aynı yerde durur, kapalıyken parmağının altında belirir.",
	"left_handed": "Kumanda kolunu sağa, düğmeleri sola alır.",
	"invert_x": "Sağa sürükleyince kamera sola döner.",
	"invert_y": "Yukarı sürükleyince kamera aşağı bakar.",
	"game_speed": "Oyun hızı: yalnız oynarken yavaşlar, bölüm saati de. Madalyalar aynı kalır.",
	"haptics": "Zıplayınca, vurunca ve canın gidince telefon titrer.",
	"haptic_strength": "Titreşimlerin gücü ve uzunluğu.",
	"pad_rest": "Oyun kolu kendiliğinden yürütüyorsa artır: ortadaki bu kadarı sayılmaz.",
	"place_buttons": "Zıpla, Vur, Yuvarlan ve kumanda kolunu istediğin yere sürükle.",
	"pad_sensitivity": "Oyun kolu kamerası: oyun kolunun sağ çubuğu. Dokunmatik için Kamera hızı ayarını kullan.",
	"fall_assist": "Düşüş yardımı: 3 düşüşten sonra bir kalkan, 5 düşüşten sonra yer atlama önerilir.",
	"landing_ring": "Havadayken nereye ineceğini gösteren halka.",
	"show_clock": "Oynarken geçen süreyi yukarıda gösterir. Süre kapalıyken de tutulur.",
	"reduce_motion": "Sarsıntı, zıplayan menüler ve parlamalar yerine yumuşak geçişler.",
	"ghost": "En iyi koşun yarı saydam bir hayvan olarak seninle koşar.",
	"reset_all": "Bütün sayfalar ilk haline döner. İlerlemen kalır.",
	"erase_progress": "Oyuna en baştan başlamak için. Önce iki kez sorulur.",
}


static func step_info(key: String) -> Dictionary:
	return STEPS[key] if STEPS.has(key) else COMFORT_STEPS.get(key, {})


static func name_of(key: String) -> String:
	if key == "language":
		return "Dil / Language"
	if CHOICES.has(key):
		return CHOICES[key].name
	if key == "ads_info" and Ads.mode() == "off":
		return "Gizlilik politikası"  # nothing about ads in a game without them
	if ACTIONS.has(key):
		return ACTIONS[key].name
	return TOGGLES[key] if TOGGLES.has(key) else step_info(key).name


static func privacy_url() -> String:
	return String(ProjectSettings.get_setting("pofuduk/privacy_url", "")).strip_edges()


## False for a row that would do nothing on this device.
static func useful(key: String) -> bool:
	if key == "ads_info":
		return not privacy_url().is_empty()
	if key in ROOM_KEYS:
		return Game.room_flow != null
	return key != "haptic_strength" or Haptics.supported() or Haptics.backend.is_valid()


## The values of a choice that this device can tell apart. The iPhone app and most browsers show 60
## frames at most, so "60" would be the same as no limit there.
static func offered(key: String) -> Array:
	if key == "fps_limit" and (OS.has_feature("web") or OS.has_feature("ios")):
		return [0, 2]
	return range(CHOICES[key].values.size())


static func page_of(key: String) -> int:
	for i in PAGES.size():
		if key in PAGES[i].rows:
			return i
	return 0
