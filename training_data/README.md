# Training Data

Bu klasor, ChessCoach'u daha guclu bir satranc antrenoru gibi beslemek icin kullanilir.

Amac:
- sizin oyunlarinizi
- guclu satranc kaynaklarini
- aciklamali PDF/PGN notlarini
- koçluk dili tercihlerinizi

tek yerde toplamak ve ileride uygulama icinde anlamli koçluk tavsiyelerine donusturmektir.

Desteklenen hedef formatlar:
- `.pdf`
- `.pgn`
- `.md`
- `.txt`
- `.json`
- `.csv`

Klasorler:
- `annotated_games`: aciklamali oyunlar, insan yorumlari, model oyunlar
- `openings`: repertuvar, acilis planlari, varyant notlari
- `middlegame`: orta oyun planlari, tema notlari
- `endgames`: oyun sonu teknikleri ve model pozisyonlar
- `tactics`: taktik temalar ve hata siniflari
- `coaching_style`: nasil geri bildirim istediginizi anlatan kaynaklar
- `player_profile`: oyuncu profili, hedefler, zayifliklar
- `reports`: sistemin uretecegi yapilandirilmis raporlar

Onerilen ilk adim:
1. Kendi aciklamali PGN dosyalarinizi `annotated_games` altina koyun.
2. Acilis repertuvar PDF'lerinizi `openings` altina koyun.
3. Kendi hedeflerinizi `player_profile\\ozkan_profile.md` icinde yazin.
4. Istediginiz koçluk uslubunu `coaching_style\\feedback_style.md` icinde tanimlayin.

PDF destegi bu yapinin temel parcasi olarak dusunulmustur.
