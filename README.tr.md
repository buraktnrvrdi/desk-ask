# Desk Ask · macOS MVP

Çalıştığın pencerenin üzerinde küçük bir soru düğmesi açar. Claude, Codex veya Gemini ile aynı ekranda konuş. Bu sürümde karakterin yerini sürüklenebilir bir soru işareti tutar.

[English README](README.md)

![Terminal hatasını seçme, hızlı soru sorma ve önerilen komutu kopyalama akışı](docs/demo.gif)

## Terminal’den kurulum

macOS 13+, Xcode Command Line Tools ve oturum açılmış bir Codex, Claude Code veya Gemini CLI gerekir. Derleme araçları eksikse önce `xcode-select --install` çalıştır.

```sh
git clone https://github.com/buraktnrvrdi/desk-ask.git
cd desk-ask
sh install.sh
~/.local/bin/desk-ask
```

Kurucu uygulamayı Mac’inde derleyip `~/Applications` klasörüne yerleştirir. `~/.local/bin` PATH’teyse `desk-ask` komutu yeterli. Yeniden kurmadan önce Desk Ask’ı kapat. Güncellemeden sonra macOS Erişilebilirlik iznini yeniden isteyebilir.

## İlk kullanım

İlk açılışta kurulum ekranı hangi CLI araçlarının bulunduğunu ve Erişilebilirlik izninin durumunu gösterir. Seçtiğin CLI’a Terminal’den giriş yap. **Örnek soru dene** bir soru taslağı hazırlar. Göndermek için **Gönder** düğmesine bas. Dişli menüsünden Türkçe ve İngilizce arasında geçebilir veya kurulum ekranını tekrar açabilirsin.

1. Terminal’den `~/.local/bin/desk-ask` ile uygulamayı aç.
2. Bir metin seçip **Option + Shift + Space** tuşlarına bas. Yüzen **?** düğmesine tıklayarak da paneli açabilirsin. Düğmeyi sürüklediğinde yeni konumu kaydedilir.
3. Seçimi almak için menü çubuğundaki konuşma balonundan **Seçili metin izni…** öğesini kullan. Sistem Ayarları → Gizlilik ve Güvenlik → Erişilebilirlik altında Desk Ask'a izin ver. Seçim desteği kaynak uygulamanın erişilebilirlik arayüzüne bağlıdır. İzin olmadan da soru yazabilirsin.
4. Açılır listeden hesabını kullandığın CLI'ı seç, görünen alıntıyı kontrol et, sorunu yaz ve Enter'a bas. **Esc** paneli küçültür. Sağlayıcı başına konuşma uygulama açık kaldığı sürece korunur. **Yeni sohbet** seçili konuşmayı temizler.
5. **Alandan metin al** ile ekrandan bir dikdörtgen seç. Bu işlem macOS Ekran Kaydı izni gerektirebilir. Vision metni cihazda okur, seçilen görüntü geçici dosyadan silinir. Gönder'e basınca alıntı metni soruya eklenir.

Seçili metnin altında iki hızlı soru görünür. Birine tıklayınca alıntı seçili sağlayıcıya gönderilir. Yazdığın taslak korunur. Yanıtlardaki web bağlantılarına tıklayabilir ve kod bloklarını **Kopyala** ile alabilirsin.

## AI bağlantısı

Kullanılacak CLI ayrı kurulmuş ve Terminal üzerinden oturum açılmış olmalıdır. Desk Ask, PATH, ~/.local/bin, Homebrew dizinleri ve ChatGPT içindeki Codex konumunu kontrol eder. CLI çağrıları geçici bir çalışma klasöründen yapılır. Tarife ve kullanım hesabı ilgili sağlayıcıya aittir. Oturumları izleme, arka planda ekran kaydı ve fare hareketi günlüğü yoktur. Uygulama sağlayıcı tercihini ve düğme konumunu kaydeder. Claude ve Gemini metin parçaları geldikçe paneli günceller. Codex bağlantısı soru paneli açıldığında hazırlanır ve sonraki sorularda aynı süreç kullanılır. Metin parçaları panelde hemen gösterilir. Bağlantı kurulamazsa soru eski CLI yoluyla gönderilir. Sağ üstteki Çık düğmesi uygulamayı kapatır. Yanıt için son dört tamamlanan konuşma turunu sınırlandırarak aynı sağlayıcıya iletir.

## Kaynaktan derleme

Mac üzerinde Xcode command line tools ile:

    sh build.sh
    open "build/Desk Ask.app"

Yerel derleme ad hoc imzalanır. Dağıtılan MVP notarize edilmemiştir. Hazır uygulamayı macOS açmazsa kaynak koddan derleyebilirsin.

CLI köprüsü testleri (örnek sağlayıcı süreçleri ile):

    mkdir -p build/cache
    xcrun swiftc -module-cache-path build/cache Provider.swift CodexConnection.swift AnswerContent.swift tests/main.swift -o build/provider-tests
    ./build/provider-tests
