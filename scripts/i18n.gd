extends RefCounted
## The two languages of the game. The Turkish wording in the code is the key, so Turkish needs no
## table of its own; EN holds the English wording of every text the player can read.
##
## How a text is translated:
## - Label, Button and Label3D translate a plain key by themselves (Godot's auto translation), also
##   when the language changes while they are on screen.
## - Texts with numbers or names are put together as `tr("...%d...") % n`; who shows them builds
##   them again on NOTIFICATION_TRANSLATION_CHANGED. In static functions: `Game.tr("...")`.
## - Game.toast takes a plain key or a text that is already translated.
## The table is code and not a CSV, so nothing has to be imported and every export has it.
## tests/i_i18n.gd finds Turkish texts in the code that are missing here.

const LANGUAGES: Array[String] = ["tr", "en"]
## Names on the buttons of the setting, never translated.
const LANGUAGE_NAMES := {"tr": "Türkçe", "en": "English"}

const EN := {
	# Title, menus
	"Oyna": "Play",
	"Kilitli": "Locked",
	"Şapkalar": "Hats",
	"Aksesuarlar": "Extras",
	"Ayarlar": "Settings",
	"Nasıl oynanır?": "How to play",
	"Tamam": "OK",
	"Geri": "Back",
	"Hayvanını seç": "Pick your animal",
	"%d hazine daha": "%d more to find",
	"Önce: %s": "First: %s",
	"En iyi: %s": "Best: %s",
	"En iyi süre: %s": "Best time: %s",
	"Henüz bitmedi": "Not finished yet",
	"Girmek için halkada bekle": "Wait in the ring to go in",
	"Para %d/%d": "Coins %d/%d",
	"Gizli hazine: %d/%d": "Hidden treasures: %d/%d",
	"Bronz": "Bronze",
	"Gümüş": "Silver",
	"Altın": "Gold",
	# Pause
	"Duraklatıldı": "Paused",
	"Devam": "Continue",
	"Ses: Açık": "Sound: On",
	"Ses: Kapalı": "Sound: Off",
	"Takıldım": "I'm stuck",
	"Yeniden başla": "Restart",
	"Köye dön": "To the village",
	"Ana menü": "Main menu",
	# Result
	"Bölüm tamam!": "Level complete!",
	"Yeni rekor!": "New record!",
	"Süre: %s": "Time: %s",
	"Altın para: %d": "Coins: %d",
	"Kurtarılan dostlar: %d/%d": "Friends freed: %d/%d",
	"Sonraki bölüm": "Next level",
	"Tekrar oyna": "Play again",
	"Bölümü bitir": "Finish the level",
	"Bütün arkadaşları kurtar": "Free all your friends",
	"Gümüş süreyi geç": "Beat the silver time",
	# Shop
	"Şu an böylesin": "This is you now",
	"Takılı": "Wearing it",
	"Senin": "Yours",
	"Tak": "Put on",
	"Çıkar": "Take off",
	"Fiyat: %d altın": "Price: %d coins",
	"Satın al: %d": "Buy: %d",
	"Fiyat: %d  •  %d eksik": "Price: %d  •  %d short",
	"Yetersiz altın": "Not enough coins",
	# Settings
	"Genel": "General",
	"Rahatlık": "Comfort",
	"Kontroller": "Controls",
	"Görüntü": "Graphics",
	"Düşük": "Low",
	"Orta": "Mid",
	"Yüksek": "High",
	"Düğme boyutu": "Button size",
	"Küçük": "Small",
	"Normal": "Normal",
	"Büyük": "Large",
	"Oyun hızı": "Game speed",
	"Düğme netliği": "Button opacity",
	"Soluk": "Faint",
	"Net": "Solid",
	"Sabit kumanda kolu": "Fixed stick",
	"Yatay ters kamera": "Invert camera X",
	"Dikey ters kamera": "Invert camera Y",
	"%100": "100%",
	"%85": "85%",
	"%70": "70%",
	"%%%d": "%d%%",
	"Sarsıntı": "Screen shake",
	"Hareketi azalt": "Reduce motion",
	"Hayalet": "Ghost",
	"Kamera yardımı": "Camera help",
	"Sol el": "Left-handed",
	"Titreşim": "Vibration",
	"Düşünce yardım": "Help after falls",
	"Kamera hızı": "Camera speed",
	"Müzik": "Music",
	"Sesler": "Sounds",
	"Kol kamerası": "Stick camera",
	"Açık": "On",
	"Kapalı": "Off",
	"Oyun hızı: yalnız oynarken yavaşlar, bölüm saati de. Madalyalar aynı kalır.":
		"Game speed: slows down play and the level clock. Medals stay the same.",
	"Kol kamerası: oyun kolunun sağ çubuğu. Dokunmatik için Kamera hızı ayarını kullan.":
		"Stick camera: the right stick of a controller. For touch, use Camera speed.",
	"Düşünce yardım: 3 düşüşten sonra bir kalkan, 5 düşüşten sonra yer atlama önerilir.":
		"Help after falls: a shield after 3 falls, a skip ahead after 5.",
	# How to play, touch buttons
	"Yürü": "Walk",
	"Bak": "Look",
	"Zıpla": "Jump",
	"Vur": "Hit",
	"Yuvarlan": "Roll",
	"Sol yarıda parmağını sürükle.": "Drag your thumb on the left side.",
	"Sağ yarıda sürükle, kamera döner.": "Drag on the right side to turn the camera.",
	"Basılı tutarsan daha yükseğe zıplarsın.": "Hold it to jump higher.",
	"Kafesleri aç, sandıkları kır, düşmanları kov.": "Open cages, smash crates, bop enemies.",
	"Hızlan ve alçak yerlerin altından geç.": "Speed up and slip under low places.",
	"Havada ileri atıl, geniş boşlukları geç.": "Dive forward in the air to cross wide gaps.",
	"Yere çakıl. Hemen zıplarsan çok yükselirsin.": "Slam the ground. Jump right after to go very high.",
	"Duvara yaslanınca bas, duvardan sekersin.": "Press it against a wall to bounce off.",
	# Help after falls
	"Kalkan al": "Take a shield",
	"Bir kalbini korur": "Protects one heart",
	"Sonraki noktaya geç": "Skip ahead",
	"Bu turda altın madalya yok": "No gold medal this run",
	# Animals
	"Civciv": "Chick",
	"Kedi": "Cat",
	"Tavşan": "Rabbit",
	"Kurbağa": "Frog",
	"Tilki": "Fox",
	"Penguen": "Penguin",
	# Places
	"Çayır Adaları": "Meadow Islands",
	"Kar Tepeleri": "Snowy Hills",
	"Mantar Ormanı": "Mushroom Forest",
	"Kum Harabeleri": "Desert Ruins",
	"Bulut Şatosu": "Cloud Castle",
	"Fener Vadisi": "Lantern Valley",
	"Pofuduk Köyü": "Pofuduk Village",
	# Hats
	"Şapkasız": "No hat",
	"Kasket": "Cap",
	"Kova Şapka": "Bucket Hat",
	"Hasır Şapka": "Straw Hat",
	"Çiçek Tacı": "Flower Crown",
	"Parti Şapkası": "Party Hat",
	"Aşçı Şapkası": "Chef's Hat",
	"Bere": "Beanie",
	"Ponponlu Bere": "Pom-pom Beanie",
	"Mantar Şapka": "Mushroom Hat",
	"Kâşif Şapkası": "Explorer Hat",
	"Kovboy Şapkası": "Cowboy Hat",
	"Silindir Şapka": "Top Hat",
	"Pervaneli Şapka": "Propeller Hat",
	"Korsan Şapkası": "Pirate Hat",
	"Kulaklık": "Headphones",
	"Büyücü Şapkası": "Wizard Hat",
	"Şövalye Miğferi": "Knight's Helmet",
	"Taç": "Crown",
	# Accessories
	"Aksesuarsız": "No extras",
	"Papyon": "Bow Tie",
	"Bandana": "Bandana",
	"Atkı": "Scarf",
	"Gözlük": "Glasses",
	"Sırt Çantası": "Backpack",
	"Pelerin": "Cape",
	# Messages
	"Kalkan seni korudu!": "Your shield saved you!",
	"Tekrar dene!": "Try again!",
	"Gizli hazine! %d/%d": "Hidden treasure! %d/%d",
	"Yeni hayvan: %s!": "New animal: %s!",
	"Bütün arkadaşlar kurtuldu! ★": "All your friends are free! ★",
	"Arkadaşını kurtardın! %d/%d": "You freed a friend! %d/%d",
	"Kayıt noktası": "Checkpoint",
	"Arkadaş %d/%d": "Friends %d/%d",
	"Açık!": "Open!",
	"Kapı açıldı!": "The gate is open!",
	"Kapı için %d arkadaş gerek": "Free %d friends to open the gate",
	"Akıcı olsun diye görüntü kalitesi düşürüldü": "Graphics lowered to keep the game smooth",
	"Homur uyandı! Başı dönünce üstüne zıpla!": "Grumble is awake! Jump on him when he gets dizzy!",
	"Şimdi olmaz! Önce duvara çarpsın.": "Not yet! Let him hit a wall first.",
	"Homur pes etti! Yol açıldı!": "Grumble gives up! The way is open!",
	# Village
	"Bütün adalar tamam! Köyde bayram var ★": "All islands done! Party in the village ★",
	"Köydeki bütün altınları buldun!": "You found every coin in the village!",
	"Gizli altın: %d/%d": "Hidden coins: %d/%d",
	# Goal board
	"Hedefler": "Goals",
	"%s  •  +%d altın": "%s  •  +%d coins",
	"Hedef tamam: +%d altın ★": "Goal done: +%d coins ★",
	"Bir gizli hazine bul": "Find a hidden treasure",
	"%d böceğin üstünde zıpla": "Bounce on %d beetles",
	"5 dostu tek koşuda kurtar": "Free 5 friends in one run",
	"%s ile bitir": "Finish as the %s",
	"Hiç kalp kaybetmeden bitir": "Finish without losing a heart",
	"%d gizli altın bul": "Find %d of the hidden coins",
	"Bütün paraları topla": "Collect all the coins",
	"Altın süreyi geç": "Beat the gold time",
	# Villagers
	"bronz": "bronze",
	"gümüş": "silver",
	"altın": "gold",
	"Kafesten çıkardığın için sağ ol! Bayrağımızı gördün mü?": "Thanks for letting me out of that cage! Have you seen our flag?",
	"Kar fenerimiz ne güzel parlıyor! Burada hiç üşümüyorum.": "Look how our snow lantern glows! I'm never cold here.",
	"Mantar lambamız geceleri de yanıyor. Kendimi evde gibi hissediyorum!": "Our mushroom lamp shines all night. It feels just like home!",
	"Güneş taşımızı kapının yanına diktik. Parıl parıl!": "We put our sun stone next to the gate. So shiny!",
	"Bulut sancağımız rüzgârda dalgalanıyor. Yukarıdan geldim ben!": "Our cloud banner waves in the wind. I came from way up there!",
	"Kapının yanına vadimizden bir fener astık. Artık gece hiç karanlık değil!": "We hung a lantern from our valley next to the gate. The night is never dark now!",
	"Beni kafesten kurtardığın için çok sağ ol!": "Thank you so much for freeing me!",
	"Bütün adaları dolaştın! Köyümüz artık bayram yeri gibi.": "You've been to every island! It's party time in our village.",
	"Köyümüze hoş geldin!": "Welcome to our village!",
	"Sıradaki durak: %s! Kapısının önündeki halkada biraz bekle.": "Next stop: %s! Wait in the ring in front of its gate.",
	"%s bölümünde hâlâ kafeste dostlarımız var. Hepsini tek koşuda bulabilir misin?": "%s: some friends are still in cages there. Can you find them all in one run?",
	"Bir hazine hâlâ %s bölümünde saklı!": "One treasure is still hidden in %s!",
	"%s bölümünde %d gizli hazine varmış. Köşelere iyi bak!": "They say %s hides %d treasures. Check every corner!",
	"%s: biraz daha hızlı koşarsan %s madalya senin!": "%s: run a little faster and the %s medal is yours!",
	"Panoda %d hedef asılı. Bitirene altın var!": "Goals on the board: %d. Each one pays coins!",
	# Hints: Meadow Islands
	"Sol çubukla yürü! Büyük ağaca ulaş.": "Walk with the left stick! Go to the big tree.",
	"Zıpla! Basılı tut, daha yükseğe çık.": "Jump! Hold it to go higher.",
	"Kafese vur!": "Hit the cage!",
	"Yuvarlan ya da üstüne zıpla!": "Roll into it or jump on top!",
	"Zıpla, havada Vur: ileri atıl!": "Jump, then Hit in the air: dive forward!",
	"Şelalenin arkasından bir ışık sızıyor...": "A light shines behind the waterfall...",
	"Havada Yuvarlan: yere çakıl!": "Roll in the air: slam the ground!",
	"Duvara zıpla, tekrar Zıpla!": "Jump at the wall, then Jump again!",
	# Snowy Hills
	"Buz kaygan! Dönmeden önce yavaşla.": "Slippery ice! Slow down before you turn.",
	"Dar buz! Köşede acele etme.": "Narrow ice! Take the corner slowly.",
	"Çatlak kar düşer! Durma, koş.": "Cracked snow falls! Don't stop, run.",
	"Havada Yuvarlan, yere değince Zıpla!": "Roll in the air, then Jump when you land!",
	"Rüzgâra gir, seni yukarı taşır!": "Step into the wind, it carries you up!",
	"Boşluktaki rüzgâra atla!": "Jump into the wind over the gap!",
	"Karşı adaya: havada Vur, ileri atıl!": "To the next island: Hit in the air to dive!",
	"Buz tacına tırman!": "Climb the ice crown!",
	"Kestirme: Zıpla, havada Vur!": "Shortcut: Jump, then Hit in the air!",
	"Kestirme: duvardan duvara zıpla!": "Shortcut: jump from wall to wall!",
	# Mushroom Forest
	"Zıplayan mantar! Üstüne çık.": "A bouncy mushroom! Hop on.",
	"Zıpla'yı basılı tut: daha yükseğe!": "Hold Jump to go higher!",
	"Mantarlar dönüyor! Yaklaşınca bin.": "Spinning mushrooms! Hop on when one comes close.",
	"Zıpla'yı basılı tut, dönen mantara kon!": "Hold Jump and land on the spinning mushroom!",
	"Kestirme! Havada Vur, rüzgâra atıl.": "Shortcut! Hit in the air and dive into the wind.",
	# Desert Ruins
	"Güneş taşına bas, kapı açılsın!": "Step on the sun stone to open the door!",
	"Yuvarlanan taş! Geçsin, sonra koş.": "Rolling stone! Let it pass, then run.",
	"Güneş taşı köprüyü kaldırır. Işıklar sönmeden geç!": "The sun stone lifts the bridge. Cross before the lights go out!",
	"Koyu yoldan uzak dur, kenardan çık!": "Keep off the dark path, climb along the edge!",
	"Çatlak taş çöker. Üstünde durma, hemen zıpla!": "Cracked stone falls. Don't stand still, jump!",
	"Son güneş taşı: basamaklardan tepeye koş!": "The last sun stone: run up the steps to the top!",
	# Lantern Valley
	"Fenere vur: söner, ay taşları belirir!": "Hit the lantern: it goes out and the moon stones appear!",
	"Fener yanınca kehribar kareler tutar, sönünce ay taşları.": "Lit lanterns hold the amber squares, dark ones the moon stones.",
	"Her adacıkta bir fener var: vur, bak, zıpla!": "Every islet has a lantern: hit it, look, jump!",
	"Mantar seni fırlatır. Önce feneri yak!": "The mushroom throws you up. Light the lantern first!",
	"Sakin yol: çatlak taşta durma, hemen zıpla!": "The quiet way: don't stop on cracked stone, jump on!",
	"Ustalara: havada fenere Vur, karşıya atıl!": "For experts: Hit the lantern in mid-air and dive across!",
	# Cloud Castle
	"Buluta çık ve bekle: çöker, sonra seni yukarı fırlatır!": "Stand on the cloud and wait: it sinks, then throws you up!",
	"Buluta atla, o seni karşıya fırlatsın!": "Jump on the cloud and let it throw you across!",
	"Altın halka yanınca Zıpla: çok daha yükseğe!": "Jump when the gold ring lights up: much higher!",
	"Buluttan buluta: yönü havada ver.": "From cloud to cloud: steer in the air.",
	"Değirmen sepeti gelince üstüne atla, tepeyi geçince in!": "Hop on a windmill basket, get off past the top!",
	"Ustalara kestirme: altın halkada Zıpla!": "Shortcut for experts: Jump on the gold ring!",
	"İki değirmen! Sepetler yan yana gelince diğerine geç.": "Two windmills! Switch when the baskets meet.",
}


