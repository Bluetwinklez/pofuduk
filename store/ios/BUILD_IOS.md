# Pawhop'u App Store'a gönderme

İki yol var. **A yolu** Mac gerektirmez (GitHub'ın macOS makinesi). **B yolu** kendi Mac'inizde Xcode ile.

## 0. Önce gerekenler

- **Apple Developer Program üyeliği (ücretli, yıllık).** Şunlar için gerekir: Team ID, App Store sertifikası, App Store Connect, TestFlight, mağazada yayın. Üyelik olmadan yalnız A yolundaki `check` çalışır. Kendi Mac'inizde ücretsiz Apple hesabıyla kendi telefonunuza kısa süreli kurulum da mümkündür.
- **Paket kimliği (bundle id):** developer.apple.com > Certificates, Identifiers & Profiles > Identifiers > + > App IDs > App. "Explicit" seçin, örneğin `com.sizinadiniz.pofuduk`. Ek yetenek (capability) işaretlemeyin. Yayından sonra değişmez.
- **Uygulama kaydı:** App Store Connect > Apps > + > New App: iOS, ad "Pawhop", birincil dil Türkçe, yukarıdaki paket kimliği, SKU serbest (örneğin `pofuduk-1`). Ad başkasındaysa yeni bir ad gerekir.
- Sözleşmeler: App Store Connect > Business bölümünde bekleyen sözleşme varsa onaylayın. AB'de yayın için satıcı (trader) durumu da orada sorulur.

### İki yer tutucu

`export_presets.cfg` dosyasının `[preset.1.options]` bölümünde:

| Satır | Şimdi | Olacak |
|---|---|---|
| `application/bundle_identifier` | `com.CHANGEME.pofuduk` | kendi paket kimliğiniz |
| `application/app_store_team_id` | `CHANGEME123` | 10 karakterlik Team ID (developer.apple.com > Membership details) |

A yolunda bunları dosyaya yazmanız gerekmez: paket kimliği çalıştırırken sorulur, Team ID gizli değerlerden alınır.

## A. Mac olmadan: GitHub Actions

Dosya: `store/ios/ios-build.yml`. Depoda `.github/workflows/ios-build.yml` adına kopyalanır ve varsayılan dala (default branch) işlenir; "Run workflow" düğmesi ancak o zaman görünür.

### A1. Deneme (`check`, gizli değer gerekmez)

GitHub > Actions > iOS > Run workflow > mode `check`. Yaptıkları: Godot 4.7.2'yi resmi sürüm sayfasından indirir ve SHA-512 ile doğrular, Xcode projesini yazar, gerçek cihaz için imzasız derler, sonra oyunu iPhone simülatöründe açıp üç ekran görüntüsü alır. Sonuçlar sayfanın altındaki Artifacts bölümünde: `logs-check-…` (günlükler, simülatör resimleri) ve `build-check-…`. İmzasız derleme telefona kurulamaz.

"Start it in the simulator" adımı başarısız olsa da iş yeşil biter; resimlere mutlaka bakın.

### A2. Yayın (`release`)

Depoda Settings > Secrets and variables > Actions > New repository secret ile dört gizli değer:

| Ad | Nereden |
|---|---|
| `APPLE_TEAM_ID` | developer.apple.com > Account > Membership details > Team ID |
| `ASC_KEY_ID` | App Store Connect > Users and Access > Integrations > App Store Connect API > Team Keys: anahtarın Key ID sütunu |
| `ASC_ISSUER_ID` | Aynı sayfanın üstündeki Issuer ID |
| `ASC_KEY_P8` | Aynı sayfada + ile yeni **Team Key**, erişim **Admin**. `.p8` dosyası yalnız bir kez indirilir; dosyanın tamamını (BEGIN ve END satırlarıyla) yapıştırın |

Admin yetkisi, dağıtım sertifikasını Apple'ın bulutta oluşturması (cloud signing) için gerekir; daha düşük yetkide "Cloud signing permission error" alındığı bildiriliyor. Bu anahtar hesabın tamamına erişir: başka yere koymayın, sohbete yapıştırmayın, işiniz bitince aynı sayfadan iptal edebilirsiniz (Revoke). Depoya yazma yetkisi olan herkes bu iş akışını çalıştırabilir; yabancıların kopyaları (fork) gizli değerleri göremez.

Çalıştırma: mode `release`, gerçek paket kimliği, sürüm (1.0.0), derleme numarası (her yüklemede artmalı; boş bırakılırsa çalıştırma numarası). İş akışı uygulamayı App Store için imzalar, `.ipa` üretir ve aynı derlemeyi App Store Connect'e yükler. Depo özelse `.ipa` ve günlükler Artifacts'a da konur; açık depoda konmaz, çünkü herkes indirebilir ve içlerinde Apple hesabının adı ile Team ID bulunabilir. Birkaç dakika ile bir saat içinde TestFlight sekmesinde görünür.

İmza hatası alırsanız: önce anahtarın Admin olduğuna, paket kimliğinin kayıtlı olduğuna ve App Store Connect'te uygulama kaydının açıldığına bakın.

**Dakika kullanımı:** Açık (public) depolarda standart makineler ücretsizdir. Özel depolarda macOS dakikaları Linux'tan yaklaşık on kat pahalıdır. Güncel ücret ve kotanız: GitHub > Settings > Billing. Bu yüzden iş akışı yalnız elle başlar, en çok 45 dakika sürer ve Godot'u önbellekte tutar. Simülatör kutusunu kapatmak süreyi kısaltır.

## B. Kendi Mac'inizde

1. **Kurun:** App Store'dan Xcode (yüklemeler için Xcode 26 / iOS 26 SDK ya da yenisi şart) ve ilk açılışta iOS bileşeni. godotengine.org'dan Godot **4.7.2** (standart sürüm) ve Editor > Manage Export Templates ile aynı sürümün şablonları.
2. Proje klasörünü Mac'e kopyalayın, yukarıdaki iki yer tutucuyu doldurun.
3. Terminal'de proje klasöründe:
   ```
   /Applications/Godot.app/Contents/MacOS/Godot --headless --path . --import
   mkdir -p build/ios
   /Applications/Godot.app/Contents/MacOS/Godot --headless --path . --export-release "iOS" build/ios/Pofuduk.xcodeproj
   python3 ios/clean_project.py
   ```
   Son komut "NOT READY" yazarsa bir yer tutucu kalmıştır. `build/ios` her dışa aktarımda silinip yeniden yazılır; Xcode'da yaptığınız değişiklikler kaybolur.
4. `build/ios/Pofuduk.xcodeproj` dosyasını Xcode'da açın. Soldan Pofuduk projesi > TARGETS > Pofuduk > **Signing & Capabilities**: "Automatically manage signing" işaretli, Team sizin ekibiniz.
   Xcode "conflicting provisioning settings" derse: Build Settings > Code Signing Identity > Release değerini **Apple Development** yapın. Yükleme sırasında dağıtım imzasını Xcode kendisi koyar.
5. **Önce kendi iPhone'unuzda deneyin:** telefonu bağlayın, telefonda Ayarlar > Gizlilik ve Güvenlik > Geliştirici Modu açık, Xcode'da telefonu seçip Run.
6. Hedef olarak **Any iOS Device (arm64)** seçin, Product > **Archive**.
7. Organizer penceresinde **Distribute App > App Store Connect > Upload**. Diğer yol: Distribute App > Custom > App Store Connect > Export ile `.ipa` alın, App Store'daki **Transporter** uygulamasına sürükleyip Deliver deyin.
8. Yeni yükleme için `application/version` değerini artırın (1, 2, 3…), yeni sürüm için `application/short_version` değerini.

## TestFlight

App Store Connect > uygulama > TestFlight. Derleme "Processing" bitince Internal Testing grubuna kendinizi ekleyin, iPhone'a TestFlight uygulamasını kurun. İç testte Apple incelemesi yoktur. Dış test (link ile) kısa bir inceleme ister.

Telefonda bakılacaklar: ses, dokunmatik düğmeler çentik ve ana ekran çizgisinden uzak mı (telefonu iki yöne de çevirin), akıcılık ve ısınma, uygulamadan çıkıp dönünce duraklama ve ses, uygulamayı kapatıp açınca kaydın durması, oyun kolu (varsa), iPad.

## App Store Connect alanları

- Metinler: `store/ios/listing.md`. Yaş ve gizlilik yanıtları: `store/ios/age_rating.md`.
- Ekran görüntüleri: `store/ios/screens/iphone_6_9` (2868 x 1320) iPhone 6.9" bölümüne, `store/ios/screens/ipad_13` (2752 x 2064) iPad 13" bölümüne. Bunlar bilgisayarda çekildi; telefondan çekilenlerle değiştirmek daha iyidir.
- Destek ve gizlilik sayfaları `pofuduk-support` deposundadır; adresleri `listing.md` içinde. Reklam eklenen sürümden önce gizlilik sayfası güncellenmelidir.
- Fiyat ve ülkeler, telif satırı, inceleme için iletişim bilgisi. "Sign-in required": hayır.
- İnceleme notu önerisi: "The levels work offline; only the optional Play together rooms need the internet (join by code, up to 4 players, no chat). There is no account and there are no purchases. It follows the device language (English or Turkish). Tap Play to start."
- Build bölümünden derlemeyi seçin > Add for Review > Submit.

## Açık riskler

- **Oyun hiçbir gerçek iPhone ya da iPad'de çalıştırılmadı.** Xcode derlemesi de bu bilgisayarda yapılamadı; ilk kanıt A1 denemesidir.
- **Ses hiç kulakla dinlenmedi.**
- **Görsellerin lisansı:** Zemin dokuları ve konsept resimler (simge de konsept resimden kesildi) bir görsel üretim hizmetinin ücretsiz planıyla üretildi. Ticari kullanım koşullarını yayından önce siz kontrol etmelisiniz; izin yoksa bu dosyalar değişmeli.
- **Mikrofon izni metni:** Oyun mikrofon kullanmaz ve izin istemez, ama Godot'nun kitaplığında mikrofon çağrısı geçer. Apple metni eksik bulursa derlemeyi geri çevirdiği (ITMS-90683) için "Pofuduk mikrofonu kullanmaz." metni konuldu. Kamera ve fotoğraf metinleri boş yazıldığından `clean_project.py` bunları siler.
- **OpenGL ES:** Oyun Apple'ın eski saydığı ama hâlâ sunduğu OpenGL ES 3 ile çizer. Bugün yayına engel değildir; ileride bir iOS sürümü kaldırırsa Godot'nun Metal çizicisine geçmek gerekir.
- **iPad:** Oyun tam ekran ve yalnız yatay ister (`UIRequiresFullScreen`). Yeni iPadOS sürümlerinde pencere kipinde nasıl davrandığı denenmedi.
- **Xcode 26'da kalın.** Godot 4.7.2'nin yazdığı Info.plist'te sahne tanımı (`UIApplicationSceneManifest`) var, ama iOS 27 SDK'nın UIScene zorunluluğuyla çalıştığı doğrulanmadı. İş akışı makinedeki en yeni Xcode 26'yı kendisi seçer.
- **İlk açılış:** Gölgelendiriciler ilk açılışta derlenir. Bir forum yazısında başka bir oyunun "açılışta yanıt vermiyor" diye geri çevrildiği anlatılıyor (doğrulanmadı). Eski bir iPhone'da ilk açılış süresine bakın.
- Bulutta imzalama (`release`) hiç çalıştırılmadı; ancak Apple hesabı ve gizli değerlerle sınanabilir.

## Reklamlar (AdMob)

Eklenti depoda durmaz ve bu bilgisayarda açılmaz; iş akışı onu yalnız Mac'te, sabit sürüm ve SHA-256 ile ekler.

| `ads` | `store_build` | Ne zaman |
|---|---|---|
| `off` | true / false | Reklamsız sürüm; reklam kütüphanesi pakete girmez |
| `test` | false | Deneme ve TestFlight; Google'ın deneme reklamı, ekranda "TEST AD" yazar. Mağazaya gönderilmez |
| `live` | true | Mağaza sürümü; gerçek kimlikler ister |

- Gizli değerler: `ADMOB_APP_ID` (`~` işaretli) ve `ADMOB_INTERSTITIAL_ID` (`/` işaretli). Yalnız `live` için gerekir.
- Değişken: `PRIVACY_URL`, gizlilik sayfasının adresi. `release` onsuz başlamaz.
- Reklamlı sürüm çıkmadan önce gizlilik sayfası reklamları anlatacak şekilde güncellenir.
- Canlı reklama ekipten kimse dokunmaz; AdMob hesabı kapanabilir.
- Kurallar `scripts/ads.gd` başındaki sabitlerdedir: ilk oturumda reklam yok, iki bölümde bir, en az 3 dakika arayla, oturumda 4, günde 8. Odalarda, cesur modda ve "Tekrar oyna"da reklam yok.
