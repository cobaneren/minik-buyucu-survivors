# Mühür Çırağı (v2.0.0 — Godot 4.8)

Güneşli bir seramik avlusunda tebeşir asayla yürüyüp kendi çizgini kesiştirerek mürekkep sürülerini mühürlediğin, tek parmakla oynanan **3D aksiyon-roguelite** oyunu.

## Telefonda Hemen Oyna / İndir
- **Mobil Tarayıcıda Oyna (GitHub Pages):** https://cobaneren.github.io/minik-buyucu-survivors/
- **Android APK Doğrudan İndir (`v2.0.0`, arm64-v8a + armeabi-v7a):** https://github.com/cobaneren/minik-buyucu-survivors/raw/releases/MinikBuyucuSurvivors.apk
- **Obtainium ile Otomatik Güncelleme:** Obtainium → **Add App** kısmına doğrudan APK bağlantısını yapıştırın:
  `https://github.com/cobaneren/minik-buyucu-survivors/raw/releases/MinikBuyucuSurvivors.apk`

---

## Temel Tasarım & Oynanış
- **Ana Mekanik — Tebeşir Mührü (Chalk-Loop Sealing):** Yürürken asanın ucundaki tebeşir taş zemine iz bırakır. Çizgini kendi üzerine kapatıp kesiştirdiğin anda geometrik mühür kapanır; halka içindeki tüm yaratıklar çoklu-kombo hasarıyla ezilir (`45ms` hitstop + gong + taş parçaları) ve içerideki XP boncukları vakumlanır.
- **Güneşli Seramik & Parşömen Görsel Dili:** Yapay neon/bloom parlama efektleri ve emoji ikonlar olmadan; sıcak traverten taş avlu, vermilyon pelerinli çırak, kömür-mürekkep yaratıklar, porselen maskeler ve linol baskı parşömen arayüz.
- **6 El İşçiliği Mühür Damgası (Sıfır Dolgu İçerik):**
  1. **Kor Tebeşiri:** Yanan/yavaşlatan tebeşir izi, korlaşan mühür zemini ve merkez fırın sütunu.
  2. **Yankı Mührü:** Gecikmeli ikinci mühür darbesi, taş dikenleri ve merkeze vakumlama.
  3. **Usta Tebeşiri:** Uzun tebeşir menzili, yüksek yürüme hızı ve mühür sonrası depar.
  4. **Pirinç Sarkaç:** Yaratıkları çember içine güden ağır savurma gülleleri.
  5. **Kil Bilyesi:** Geri iten, delip geçen ve şarapnele ayrılan ritmik asa atışı.
  6. **Sırlı Zırh:** Kırılınca şok dalgası saçan yenilenebilir porselen kalkan.
- **Dikey + Yatay (`Sensor`) Tam Ekran Uyum:** Telefonu dikey veya yatay çevirdiğinde kamera açısı ve parşömen kart dizilimi otomatik ölçeklenir.
- **Akustik Prosedürel Ses:** Marimba pentatonik XP dizisi, tebeşir sürtünmesi, taiko + bronz çan mühür sesi ve kalimba döngüsü.
