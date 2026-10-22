# ChessCoach Progress

Bu dosyanin amaci, projeyi baska bir yapay zekanin veya gelistiricinin hizla devralabilmesini saglamaktir. Yalnizca gecmisi anlatmaz; su anki durumu, aktif sorunlari, teknik mimariyi, kullanici beklentilerini ve bir sonraki mantikli isleri de net olarak tarif eder.

## 1. Proje Ozeti

ChessCoach, Flutter ile gelistirilen bir satranc analiz ve antrenman uygulamasidir. Proje artik basit bir masaustu MVP degil; Windows ve Android birlikte dusunulen, kullanici profili, puzzle, oyun analizi, canli yayin, cihaz senkronu ve egitim verisi kutuphanesi iceren daha genis bir urune donusmustur.

Ana hedefler:

- kullanicinin oyunlarini yerelde ve mobilde analiz etmek
- acilis, orta oyun, oyun sonu ve puzzle tarafinda kocluk vermek
- kullanici verisini cihazlar arasinda senkronize etmek
- training data kutuphanesini analiz ve kocluk tarafina baglamak
- zamanla hibrit yapay zeka katmani ile pozisyon hafizasi ve analiz kalitesini artirmak

## 2. Teknoloji Yigini

- Flutter
- Riverpod
- Drift / SQLite
- `chessground`
- `dartchess`
- `stockfish`
- `google_sign_in`
- `flex_color_scheme`
- `google_fonts`
- `dynamic_color`

Ana kod alanlari:

- `lib/application/providers.dart`
- `lib/application/controllers/analysis_controller.dart`
- `lib/application/state/analysis_state.dart`
- `lib/data/database/app_database.dart`
- `lib/data/repositories/analysis_repository.dart`
- `lib/domain/models/analysis_models.dart`
- `lib/domain/services/`
- `lib/ui/pages/`
- `lib/theme.dart`

## 3. Tamamlanan Ana Isler

### 3.1 Temel analiz omurgasi

- PGN ice aktarma
- Stockfish analizi
- acilis tanima
- hata / centipawn loss etiketleme
- analiz ozeti ve kocluk ciktisi
- analiz gecmisinin SQLite icinde saklanmasi

### 3.2 Mobil surumun yeniden kurulmasi

Mobil taraf ilk kaba surumden sonra ciddi sekilde yeniden duzenlendi.

Yapilanlar:

- mobil tema premium gorunume getirildi
- alt navigasyon duzeltildi
- Masa / Analiz / Koc / Oyunlar / Puzzle / Ayar sayfalari mobilde yeniden tasarlandi
- fazla scroll gerektiren ust alanlar sadeletildi
- bircok kart ve panel marka renkleriyle daha profesyonel hale getirildi
- acik / koyu tema secimi eklendi ve bircok koyu kalan yuzey duzeltildi

### 3.3 Google girisi ve profil yapisi

- Google ile giris akisi eklendi
- profil oturumu ve hatirla mekanizmasi eklendi
- `google_oauth_client.json` dosyasi kullaniliyor
- kullanici profili verileri dashboard, analiz ve diger bolumlere baglandi

### 3.4 Masaustu + mobil sync

- masaustunde sync host mantigi eklendi
- mobil cihaz masaustundeki profile sync endpoint uzerinden baglanabiliyor
- oyunlarin ve ilgili verilerin iki cihaz arasinda eslenmesi icin cihaz senkronu altyapisi kuruldu

### 3.5 Bulut oyun import akislari

- Lichess import
- Chess.com import
- kullanici adi ile oyun cekme
- bos kullanici adi girildiginde daha guvenli davranis
- import filtreleri ve toplu analiz akislari

### 3.6 Oyunlar sayfasi

- sayfalama
- toplu secim
- sayfadakileri sec / tumunu sec akislarina yaklasan davranislar
- toplu analiz
- mobil oyun listesinde secim iyilestirmeleri
- PGN / CBH acma akislari

### 3.7 Manuel oyun olusturma

