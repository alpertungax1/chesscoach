# ChessCoach

Offline Flutter tabanli satranc analiz uygulamasi.

## MVP

- PGN ice aktarma
- Stockfish analizi
- MultiPV 3 varyant
- Eval/CPL gorunumu
- Acilis tanima
- Hata etiketleme
- Yerel koçluk ozeti
- Drift tabanli analiz gecmisi

## Calistirma

1. Flutter SDK kurulu olmali.
2. `flutter pub get`
3. `stockfish/` altina platform binary dosyasini koyun.
4. `flutter run -d windows`

## Windows notlari

- `flutter build windows` ve `flutter run -d windows` plugin kullanan projelerde symlink desteği ister.
- Gerekirse Windows Developer Mode'u acin.
- Stockfish binary beklenen yol: `stockfish/stockfish-windows-x86-64-avx2.exe`
