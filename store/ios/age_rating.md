# Yaş derecelendirmesi ve gizlilik yanıtları

App Store Connect'teki sorular zamanla değişir. Aşağıdakiler oyunun bugünkü içeriğine göre önerilerdir; son yanıtı hesap sahibi verir.

## Yaş derecelendirmesi (Age Rating)

| Bölüm | Soru | Öneri |
|---|---|---|
| In-App Controls | Parental controls, age assurance | No |
| Capabilities | Unrestricted web access, user-generated content, social media, messaging and chat | No |
| Capabilities | **Advertising** | **Yes** (AdMob eklenince) |
| Mature Themes | Profanity or crude humor, horror or fear themes, alcohol, tobacco or drug use | None |
| Medical or Wellness | Medical or treatment information, health topics | None / No |
| Sexuality or Nudity | Hepsi | None |
| Violence | **Cartoon or fantasy violence** | **Infrequent** (aşağıya bakın) |
| Violence | Realistic violence, prolonged graphic violence, guns or other weapons | None |
| Chance-Based Activities | Gambling, simulated gambling, contests, loot boxes | None / No |

**Çizgi film şiddeti neden "Infrequent":** Oyuncu sevimli düşmanların üstünden seker, onlara çarpar ya da yuvarlanır; düşman kaybolur. Kan, yara, silah ve ölüm görüntüsü yoktur. Oyuncu canı bitince son kontrol noktasına döner.
Apple'ın tablosuna göre "Infrequent" 9+, "Frequent" 13+ verir. Düşmanlara her bölümde rastlandığı için Apple "Frequent" isteyebilir; bu durumda derece 13+ olur. "None" seçmek 4+ verir ama incelemede yanlış bulunabilir.

**Made for Kids / Kids Category:** Seçmeyin (önerilen kategori Family). Kids kategorisinin ek kuralları vardır ve bir kez seçilince sonraki sürümlerde de geçerli kalır.

## Uygulama gizliliği (App Privacy)

- **Karar (28 Aralık 2026): oyun ücretsiz, gelir Google AdMob reklamından.** Reklam kütüphanesi eklenince "veri toplanıyor mu" yanıtı **Yes** olur. Hangi veri türlerinin seçileceği, eklenen sürümün gizlilik bildirimine ve AdMob ayarlarına göre doldurulur.
- İzleme (tracking) yanıtı, reklamların kişiselleştirilip kişiselleştirilmeyeceğine bağlıdır. Reklam eklenmeden kesin yanıt verilmez.
- Aşağıdaki maddeler oyunun reklam dışındaki kısmını anlatır.
- Dayanak: Kayıt dosyası yalnız cihazda durur. İnternet yalnız "Birlikte" odalarında kullanılır. O sırada oda sunucusuna hazır listeden seçilen ad, hayvan, kıyafet ve oyundaki konum gider; bunlar yalnız oda açıkken bellekte tutulur, dosyaya ya da günlüğe yazılmaz. IP adresi yalnız bağlantı ve bağlantı sınırı için kullanılır, saklanmaz.
- Odalarda serbest yazı, ses ya da fotoğraf gönderilmez; bu yüzden "messaging and chat" ve "user-generated content" yanıtı No kalır.
- Yine de bir **gizlilik politikası adresi** gerekir. Kısa bir sayfa yeter: (reklam kütüphanesinin topladıkları ayrıca yazılmalıdır) "Oyun ilerlemesi yalnız cihazınızda saklanır. Birlikte oynarken hazır ad, hayvan, kıyafet ve oyundaki konum anlık olarak oda sunucusundan geçer ve saklanmaz."

## Şifreleme (Export Compliance)

Oyun yalnız oda sunucusuna bağlanırken standart TLS (`wss://`) kullanır; kendi geliştirdiği bir şifreleme yoktur. TLS'i işletim sistemi değil, Godot'nun içindeki açık kaynak kütüphane (mbedTLS) yapar.
Yüklenen paketlerde Apple'da görünen yanıt "muaf olmayan şifreleme: hayır" (build 9 ve 10'da görüldü); bu yüzden her yüklemede soru sorulmaz. Odalar açıldığı için hesap sahibi mağazaya göndermeden önce bu yanıtı Apple'ın güncel sorularıyla bir kez doğrulamalıdır.
