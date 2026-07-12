# Next Session Status

Tarih: 19.03.2026
Calisma dizini: `D:\bot\chessanti`

## Son durum

- GitHub `main` branch guncel.
- Eski `codex/offline-flutter-mvp` remote branch silindi.
- Yerel olarak commit edilmemesi gereken dosyalar:
  - `NEXT_SESSION_STATUS.md`
  - `engine_path.txt`

## Son push edilen commitler

- `6d1e5a4` `Add training data workspace templates`
- `efdc030` `auto-advance-solved-puzzles`

Not:
- Bu oturumda `training_data` indexer'i ekleme isi baslatildi ama henuz tamamlanmadi.
- Son kullanici istegi: sonraki oturumda bunlari hatirlamak icin bu dosyaya yazmak.

## Yapilanlar

### Training data yapisi

Asagidaki klasorler olusturuldu:

- `training_data/`
- `training_data/annotated_games/`
- `training_data/openings/`
- `training_data/middlegame/`
- `training_data/endgames/`
- `training_data/tactics/`
- `training_data/coaching_style/`
- `training_data/player_profile/`
- `training_data/reports/`

Eklenen rehber dosyalari:

- `training_data/README.md`
- `training_data/coaching_style/feedback_style.md`
- `training_data/player_profile/ozkan_profile.md`
- ilgili alt klasor `README.md` dosyalari

### Puzzle tarafinda son tamamlanan ozellikler

- GM puzzle dogru hamle dogrulamasi iyilestirildi.
- Tasma hamlelerinde tıklama ve surukle-birak akisi duzeltildi.
- Dogru hamle geri bildirimi daha gorunur hale getirildi.
- Fazla tekrar eden mesajlar azaltildi.
- Dogru cozumden sonra otomatik olarak sonraki puzzle'a gecis eklendi.
- `Sonraki puzzle` dugmesi eklendi.
- GM Puzzle sekmesi ekran degistirip geri donunce korunacak sekilde hatirlanmaya baslandi.
- Puzzle puani profile eklendi ve Profil sayfasinda gosterilmeye baslandi.

## Henuz tamamlanmayan / sonraki oturumda devam edilecek is

### 1. Training data indexer

Amac:
- `training_data` klasorlerini taramak
- hangi klasorde kac dosya oldugunu bulmak
- hangi formatlarin geldigini gostermek
- bunu Profil sayfasinda veya uygun bir yerde gostermek

Bu turda baslatilan ama tamamlanmayan dosyalar:

- `lib/domain/services/training_data_index_service.dart` olusturulacak / tamamlanacak
- `lib/application/providers.dart` icine provider eklenecek
- `lib/domain/models/analysis_models.dart` icine gerekirse snapshot modelleri eklenecek
- `lib/ui/pages/desktop_shell_page.dart` icinde Profil sayfasina ozet karti eklenecek

Son durumda bu is icin dusunulen yapi:

- `TrainingDataBucketSummary`
- `TrainingDataIndexSnapshot`
- `TrainingDataIndexService.buildSnapshot()`

Beklenen davranis:
- `training_data` klasorundeki dosyalari say
- `README.md` dosyalarini icerik sayisina katma
- dosya uzantilarini ozetle (`.pdf`, `.pgn`, `.md`, `.txt`, `.json`, `.csv`)
- Profil sayfasinda “Egitim veri kutuphanesi” kutusu goster

### 2. Profil ekraninda gosterilecek bilgiler

Planlanan ek kart:

- Baslik: `Egitim veri kutuphanesi`
- Toplam kaynak sayisi
- Kok yol: `training_data`
- Her klasor icin:
  - klasor etiketi
  - dosya sayisi
  - format ozeti

## Sonraki oturumda ilk yapilacaklar

1. `git status --short` ile mevcut yerel durumu kontrol et.
2. `lib/domain/services/training_data_index_service.dart` dosyasini olustur veya tamamla.
3. `providers.dart` icine training data provider ekle.
4. `desktop_shell_page.dart` icinde Profil ekranina `Egitim veri kutuphanesi` kartini bagla.
5. `flutter analyze`
6. `flutter build windows --release`
7. `build\\windows\\x64\\runner\\Release\\chesscoach.exe` -> `chesscoach.exe`
8. `build\\windows\\x64\\runner\\Release\\data\\app.so` -> `data\\app.so`
9. commit + `git push origin main`

## Hatirlatma

Kullanici, her degisiklikten sonra su adimlarin ayni turda tamamlanmasini istiyor:

- `flutter analyze`
- `flutter build windows --release`
- runtime senkronu (`chesscoach.exe`, `data/app.so`)
- commit
- `git push origin main`
- uygulamayi yeniden ac
