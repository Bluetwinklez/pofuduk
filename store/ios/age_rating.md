# Yaş derecelendirmesi ve gizlilik yanıtları

App Store Connect'teki sorular zamanla değişir. Aşağıdakiler oyunun bugünkü içeriğine göre önerilerdir; son yanıtı hesap sahibi verir.

## Yaş derecelendirmesi (Age Rating)

| Bölüm | Soru | Öneri |
|---|---|---|
| In-App Controls | Parental controls, age assurance | No |
| Capabilities | Unrestricted web access, user-generated content, social media, messaging and chat, advertising | No |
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

- "Do you or your third-party partners collect data from this app?": **No** -> mağazada "Data Not Collected" görünür.
- İzleme (tracking): yok. Üçüncü taraf reklam ya da ölçüm kütüphanesi yok.
- Dayanak: `scripts/` içinde HTTPRequest, HTTPClient, WebSocket, StreamPeer, JavaScriptBridge ve OS.shell_open aramaları sonuç vermedi. Kayıt dosyası yalnız cihazda, uygulamanın kendi klasöründe durur.
- Yine de bir **gizlilik politikası adresi** gerekir. Kısa bir sayfa yeter: "Pofuduk kişisel veri toplamaz, göndermez, paylaşmaz. Oyun ilerlemesi yalnız cihazınızda saklanır."

## Şifreleme (Export Compliance)

Oyun şifreleme kullanmaz. Info.plist içinde `ITSAppUsesNonExemptEncryption = false` yazılıdır; bu yüzden her yüklemede soru sorulmaz.