- masaustu ve mobilde manuel oyun ekleme / tahtada oynatma akisi eklendi
- beyaz / siyah oyuncu isimleri, turnuva vb. metadata alanlari eklendi
- alanlar bos oldugunda hata vermeyecek sekilde davranis iyilestirildi
- kaydet butonu mantigi eklendi; kaydetmeden veritabanina yazilmamasi istendi
- manuel oyun kaydi ve analiz akisi uzerinde birden fazla bug duzeltmesi yapildi

### 3.8 Tahta gelistirmeleri

- bircok ekranda tahta cevirme ozelligi eklendi
- mobil analiz tahtasina daha entegre bir gorunum verildi
- hamle gosterimleri `ply` yerine `hamle` mantigina tasindi veya tasinmaya baslandi

### 3.9 Puzzle sistemi

- GM puzzle akisi iyilestirildi
- puzzle puani profile eklendi
- Lichess / Online puzzle sekmesi acildi
- Lichess puzzle tema listesi sekmeli ve gruplanmis yapida duzenlendi
- puzzle sayfasinda butonlarin ekran altina tasmasi gibi mobil sorunlarin bir kismi duzeltildi

### 3.10 Canli etkinlikler ve yayinlar

- mobil Masa sayfasina canli etkinlik kartlari eklendi
- Lichess broadcast tabanli canli tahta goruntuleme ozelligi eklendi
- yayin kartlarinin renkleri ve logo gorunumu iyilestirildi
- mobil broadcast acilisinda ilk etkinligin otomatik secilmesi ve round PGN fallback mantigi duzeltildi

### 3.11 Training data kutuphanesi

`training_data` yapisi buyutuldu ve sadeletirildi.

Olusan ana klasor mantigi:

- `training_data/shared`
- `training_data/users`
- `training_data/shared/master_commentaries`

Amaç:

- acilis
- orta oyun
- oyun sonu
- taktik
- kocluk stili
- oyuncu profili
- raporlar
- usta oyuncu anlatimlari

gibi kaynaklari kutuphane mantigiyla kullanmak.

### 3.12 Hibrit yapay zeka mimarisi

Bu alan son donemde en cok gelisen kisimdir.

Eklenen ana fikir:

- tek bir motor cikisi yerine hibrit analiz
- once kalici hafiza / ogrenilmis pozisyon hafizasi
- sonra opening explorer
- sonra tablebase
- sonra cloud eval
- sonra yerel motor fallback

Bu kapsamda degisiklik yapilan ana dosyalar:

- `lib/domain/services/hybrid_ai_analysis_service.dart`
- `lib/domain/services/learning_memory_service.dart`
- `lib/application/state/analysis_state.dart`
- `lib/application/controllers/analysis_controller.dart`
- `lib/application/providers.dart`
- `lib/data/database/app_database.dart`
- `lib/data/repositories/analysis_repository.dart`
- `lib/domain/models/analysis_models.dart`
- `lib/ui/pages/mobile_analysis_page.dart`

Yeni kavramlar:

- `livePositionAnalysis`
- `isLiveAnalyzing`
- `liveAnalysisSource`
- `learned_position_memory`

Hedef:

- kullanici manuel hamle yaptiginda pozisyonun canli hibrit analizi calissin
- daha once ogrenilen pozisyonlar tekrar kullanilsin
- acilis / orta oyun / oyun sonu bilgisini kalici hafizaya yazmak

### 3.13 ChessBase yerel ice aktarma

ChessBase `.cbh` + `.cbg` veritabanlari ve `.cbv` arsivleri artik Python /
`python-chess` olmadan, saf Dart ile okunuyor.

Eklenenler:

- `.cbh` basligi, `.cbg` kayit cercevesi, hamle token'lari ve varyantlar
- dosya-oncelikli yuva (slot) modeli ve piyon kimligi
- `.cbp/.cbt/.cbe` ad tablolari (Windows-1252)
- ozel baslangic FEN'i ve Chess960 baslangic blogu
- `.cbv` arsiv cikarma (path-traversal korumasi)
- isolate icinde ice aktarma, parca parca PGN yazimi ve istatistikler
- gecersiz oyunu atlayip gunluge yazan `storedGamesFromCbhGames`
  (HATA_RAPORU CODE-015)

