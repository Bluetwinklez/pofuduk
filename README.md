# Pawhop

Pawhop is an original 3D platformer for phones, made in Godot 4.7.2. The player runs, jumps and rolls across floating islands, frees caged friends, collects coins and reaches the goal of each level.

## Türkçe

### Oyun hakkında

- Altı seçilebilir hayvan: Civciv, Kedi, Tavşan, Kurbağa, Tilki ve Penguen. Hepsi aynı şekilde oynanır, yalnızca görünüşleri farklıdır. Kurbağa, Tilki ve Penguen gizli hazine bularak açılır.
- Pawhop Köyü: bölümler arasındaki merkez. Şapka ve aksesuar dükkânı, hayvan seçimi ve bölüm kapıları buradadır.
- Altı bölüm: Çayır Adaları, Kar Tepeleri, Mantar Ormanı, Kum Harabeleri, Bulut Şatosu ve Fener Vadisi (fenere vurunca basılacak taşlar değişir).
- Hayalet yarışı: en iyi koşunuz sonraki denemede yarı saydam bir hayvan olarak yanınızda koşar; Ayarlar > Rahatlık içinden kapatılabilir.
- Toplanan paralar cüzdana eklenir ve şapka (Şapkasız dahil 19 seçenek) ile aksesuar (6 seçenek) almak için harcanır.
- Her bölümde üç gizli hazine ve üç yıldız vardır: bölümü bitirmek, bütün arkadaşları kurtarmak ve gümüş süreyi geçmek.
- Süreye göre altın, gümüş ve bronz madalya verilir.
- Reklam, uygulama içi satın alma ve ağ bağlantısı yoktur. Oyun çevrimdışı çalışır.

### Kontroller

Dokunmatik ekran (telefon, yatay):

- Sol yarıda parmağınızı bastırıp kaydırın: hareket.
- Sağ alttaki üç düğme: "Zıpla" (basılı tutarsanız daha yükseğe), "Vur" ve "Yuvarlan".
- Sağ yarının geri kalanında sürükleyin: kamera döner.
- Ayarlarda sol el düzeni, düğme boyutu ve netliği, sabit kumanda kolu ve ters kamera seçilebilir.
- "Rahatlık" sekmesinde oyun hızı ve "Hareketi azalt" vardır. Oyun Türkçe ve İngilizcedir.

Klavye: hareket W A S D veya yön tuşları; zıplama Boşluk; vurma J veya Enter; yuvarlanma K veya Shift; duraklatma Esc veya P. Oyun kumandasını da destekler.

### Nasıl çalıştırılır

- Geliştirme: bu klasörü Godot 4.7.2 ile açın (`project.godot`) ve çalıştırın. Ana sahne `main.tscn`dir.
- Tarayıcı sürümü: Godot'ta "Web" dışa aktarma ayarıyla `build/web/index.html` üretin, sonra bu klasörden `python pack.py <çıktı klasörü>` çalıştırın. Motor sıkıştırılır ve sayfa telefon tarayıcısına göre hazırlanır.

### Testler

- Testler `tests/` klasöründeki başsız (headless) Godot sahneleridir.
- Hepsini çalıştırmak için: `bash tests/all_tests.sh`. Özet `build/all_tests.log` dosyasına yazılır.
- Godot `tools_g.sh` üzerinden çalıştırılır. Bu dosyadaki Godot yolu (`G=`) bu bilgisayara özeldir ve başka bir makinede düzeltilmelidir.

### Klasör yapısı

- `scripts/`: oyun durumu (`game.gd`), ana sahne, oyuncu, kamera, arayüz, dokunmatik kontroller, ses ve yardımcılar.
- `scripts/levels/`: her bölümün betiği, bölüm parçalarını kuran `parts_*.gd` dosyaları ve köy.
- `scripts/things/`: toplanabilir ve etkileşimli nesneler.
- `shaders/`: gölgelendiriciler.
- `models/`: oyunun `.glb` modelleri.
- `art/`: modellerin Sculta kaynakları (`.sculta`).
- `textures/`: dokular; zemin ve gökyüzü dokuları `art/v2/` içindeki betiklerle üretilir.
- `tests/`: test sahneleri.
- `build/`: çıktılar ve günlükler, yayımlanmaz.
- `ios/`, `store/ios/`: iOS derleme betikleri, simgeler ve mağaza materyalleri.

