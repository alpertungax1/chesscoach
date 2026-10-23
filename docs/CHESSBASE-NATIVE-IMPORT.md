# ChessBase yerel (native) içe aktarma

Bu belge, ChessCoach'un ChessBase veritabanı okumasını eski Python /
`python-chess` köprüsünden **saf Dart** çözücüye taşıyan çalışmayı özetler.
Çözücü, `D:\bot\chessbase-format` altındaki bağımsız referans kütüphanesinin
(CBase16.exe üzerinden tersine mühendislikle doğrulanmış) Dart portudur.

## Ne değişti?

- `.cbh` + `.cbg` ailesi artık CBase16.exe, Python, `pip` veya ağ olmadan
  okunuyor.
- `.cbv` arşivi açılıp içindeki en büyük geçerli `.cbh/.cbg` çifti seçiliyor.
- Ana hat **ve varyantlar** çözülüyor; PGN'ye yazılıyor.
- Oyuncu, turnuva, yer, kaynak ve annotator adları Windows-1252 olarak
  çözülüyor.
- Özel başlangıç konumları (`FEN`, `SetUp`) ve Chess960 başlangıç bloğu
  destekleniyor.
- İçe aktarma UI'yı kilitlememesi için ayrı bir isolate'te çalışıyor; PGN
  dosyası parça parça yazılıyor.
- Bozuk bir oyun artık tüm içe aktarmayı düşürmüyor: oyun atlanıyor, nedeni
  import günlüğüne yazılıyor (HATA_RAPORU CODE-015).
- Eski `third_party/cbh2pgn/` Python aracı ve asset kaydı kaldırıldı.

## Dosya yapısı

| Dosya | Görev |
| --- | --- |
| `lib/data/chessbase/cb_tables.dart` | 256 baytlık kod tablosu, descriptor'lar, terfi sırası |
| `lib/data/chessbase/cb_position.dart` | Tahta, yuva (slot) modeli, FEN, SAN, legalite |
| `lib/data/chessbase/cb_game.dart` | `.cbg` kayıt çerçevesi, token çözücü, başlangıç konumu, Chess960 bloğu |
| `lib/data/chessbase/cb_names.dart` | `.cbp/.cbt/.cbe` ad tabloları ve CP1252 |
| `lib/data/chessbase/cb_annotations.dart` | `.cba` metin çıkarımı (deneysel) |
| `lib/data/chessbase/cb_pgn.dart` | Varyantlı PGN üretimi |
| `lib/data/chessbase/cb_database.dart` | Dosya ailesi, oyun görünümü, PGN, adlar, notlar |
| `lib/domain/services/cbh_import_service.dart` | Uygulama servisi, isolate, streaming, istatistikler |
| `lib/domain/services/cbh_game_mapper.dart` | Çözülen oyunu `StoredGame`'e çevirme; geçersiz oyunu atlama |
| `tool/chessbase_verify.dart` | Komut satırı doğrulama/ölçüm aracı |
| `test/chessbase_format_test.dart` | Gerçek veriden üretilmiş fixture ve birim testleri |
| `test/fixtures/chessbase/` | 4 oyunluk kendi kendine yeten `.cbh/.cbg/.cbp/.cbt/.cbe` fixture'ı |

## Çözümün temel değişmezleri

- Hamle kodu: `idx = INV[(raw - ply) & 0xFF]`. `ply` tüm kayıt boyunca artar;
  dolgu ve işaret token'ları artırmaz.
- Taşlar yuva (slot) ile adreslenir. Başlangıç listeleri dosya-öncelikli
  taranır; piyonlar ilk boş yuvaya yerleşir ve kimliklerini korur.
- Varyant listesi, varyantı olan hamlenin **önündeki** `0xDC` işaretiyle
  başlar; ana hattın `0x0C`'sinden sonra ters sırada okunur.
- `hasPosition` bloğu: `+1` alt nibble e.p. dosyası, `+2` alt nibble rok
  hakları (`Q K q k`), `+2` üst nibble + `+3` hamle numarası.
- Chess960 bloğu tahtadan sonra 8 bayttır: 6 × 6-bit kare + big-endian u16
  hak maskesi. `0xFFFF` tüm haklar anlamına gelir.
- `.cbp/.cbt/.cbe` kayıtları 9 sabit bayt + `textWidth` metin alanıdır; metin
  Windows-1252 ve `0xFE` dolguludur.

## Doğrulama

Komut:

```powershell
dart run tool/chessbase_verify.dart `
  "C:\Users\<kullanici>\Documents\ChessBase\Bases\Database2022" --json