Ana dosyalar:

- `lib/data/chessbase/`
- `lib/domain/services/cbh_import_service.dart`
- `lib/domain/services/cbh_game_mapper.dart`
- `test/chessbase_format_test.dart`
- `tool/chessbase_verify.dart`
- `docs/CHESSBASE-NATIVE-IMPORT.md`

Dogrulama:

- `Database2022`: 1.010.341/1.010.341 oyun, 93.113.930 ply, 0 recovery,
  kaydi tam tuketen %100.
- 205 oyunluk PGN orneklemi: 205/205 birebir.
- `flutter analyze` temiz; 37 test geciyor.
- Windows release yeniden derlendi ve runtime dosyalari senkronlandi.

## 4. Son Donem Commit Trendi

Son commitler agirlikli olarak su alanlara odaklandi:

- hibrit yapay zeka mimarisi
- mobil puzzle iyilestirmeleri
- mobil oyun secimi, sayfalama ve toplu analiz
- mobil tema / renk / kart iyilestirmeleri
- Lichess broadcast ve online puzzle entegrasyonlari

Not:

- birden fazla commit ayni baslikla atildi: `Hibrit yapay zeka mimarisi eklendi`
- bu kullanici talebiyle yapildi

## 5. Onemli Kullanici Tercihleri ve Calisma Kurallari

Bu bolum kritik. Projeyi devralacak baska bir yapay zeka bunlara uymali.

### 5.1 Iletisim ve calisma sekli

- kullanici hizli iterasyon istiyor
- surekli onay beklemek istemiyor
- birden fazla adimi arka arkaya yapmamizi istiyor
- ama kritik konularda net bilgi bekliyor

### 5.2 Git / build beklentisi

Kullanici bircok turda su akisla ilerlenmesini istedi:

- `flutter analyze`
- gerekirse `flutter build windows --release`
- runtime dosyalarini guncelle
- commit
- `git push origin main`
- emulator / uygulama guncellemesi

Her turda bu tam uygulanmamis olabilir, ama kullanici beklentisi bu yonde.

### 5.3 Terminoloji

- `ply` kullanimi istenmiyor
- gorunen her yerde `hamle` kullanilmali

### 5.4 Tasarim beklentisi

- mobil uygulama masaustu ruhuna yakin olmali
- ust menu kalabaligi azaltilmali
- gereksiz koyu / bozuk yuzeyler temizlenmeli
- profesyonel ama hafif renkli bir tasarim tercih ediliyor

### 5.5 Yerel dosyalar

Kullanici daha once su dosyalarin commit edilmemesini belirtti:

- `NEXT_SESSION_STATUS.md`
- `engine_path.txt`

## 6. Mevcut Yerel Durum

Bu oturumdaki `git status --short` ciktisina gore untracked dosyalar / klasorler var:

- `.gradle-signing/`
- `.gradle-temp/`
- `NEXT_SESSION_STATUS.md`
- `emulator_screen.png`
- `engine_path.txt`
- `gradle-home/`
- `training_data/index_manifest.json`
- `training_data/shared/endgames/endgames.pgn`
- `training_data/shared/openings/Caro Kann 4 Be3 - TWIC Theory #10.pdf`
- `training_data/shared/openings/CaroCann.txt`
- `training_data/shared/openings/Caro_cann_training.txt`
- `training_data/shared/openings/SicilianDragonYugoslav.pgn`
- `training_data/shared/tactics/ChessTraps.pgn`
- `training_data/shared/tactics/bestmat.pgn`
- `training_data/shared/tactics/miniatures.pgn`
- `window_dump.xml`

Ozellikle:

- `NEXT_SESSION_STATUS.md`
- `engine_path.txt`

yerel dosya olarak birakilmak isteniyor.

## 7. Onemli Dosyalar ve Servisler

### 7.1 Veri ve veritabani

