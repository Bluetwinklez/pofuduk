# Yaş derecelendirmesi ve gizlilik yanıtları

App Store Connect'teki sorular zamanla değişir. Aşağıdakiler oyunun bugünkü içeriğine göre önerilerdir; son yanıtı hesap sahibi verir.

## Yaş derecelendirmesi (Age Rating)

| Bölüm | Soru | Öneri |
|---|---|---|
| In-App Controls | Parental controls, age assurance | No |
| Capabilities | Unrestricted web access, user-generated content, social media, messaging and chat | No |
| Capabilities | **Advertising** | **Yes** (reklamlı sürümde; `ads=off` ise No) |
| Mature Themes | Profanity or crude humor, horror or fear themes, alcohol, tobacco or drug use | None |
| Medical or Wellness | Medical or treatment information, health topics | None / No |
| Sexuality or Nudity | Hepsi | None |
| Violence | **Cartoon or fantasy violence** | **Frequent** (aşağıya bakın) |
| Violence | Realistic violence, prolonged graphic violence, guns or other weapons | None |
| Chance-Based Activities | Gambling, simulated gambling, contests, loot boxes | None / No |

**Çizgi film şiddeti neden "Frequent":** Kan, yara, silah ve ölüm görüntüsü yoktur; düşmana çarpılınca kaybolur. Ama her bölümde düşman var ve Apple'ın tanımı "kullanıcı düzenli olarak karşılaşır" diyor. Apple'ın tablosuna göre bu yanıt 13+ verir ("Infrequent" 9+).

**Made for Kids / Kids Category:** Seçmeyin (önerilen kategori Family). Kids kategorisinin ek kuralları vardır ve bir kez seçilince sonraki sürümlerde de geçerli kalır.

## Uygulama gizliliği (App Privacy)

- **Karar (28 Aralık 2026): oyun ücretsiz, gelir Google AdMob reklamından.** Reklam kütüphanesi eklenince "veri toplanıyor mu" yanıtı **Yes** olur. Hangi veri türlerinin seçileceği, eklenen sürümün gizlilik bildirimine ve AdMob ayarlarına göre doldurulur.
- İzleme (tracking) yanıtı: **No**. İzleme izni sorulmaz, reklam kimliği okunmaz, bütün istekler çocuklara yönelik olarak işaretlenir ve reklamlar kişiselleştirilmez.
- Reklamlı sürüm için önerilen yanıtlar (Google'ın iOS veri açıklamasına göre; gönderme günü bir kez daha karşılaştırılır):

| Veri türü | Toplanıyor | Amaç | Kişiye bağlı | İzleme |
|---|---|---|---|---|
| Coarse Location (IP adresinden) | Yes | Third-Party Advertising, Analytics | No | No |
| Device ID (uygulamaya özel kimlikler) | Yes | Third-Party Advertising, Analytics | No | No |
| Product Interaction | Yes | Third-Party Advertising, Analytics | No | No |
| Advertising Data | Yes | Third-Party Advertising, Analytics | No | No |
| Crash Data, Performance Data, Other Diagnostic Data | Yes | Third-Party Advertising, Analytics | No | No |
| Diğer her şey | No | | | |

- Açık nokta: Google performans verisi için "user-associated" der. Oyunda hesap olmadığı için "kişiye bağlı değil" bizim yorumumuzdur; hesap sahibi onaylar.
- Reklamsız (`ads=off`) sürümde bu tablo geçerli değildir.
- Aşağıdaki maddeler oyunun reklam dışındaki kısmını anlatır.
- Dayanak: Kayıt dosyası yalnız cihazda durur. İnternet yalnız "Birlikte" odalarında kullanılır. O sırada oda sunucusuna hazır listeden seçilen ad, hayvan, kıyafet ve oyundaki konum gider; bunlar yalnız oda açıkken bellekte tutulur, dosyaya ya da günlüğe yazılmaz. IP adresi yalnız bağlantı ve bağlantı sınırı için kullanılır, saklanmaz.
- Odalarda serbest yazı, ses ya da fotoğraf gönderilmez; bu yüzden "messaging and chat" ve "user-generated content" yanıtı No kalır.
- Yine de bir **gizlilik politikası adresi** gerekir. Kısa bir sayfa yeter: (reklam kütüphanesinin topladıkları ayrıca yazılmalıdır) "Oyun ilerlemesi yalnız cihazınızda saklanır. Birlikte oynarken hazır ad, hayvan, kıyafet ve oyundaki konum anlık olarak oda sunucusundan geçer ve saklanmaz."

## Şifreleme (Export Compliance)

Oyun yalnız oda sunucusuna bağlanırken standart TLS (`wss://`) kullanır; kendi geliştirdiği bir şifreleme yoktur. TLS'i işletim sistemi değil, Godot'nun içindeki açık kaynak kütüphane (mbedTLS) yapar.
Yüklenen paketlerde Apple'da görünen yanıt "muaf olmayan şifreleme: hayır" (build 9 ve 10'da görüldü); bu yüzden her yüklemede soru sorulmaz. Odalar açıldığı için hesap sahibi mağazaya göndermeden önce bu yanıtı Apple'ın güncel sorularıyla bir kez doğrulamalıdır.