```

`Database2022` (1.010.341 oyun) üzerinde ölçülen sonuç:

| Ölçüm | Sonuç |
| --- | --- |
| Çözülen oyun | 1.010.341 / 1.010.341 (%100) |
| Kaydı tam tüketen | 1.010.341 / 1.010.341 (%100) |
| `recover` gereken | 0 |
| Varyantlı oyun | 61.498 (%6,09) |
| Chess960 oyunu | 0 |
| Toplam ply | 93.113.930 |
| Ana hat ply | 83.382.093 |
| Süre | 97.069 ms |
| Hız | ~10.408 oyun/sn |

Bu sayılar, referans JavaScript çözücüsünün daha önce aynı veritabanı için
ürettiği `1010341/1010341`, `93113930` ply ve `0` recovery sonuçlarıyla
birebir aynıdır. Ölçüm çıktısı:
`docs/chessbase-verification-database2022.json`.

Fixture testleri dört gerçek oyunu kapsar:

- normal oyun (87 ply),
- 13 varyantlı oyun (246 ply, ana hat 72),
- özel başlangıç konumlu oyun (76 ply, ana hat 34),
- eksik piyonlu başlangıç konumlu oyun (61 ply).

Testler PGN metnini referans çözücünün çıktısıyla **birebir** karşılaştırır,
özel başlangıç konumlarında ise referanstaki 1'den başlayan numaraları FEN'e
göre düzeltir. Ardından `dartchess` ile her ana hattı yeniden oynatır.

### Referans incelemesi sonrası düzeltmeler (23 Ekim 2026)

- PGN hamle numaraları özel başlangıç konumunun FEN'indeki hamle sayısı ve
  sıradaki renkten başlar. Örneğin siyahın oynadığı 47. hamle `47...` olarak
  yazılır; varyantlar da aynı başlangıcı korur.
- Toplu dönüşüm de katalogdan seçili oyun aktarımı gibi `.cbg` kayıtlarını
  diskten tek tek okur; hamle dosyasının tamamı RAM'e yüklenmez.
- İki aktarım yolu aynı oyun dönüştürme kodunu kullanır. Yorumlar açıldığında
  metinler hem yapılandırılmış oyunda hem çıktı PGN'sinde oyun başı not olarak
  korunur; bilinmeyen hamle bağlantıları tahmin edilmez.
- `.cba` okumaları yalnızca ilgili blokla sınırlıdır (en fazla 1 MiB).
  Son blok dosya sonuna kadar okunur; ortak ve sırasız başlık ofsetleri
  desteklenir. Döndürülen metin ofsetleri özgün `.cba` dosyasını işaret eder.
- Ek regresyon testleri: siyahla başlayan FEN ve varyant numaraları, son/ortak/
  sırasız yorum blokları, eksik `.cba`, toplu ve seçili PGN çıktısının tutarlılığı,
  bozuk kayıt sonrası aktarımın devam etmesi.

```powershell
flutter test
flutter analyze
```

ChessBase test dosyasında 19 test bulunur; toplam test sayısı proje geliştikçe
değişir.

## Sınırlar ve açık noktalar

- `.cba` yorumları yalnızca metin olarak çıkarılır; hangi hamleye bağlı olduğu
  kesinleşmediği için PGN'ye hamle yorumu olarak yerleştirilmez. Varsayılan
  olarak kapalıdır; `convertToPgn(..., includeAnnotations: true)` ile açılır.
- Chess960 8 baytlık blok yapısı statik analiz ve sentetik testle doğrulandı;
  `Database2022` içinde gerçek Chess960 kaydı yoktur (`0/1.010.341`). Bu nedenle
  Chess960 oyunlarının `dartchess` ile yeniden oynatılması gerçek veriyle
  doğrulanmamıştır.
- `.cbj`, `.cbtt`, `.cko`, `.cib`, `.cib2` alanları çözülmüyor; yalnızca dosya
  ailesi envanterinde raporlanıyor.
- Yazma yapılmaz; `.cbh/.cbg` salt okunur.
- `CbhImportResult.rawPgn` çok büyük veritabanlarında 4 MB ile sınırlıdır.
  Tam PGN her zaman `exportedPgnPath` dosyasındadır; `rawPgnOmitted` alanı
  kırpmayı bildirir.
- İçe aktarma sonucu tüm oyunları bellekte tutar. Milyonlarca oyunluk bir
  veritabanında RAM tüketimi yüksek olur; `convertToPgn(..., maxGames: N)` ile
  önizleme yapılabilir, ancak uygulama şu an parça parça kayıt akışı sunmaz.
- PGN'e eklenen `GameIndex` etiketi standart dışıdır; uygulama içi izlenebilirlik
  için tutulur.
- `.cbv` arşivinde birden fazla veritabanı varsa oyun sayısı en yüksek olan
  seçilir; diğerleri içe aktarılmaz.

## Kanıt kaynakları

- `D:\bot\chessbase-format\docs\CB-FORMAT.md` — ayrıntılı biçim şartnamesi.
- `D:\bot\chessbase-format\docs\REPORT.md` — Ghidra/statik analiz ve doğrulama
  raporu.
- `D:\bot\chessbase-format\docs\verification-Database2022.json` — referans
  ölçüm.
- `docs/chessbase-verification-database2022.json` — bu portun ölçümü.