- `lib/data/database/app_database.dart`
- `lib/data/repositories/analysis_repository.dart`

Burada:

- profil tablolari
- session bilgileri
- sync endpoint bilgileri
- analiz bundle kayitlari
- puzzle puani
- ogrenilen pozisyon hafizasi

yer aliyor.

### 7.2 Analiz

- `lib/application/controllers/analysis_controller.dart`
- `lib/application/state/analysis_state.dart`
- `lib/domain/services/hybrid_ai_analysis_service.dart`
- `lib/domain/services/cloud_eval_service.dart`
- `lib/domain/services/tablebase_service.dart`
- `lib/domain/services/opening_explorer_service.dart`

### 7.3 Profil / kocluk

- `lib/domain/services/opening_intelligence_service.dart`
- `lib/domain/services/profile_coach_service.dart`
- `lib/domain/services/progress_service.dart`
- `lib/domain/services/training_plan_service.dart`
- `lib/domain/services/weekly_report_service.dart`

### 7.4 Puzzle

- `lib/domain/services/lichess_puzzle_service.dart`
- `lib/domain/services/gm_puzzle_service.dart`
- `lib/domain/services/puzzle_focus_service.dart`
- `lib/domain/services/puzzle_session_service.dart`
- `lib/ui/pages/mobile_puzzle_page.dart`

### 7.5 Canli yayin / event

- `lib/domain/services/lichess_broadcast_service.dart`

### 7.6 Tema ve UI

- `lib/theme.dart`
- `lib/ui/pages/my_home_page.dart`
- `lib/ui/pages/desktop_shell_page.dart`
- `lib/ui/pages/mobile_analysis_page.dart`

## 8. Aktif Sorunlar

Bu bolum, yeni oturumda once bakilmasi gereken canli problemlerdir.

### 8.1 Mobil analiz ve manuel oyun akisi

Bu alan gecmiste birden fazla assertion / layout hatasi verdi:

- negatif width
- `child._parent == this`
- dependents assertion
- manuel oyun kaydinda duplicate move / constraint hatasi

Bir kismi duzeltildi, ama yeni degisikliklerden sonra regressions tekrar gelebilir.

### 8.2 Hamle notasyonu

Kullanici notasyonlari su formata yakin istiyor:

```text
1. d4 d5 2. c4 c6 3. cxd5 cxd5 4. Bf4 Nf6
```

Bu formati kullanmayan yerler tekrar taranabilir.

### 8.3 Acik tema

Acik temada hala koyu kalan veya kontrasti bozuk olabilecek yuzeyler gecmiste sorun olmustu. Tum sayfalar periyodik olarak tekrar gozden gecirilmeli.

### 8.4 Puzzle kalite farki

Puzzle halen islevsel ama tamamlanmis hissettiren durumda olmayabilir. Online / GM / kisisel bolumleri arasinda kalite farki olabilir.

### 8.5 Sync guvenilirligi

Kullanici bir donemde sync hata vermeden calisip gercek esitleme yapmadigini soyledi. Sync mantigi her buyuk degisiklikten sonra tekrar test edilmeli.

### 8.6 Training data entegrasyonu

Training data kutuphanesi var, ama hala uygulamanin merkezine tam oturmadi. Ozelikle:

- acilis repertuari cikarimi
- orta oyun plan hafizasi
- oyun sonu hafizasi
- tematik etiketleme

alanlari acik.

## 9. Oncelikli Backlog

Bu backlog, baska bir yapay zekanin sirali sekilde calismasina yardim eder.

### P0

- manuel oyun akisini mobil ve masaustunde uctan uca test etmek
- sync akisini tekrar dogrulamak
- `ply` kalan tum gorunur yuzeyleri `hamle`ye cevirmek
- acik tema snapshot kontrolu yapmak

### P1

- hibrit analiz hafizasini UI tarafinda daha gorunur hale getirmek
- kullanicinin analiz edilmis oyunlarindan acilis repertuari cikarimi yapmak
- training data kaynaklarini pozisyona bagli oneri kartlarina tasimak
- puzzle bolumunde Online / GM / kisisel deneyimleri esit kaliteye yaklastirmak

