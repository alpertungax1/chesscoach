# Training Data

Bu klasor, ChessCoach'u daha guclu bir satranc antrenoru gibi beslemek icin kullanilir.

Bu yapi artik iki ayri katmana bolunmustur:

1. `shared`
Herkesin kullanacagi ortak antrenor bilgisi.
Repo ile tasinabilir. Baska bir PC'de ayni egitilmis antrenor davranisini verir.

2. `users/<kullanici_adi>`
Kullaniciya ozel veri.
Profil, aciklamali kisisel oyunlar, kisisel raporlar ve ileride puan/gecmis bu alanda tutulur.

`training_data` kokunde artik sadece sunlar kalmalidir:
- `shared`
- `users`
- `README.md`
- `ARCHITECTURE.md`

Desteklenen hedef formatlar:
- `.pdf`
- `.pgn`
- `.md`
- `.txt`
- `.json`
- `.csv`

Ortak klasorler:
- `shared/master_commentaries`: ustalarin kendi oyunlarini anlattigi toplu kaynaklar
- `shared/annotated_games`: model oyunlar, aciklamali ust duzey oyunlar
- `shared/openings`: repertuvar, acilis planlari, varyant notlari
- `shared/middlegame`: orta oyun planlari, tema notlari
- `shared/endgames`: oyun sonu teknikleri ve model pozisyonlar
- `shared/tactics`: taktik temalar ve hata siniflari
- `shared/coaching_style`: antrenor dili ve geri bildirim uslubu
- `shared/reports`: ortak referans raporlar

Kullaniciya ozel klasorler:
- `users/<kullanici_adi>/player_profile`: oyuncu profili, hedefler, repertuvar tercihleri
- `users/<kullanici_adi>/annotated_games`: sadece o kullanicinin aciklamali oyunlari
- `users/<kullanici_adi>/reports`: kullaniciya ozel uretilen raporlar

Onerilen ilk adim:
1. Ustalarin kendi oyunlarini anlattigi PDF/PGN kaynaklarini `shared/master_commentaries` altina koyun.
2. Kendi aciklamali oyunlarinizi `users/<kullanici_adi>/annotated_games` altina koyun.
3. Kendi hedeflerinizi `users/<kullanici_adi>/player_profile/profile.md` icinde yazin.
4. Istediginiz antrenor uslubunu `shared/coaching_style/feedback_style.md` icinde tanimlayin.

PDF destegi bu yapinin temel parcasi olarak dusunulmustur.
Detayli mimari icin `ARCHITECTURE.md` dosyasina bakin.