## Makes both languages known to Godot. Turkish gets a table too (every key is its own text):
## without one Godot would fall back to English.
static func install() -> void:
	var texts := {"tr": Translation.new(), "en": Translation.new()}
	for code: String in texts:
		texts[code].locale = code
	for key: String in EN:
		texts.tr.add_message(key, key)
		texts.en.add_message(key, EN[key])
	for code: String in texts:
		TranslationServer.add_translation(texts[code])


## Turkish for a device set to Turkish ("tr", "tr_TR", "tr-CY"), English for all others.
static func device_language(locale: String) -> String:
	return "tr" if locale.to_lower().replace("-", "_").get_slice("_", 0) == "tr" else "en"


## Signs are built to fit their boards in Turkish. In another language they never get wider than that.
static func fit_signs(world: Node) -> void:
	var font := ThemeDB.fallback_font
	for board: Label3D in world.find_children("*", "Label3D", true, false):
		if not EN.has(board.text):
			continue
		if not board.has_meta(&"built_size"):
			board.set_meta(&"built_size", board.pixel_size)
		var built := font.get_string_size(board.text, HORIZONTAL_ALIGNMENT_LEFT, -1, board.font_size).x
		var now := font.get_string_size(board.atr(board.text), HORIZONTAL_ALIGNMENT_LEFT, -1, board.font_size).x
		board.pixel_size = float(board.get_meta(&"built_size")) * minf(1.0, built / maxf(now, 1.0))