### P2

- orta oyun ve oyun sonu hafizasini daha ayrik tablolarla kurmak
- turnuva repertuar asistani eklemek
- rapor ekranlarini daha guclu hale getirmek
- contextplus veya baska MCP yardimcilariyla gelistirici baglamini zenginlestirmek

## 10. Tamamlananlar Listesi

Bu bolum hizli bakis icin.

- mobil uygulama yeniden tasarlandi
- Google girisi eklendi
- masaustu + mobil sync altyapisi kuruldu
- Lichess ve Chess.com oyun importlari eklendi
- toplu analiz ve oyun secimi iyilestirildi
- manuel oyun olusturma akisi eklendi
- puzzle puani profile baglandi
- Online / Lichess puzzle sekmesi acildi
- canli etkinlik kartlari ve Lichess broadcast viewer eklendi
- training data yapisi buyutuldu
- hibrit yapay zeka mimarisi eklendi
- ogrenilen pozisyon hafizasi veritabanina yazilmaya baslandi

## 11. Yapilacaklar Listesi

Bu bolum hizli aksiyon listesi.

- training data kutuphanesini pozisyona gore onerilerde daha etkin kullan
- repertuar zekasini uygulama icine tasiyarak otomatik acilis onerileri ver
- hibrit AI katmanini acilis / orta oyun / oyun sonu olarak daha net ayir
- mobil puzzle deneyimini daha sik ve stabil hale getir
- tum tema modlarinda yuzey ve kontrast kontrolu yap
- sync is akisini otomatik test edilebilir hale getir

## 12. Test Checklist

Her buyuk degisiklikten sonra ideal kontrol:

### Kod kalite

- `flutter analyze`

### Windows

- `flutter build windows --release`
- `chesscoach.exe` aciliyor mu
- ana sayfa yukleniyor mu
- oyun acma / analiz / sync calisiyor mu

### Android / mobil

- uygulama aciliyor mu
- alt navigasyon calisiyor mu
- Masa / Analiz / Koc / Oyunlar / Puzzle / Ayar ekranlari aciliyor mu
- acik tema ve koyu tema dogru mu
- manuel oyun akisi calisiyor mu
- tahta butonlari ve safe area dogru mu
- Online puzzle ve canli yayin bolumu aciliyor mu

### Sync

- masaustu sync host basliyor mu
- mobil endpoint baglantisi kuruyor mu
- oyunlar gercekten iki tarafa da yansiyor mu

### Terminoloji

- yeni eklenen hicbir yuzeyde `ply` gorunmuyor mu
- notasyonlar istenen satranc formatinda mi

## 13. Sonraki Oturumda Ilk Yapilacaklar

Mantikli baslangic sirasi:

1. `git status --short` ile durumu kontrol et.
2. Bu dosya disindaki yerel degisiklikleri ayikla.
3. Manuel oyun + analiz + kaydet akisini test et.
4. Sync akisini tekrar test et.
5. Acik tema yuzeylerini kontrol et.
6. Hibrit analiz hafizasi icin gorunur UI iyilestirmesi yap.
7. Training data ve repertuar zekasini bir sonraki buyuk paket olarak ele al.

## 14. Kisa Sonuc

Proje su anda:

- masaustu + mobil uyumlu
- kullanici profiline dayali
- puzzle ve canli yayin ozellikleri olan
- cihaz senkronlu
- training data kutuphanesi bulunan
- hibrit analiz mantigina gecen

bir satranc urunudur.

En kritik sonraki yon:

- hibrit yapay zeka katmanini daha kalici ve daha gorunur hale getirmek
- mobil deneyimi tamamen stabil hale getirmek
- training data ve repertuar zekasini uygulamanin merkezine yerlestirmek

Bu dosya, projeyi devralacak yeni bir yapay zekanin once neyin yapildigini anlamasi ve sonra dogru yerden devam etmesi icin yazildi.