### Durum

Geliştirme aşamasında. Henüz gerçek bir telefonda denenmedi. iOS derlemesi hazırlanıyor.

### Telif ve lisans

- Kod: depo sahibi.
- Motor: Godot, MIT lisansı.
- Modeller: Sculta ile yapıldı; kaynaklar `art/` klasöründedir.
- Zemin ve gökyüzü dokuları projenin kendi betikleriyle (yalnız kodla) üretildi.
- Açılış ekranı ve giysi resimleri arasında yapay zekâ görsel araçlarıyla yapılanlar vardır.
- Henüz bir lisans dosyası seçilmedi. Bir lisans eklenene kadar tüm haklar saklıdır.

---

## English

Pawhop is an original 3D platformer for phones, built with Godot 4.7.2. The player runs, jumps and rolls across floating islands, frees caged friends, collects coins and reaches the goal of each level.

### About the game

- Six selectable animals: chick, cat, rabbit, frog, fox and penguin. They play the same way; frog, fox and penguin are unlocked with hidden treasures.
- Pawhop Village is the hub between levels, with a hat and accessory shop and the level gates.
- Six levels: meadow, snow, mushroom forest, desert ruins, cloud castle and lantern valley (hitting a lantern changes which stones are solid).
- Ghost race: your best run comes back as a see-through animal in the next try; it can be turned off in the comfort settings.
- Coins go to a wallet that buys hats (19 choices including none) and accessories (6 choices).
- Each level has three hidden treasures and three stars, and gold, silver and bronze medals by run time.
- No ads, no purchases. The game works offline and makes no network requests.

### Controls

Touch (landscape): floating stick on the left half; round buttons at the bottom right for jump, attack and roll; drag the rest of the right half to turn the camera. Settings offer a left-handed layout, button size and opacity, a fixed stick, inverted camera, game speed and reduced motion. The game is in Turkish and English.

Keyboard: W A S D or arrow keys to move; Space to jump; J or Enter to attack; K or Shift to roll; Esc or P to pause. Gamepads are also supported.

### How to run

- Development: open the folder in Godot 4.7.2 (`project.godot`) and run. The main scene is `main.tscn`.
- Web build: export the Web preset to `build/web/index.html`, then run `python pack.py <output folder>` from the project folder.

### Tests

Headless test scenes are in `tests/`. Run them all with `bash tests/all_tests.sh`; the summary goes to `build/all_tests.log`. `tools_g.sh` contains a machine-specific Godot path (`G=`) that must be adjusted on another computer.

### Folder map

- `scripts/`: game state, main scene, player, camera, HUD, touch controls, sound, helpers.
- `scripts/levels/`: one script per level, `parts_*.gd` builders, the village.
- `scripts/things/`: collectibles and interactive objects.
- `shaders/`, `textures/`, `models/` (`.glb`), `art/` (`.sculta` sources).
- `tests/`: headless test scenes. `build/`: outputs, not shipped.
- `ios/`, `store/ios/`: iOS build helpers, icons and store material.

### Status

In development. Not yet tried on a real phone. The iOS build is in preparation.

### Credits and licences

- Code: by the repository owner.
- Engine: Godot, MIT licence.
- Third-party notices: [THIRD_PARTY.md](THIRD_PARTY.md).
- Models: built with Sculta from the `.sculta` sources in `art/`.
- Ground and sky textures are generated by the project's own scripts (code only).
- Title screen and wearable pictures include images made with AI image tools.
- No licence file has been chosen yet. All rights are reserved until one is added.
