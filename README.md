# ChessCoach

Offline Flutter tabanli satranc analiz uygulamasi.

## MVP

- PGN ice aktarma
- ChessBase (`.cbh` + `.cbg`) ve `.cbv` ice aktarma (Python gerektirmez)
- Stockfish analizi
- MultiPV 3 varyant
- Eval/CPL gorunumu
- Acilis tanima
- Hata etiketleme
- Yerel koçluk ozeti
- Drift tabanli analiz gecmisi
- Tahtada oynat/duraklat, 0.5x-3x hiz, ply kaydirici, fare tekerlegi ve
  klavye ile geri/ileri sarma
- Son hamle oku, koordinat gostergesi ve tahta yonu

## Calistirma

1. Flutter SDK kurulu olmali.
2. `flutter pub get`
3. `stockfish/` altina platform binary dosyasini koyun.
4. `flutter run -d windows`

## Windows notlari

- `flutter build windows` ve `flutter run -d windows` plugin kullanan projelerde symlink desteği ister.
- Gerekirse Windows Developer Mode'u acin.
- Stockfish binary beklenen yol: `stockfish/stockfish-windows-x86-64-avx2.exe`

## ChessBase yerel ice aktarma

`.cbh` + `.cbg` veritabanlari ve `.cbv` arsivleri saf Dart ile okunur; Python,
`python-chess`, `pip` veya CBase16.exe gerekmez. Ana hat ve varyantlar PGN'e
yazilir; oyuncu/turnuva/yer adlari, ozel baslangic konumlari ve Chess960
baslangic blogu desteklenir. Ayrintili teknik notlar:
[docs/CHESSBASE-NATIVE-IMPORT.md](docs/CHESSBASE-NATIVE-IMPORT.md).

`Database2022` (1.010.341 oyun) uzerinde tam dogrulama: **1.010.341/1.010.341
oyun**, **93.113.930 ply**, **0 recovery**, kaydi tam tuketen **%100**. Olcum
ciktisi: [docs/chessbase-verification-database2022.json](docs/chessbase-verification-database2022.json).

Komut satiri dogrulama:

```powershell
dart run tool/chessbase_verify.dart "C:\...\Bases\Database2022" --json
```

Testler:

```powershell
flutter test
flutter analyze
```

## Tahta, replay ve veritabani

Tahta iki yuzeyde de ayni `ReplayBar` bilesenini kullanir; panel, cubugun
yuksekligini tahmin etmek yerine kalan alani olcer. Oynatma hizlari, klavye
kisayollari, fare tekerlegi ve varyant davranisi ile `database is locked`
hatasinin kok nedeni ve duzeltmesi:
[docs/BOARD-REPLAY.md](docs/BOARD-REPLAY.md).

Tek ornek kurali: ayni anda yalnizca bir `chesscoach.exe` calisir; ikinci
baslatma mevcut pencereyi one getirir. Veritabani `busy_timeout = 5000` ve
mumkun oldugunda WAL ile acilir.

Bilinen sinirlar: `.cba` yorumlari yalnizca metin olarak cikarilir (hamleye
baglanmaz); `.cbj/.cbtt/.cko` alanlari cozulmez; Chess960 blogu statik olarak
dogrulandi ancak ornek veritabaninda gercek Chess960 oyunu yok.
