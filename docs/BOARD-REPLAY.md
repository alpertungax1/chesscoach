# Tahta, replay ve veritabanı dayanıklılığı

Bu belge, tahtanın iki yüzeyde nasıl davrandığını ve giriş ekranında görülen
`database is locked` hatasının nasıl giderildiğini kaydeder. Biçim tarafı için
[CHESSBASE-NATIVE-IMPORT.md](CHESSBASE-NATIVE-IMPORT.md), ölçümler için
[chessbase-verification-database2022.json](chessbase-verification-database2022.json)
dosyalarına bakın.

## Tek replay çubuğu

Tahta iki yerde görünür:

- masaüstü kabuğundaki **Çoklu Analiz** çalışma alanı (`desktop_shell_page.dart`),
- ayrı **Detaylı Analiz** sayfası (`analysis_page.dart`).

İkisi de `lib/ui/replay_bar.dart` içindeki `ReplayBar` bileşenini kullanır.
Bileşen controller'ı tanımaz; yalnız şu geri çağrıları alır:

| Geri çağrı | Karşılığı |
| --- | --- |
| `onJumpToPly` | `AnalysisController.jumpToReplayPly` |
| `onStepBackward` | `stepBackward` |
| `onStepForward` | `stepForward` |
| `onToggleReplay` | `toggleReplay` |
| `onCycleSpeed` | `cycleReplaySpeed` |

Bu ayrım, bileşenin sahte bir controller kurmadan widget testinde sınanmasını
sağlar (`test/replay_bar_test.dart`). Düğmeler `ValueKey('replay-*')` taşır:
`replay-slider`, `replay-start`, `replay-back`, `replay-play`, `replay-forward`,
`replay-end`, `replay-speed`.

## Yerleşim kuralı

Tahta paneli replay çubuğunun yüksekliğini **tahmin etmez**. Panel bir `Column`
ve `Expanded` kullanır; tahta `LayoutBuilder` içinde yalnız kalan yüksekliği
ölçer:

```dart
final fittedBoardSize = math.max(
  120.0,
  math.min(availableBoardWidth, boardConstraints.maxHeight),
);
```

Çubuk kendi doğal yüksekliğinde altına yerleşir. Sabit bir `navigatorHeight`
varsayımı, çubuk büyüdüğünde (yazı tipi ölçeği, dar panel) alt satırları ve hız
düğmesini kırpıyordu; kalan alanı ölçmek bu hata sınıfını kaldırır.

## Oynatma davranışı

- Tek sahipli `AnalysisController`: tahta, çubuk ve klavye aynı `replayPly`
  imlecini paylaşır.
- Hızlar `0.5x, 1x, 1.5x, 2x, 3x`; temel aralık 850 ms/hamle
  (`application/state/replay_timing.dart`).
- Kısayollar:

| Tuş | İş |
| --- | --- |
| `Space` | oynat / duraklat |
| `←` / `→` | bir hamle geri / ileri |
| `↑` / `Home` | başa dön |
| `↓` / `End` | sona git |
| `C` | koordinatları göster/gizle |
| `F` | tahtayı çevir |
| `Esc` | oynatmayı durdur |

- Fare tekerleği tahta üzerinde hamle adımlar.
- Varyant düzenlenirken çubuk, ana hat yerine varyant imlecini gösterir ve
  varyantın sonunda `varyant sonu` etiketi çıkar.

## Veritabanı kilidi

### Belirti

Giriş ekranı ham bir SQLite hatası gösteriyordu:

```
SqliteException(5): while executing, database is locked ...
Causing statement: CREATE TABLE IF NOT EXISTS profiles (...)
```

### Kök neden

Aynı anda iki `chesscoach.exe` süreci aynı `chesscoach.sqlite` dosyasını açtı.
SQLite'ın `busy_timeout` değeri `0` olduğu için ikinci bağlantı yazma kilidini
beklemeden `SQLITE_BUSY` aldı. Kilit, veri bozulması değil eşzamanlı erişim
yarışıydı.

### Düzeltmeler

| Katman | Değişiklik |
| --- | --- |
| `AppDatabase` | `PRAGMA busy_timeout = 5000`; kilit 5 sn'ye kadar beklenir |
| `AppDatabase` | `PRAGMA journal_mode = WAL` (en iyi çaba; başarısız olursa önceki mod korunur) |
| `windows/runner/main.cpp` | `Local\ChessCoach.SingleInstance` mutex'i: ikinci başlatma mevcut pencereyi öne getirip çıkar |
| `util/user_facing_error.dart` | Ham SQL yerine kısa, eyleme dönük Türkçe metin |
| `auth_gate_page.dart` / `mobile_auth_gate_page.dart` | Hata metni `describeAuthError` üzerinden |

`describeAuthError` yalnızca tanıdığı durumları eşler (kilit, salt okunur
veritabanı, bozuk dosya, `Bad state:` öneki); tanımadığı hatanın metnini
değiştirmez, yalnızca 300 karakterle sınırlar.

## Doğrulama

```powershell
flutter analyze lib test
flutter test
flutter build windows --release
```

Beklenen gözlemler:

- `flutter analyze lib test` temiz, `flutter test` tüm testler geçer
  (`test/replay_bar_test.dart` ve `test/user_facing_error_test.dart` dahil).
- `chesscoach.exe` iki kez başlatıldığında süreç sayısı `1` kalır.
- `chesscoach.sqlite-wal` ve `chesscoach.sqlite-shm` oluşur.
- Giriş ekranında kilit hatası görünmez.

Not: `PrintWindow`/`CopyFromScreen` bu uygulamada zaman zaman bayat veya
karışık kare döndürebilir; arayüz doğrulamasında yerleşim ölçümü ve Flutter içi
`RenderRepaintBoundary.toImage` çıktısı birlikte kullanılmalıdır.

## Bilinen açık noktalar

- Debug yapısında gezinme sırasında fluent_ui `Scrollbar` kaynaklı
  "ScrollController has no ScrollPosition attached" uyarısı bir kez
  loglanabiliyor. Release derlemesinde assertion olmadığı için görünmüyor;
  henüz giderilmedi.
- Tahta, çubuk ve klavye aynı controller'ı paylaşsa da odak yönetimi ayrı bir
  regresyon testiyle korunmuyor.
