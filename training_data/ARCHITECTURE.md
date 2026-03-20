# Kalici Antrenor Mimari Notu

Bu klasor yapisinin amaci, ChessCoach icindeki antrenor bilgisini kalici ve tasinabilir hale getirmektir.

## 1. Ortak antrenor bilgisi

Konum:
- `training_data/shared`

Bu alan herkes icin ortaktir.
Buraya konan bilgiler repo ile birlikte tasinabilir.

Ornek icerik:
- ustalarin kendi oyunlarini anlattigi kitap ve PDF'ler
- aciklamali GM oyunlari
- repertuvar PDF'leri
- acilis planlari
- oyun sonu teknik notlari
- taktik tema kataloglari
- antrenor uslubu notlari

Bu alanin amaci:
- uygulamanin genel satranc bilgisi
- herkese ayni temel antrenor davranisi
- baska PC'ye tasinabilen egitilmis bilgi katmani

Ozellikle `shared/master_commentaries` klasoru,
- acilis
- orta oyun
- oyun sonu
- karar verme

gibi birden fazla kategoriyi ayni kaynakta toplayan usta anlatimlari icin ayrilmistir.

## 2. Kullaniciya ozel veri

Konum:
- `training_data/users/<kullanici_adi>`

Bu alan kullaniciya ozeldir.
Buradaki veri, ayni antrenor bilgisinin kisinin kendi oyunlariyla birlesmesini saglar.

Ornek icerik:
- oyuncu profili
- kisinin aciklamali oyunlari
- uretilmis raporlar
- ileride puzzle istatistikleri, hedefler, repertuvar tercihi

Bu alanin amaci:
- kisisel zayiflik ve guclu yon analizi
- oyuncuya ozel acilis tavsiyesi
- oyuncuya ozel haftalik calisma plani

## 3. Tasinabilirlik

Baska bir kisi ya da baska bir PC icin:
- `shared` klasoru kopyalanirsa genel antrenor ayni kalir
- ilgili kullanicinin `users/<kullanici_adi>` klasoru de kopyalanirsa kisisel koçluk da ayni kalir

## 4. Sonraki teknik adim

Bu ham veri yapisi ileride:
- index
- json manifest
- sqlite knowledge base

gibi hizli sorgulanabilir bir bilgi katmanina donusturulecektir.

Ilk hedef:
- PDF/PGN/MD/TXT dosyalarini taramak
- konu bazli etiketlemek
- acilis, tema, hata, plan ve uslup basliklarina gore aranabilir hale getirmek
