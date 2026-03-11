# Kişiselleştirilmiş Satranç Koçu Uygulaması

## 1. Ürün Özeti

Bu ürün, kullanıcının PGN formatındaki satranç oyunlarını analiz eden, tekrar eden hata örüntülerini çıkaran, kişiye özel açılış tavsiyeleri sunan ve hedefe yönelik antrenman planı oluşturan yapay zeka destekli bir satranç koçu uygulamasıdır.

Ürünün fark yaratan tarafı, üç ayrı katmanı birlikte kullanmasıdır:
- **Satranç motoru katmanı**: Konum değerlendirmesi, aday hamleler, blunder ve kritik an tespiti
- **LLM katmanı**: İnsan antrenör gibi açıklama, özetleme, koçluk dili, gelişim önerileri
- **RAG bilgi katmanı**: Satranç kitapları, PDF’ler, video transkriptleri, ders notları ve kullanıcıya ait geçmiş analizlerin kaynaklı biçimde kullanılması

Bu yapı sayesinde uygulama yalnızca “en iyi hamle buydu” diyen bir motor arayüzü olmaz; kullanıcının oyun tarzını anlayan, zayıf yönlerini teşhis eden ve düzenli çalışma programı çıkaran dijital bir antrenör haline gelir.

---

## 2. Ürün Vizyonu

Kullanıcıya şunları sunmak:
- Oyun sonrası hızlı ve öğretici analiz
- Uzun vadeli gelişim takibi
- Tekrarlayan hata teşhisi
- Seviyeye uygun açıklama
- Repertuar geliştirme desteği
- Kaynak tabanlı, açıklanabilir satranç koçluğu

---

## 3. Hedef Kullanıcılar

### Birincil kullanıcı grupları
1. **Başlangıç ve orta seviye çevrim içi oyuncular**
   - Chess.com / Lichess üzerinde sık oynayan
   - Neden kaybettiğini anlamakta zorlanan
   - Hazır ve net çalışma planı isteyen

2. **Kulüp oyuncuları ve turnuva oyuncuları**
   - Açılış repertuarını oturtmak isteyen
   - Oyunlarını veriyle takip etmek isteyen
   - Kendi antrenörüne ek destek arayan

3. **Öğretmenler / antrenörler**
   - Öğrenciler için oyun raporu üretmek isteyen
   - Ortak hata örüntülerini topluca görmek isteyen

### İkincil kullanıcı grupları
- Çocukları için gelişim takibi isteyen ebeveynler
- İçerik üreticileri
- Satranç kursları ve akademiler

---

## 4. Temel Değer Önerisi

Uygulama kullanıcının sadece tek bir oyundaki taktik hatasını göstermez. Şunları yapar:
- Son 20 veya 50 oyunda tekrar eden zayıflıkları bulur
- Açılışta ezber eksikliği mi, fikir eksikliği mi olduğunu ayırır
- Orta oyunda plansızlık, taş koordinasyonu, piyon yapısı yönetimi gibi üst düzey problemleri teşhis eder
- Oyun sonundaki teknik zaafları belirler
- Kullanıcıya uygun çalışma listesi ve haftalık program çıkarır
- Gerekirse kitaplardan, notlardan ve model oyunlardan destekli açıklama verir

---

## 5. Ürün Modülleri

### 5.1 Kullanıcı ve Profil Modülü
**Amaç:** Kullanıcının temel bilgilerini, seviyesini, hedeflerini, tercih ettiği zaman kontrollerini ve repertuar eğilimlerini saklamak.

**Girdiler:**
- Kullanıcı hesabı
- ELO / platform dereceleri
- Hedefler
- Haftalık çalışma süresi
- Tercih edilen oyun temposu

**Çıktılar:**
- Kullanıcı profili
- Hedef profili
- Analiz bağlamı

### 5.2 PGN Yükleme ve Oyun İşleme Modülü
**Amaç:** Kullanıcının yüklediği PGN dosyalarını doğrulamak, parçalamak, oyunlara ayırmak ve veri tabanına uygun hale getirmek.

**Girdiler:**
- Tek PGN
- Çoklu PGN arşivi
- Platform export dosyaları

**Çıktılar:**
- Ayrıştırılmış oyunlar
- Hamle geçmişi
- Meta veri (oyuncular, tarih, sonuç, ECO, süre, event vb.)

### 5.3 Motor Analiz Modülü
**Amaç:** Stockfish benzeri motor yardımıyla kritik anları, büyük hataları, kaçan fırsatları ve aday hamleleri çıkarmak.

**Girdiler:**
- PGN
- FEN pozisyonları
- Zaman kontrolü
- Analiz derinliği ayarı

**Çıktılar:**
- Konum değerlendirmeleri
- Kritik hamle etiketleri
- Blunder/mistake/inaccuracy sınıfları
- Aday hamleler ve eval farkları

### 5.4 LLM Koçluk Modülü
**Amaç:** Motor bulgularını kullanıcı dostu, öğretici ve kişisel koçluk diline dönüştürmek.

**Girdiler:**
- Motor analizi
- Kullanıcı profili
- Önceki oyun özetleri
- Kaynak tabanından alınan bilgi parçaları

**Çıktılar:**
- Oyun özeti
- Hata açıklamaları
- Gelişim alanları
- Pratik tavsiyeler

### 5.5 Çoklu Oyun Örüntü Analizi Modülü
**Amaç:** Kullanıcının çok sayıda oyunu üzerinden tekrar eden hataları ve güçlü yönleri çıkarmak.

**Girdiler:**
- Çoklu PGN oyunu
- Motor çıktıları
- Oyun metaverileri

**Çıktılar:**
- Oyuncu profili
- Hata kalıpları
- Güçlü yönler
- Gelişim öncelikleri

### 5.6 Açılış Koçu Modülü
**Amaç:** Kullanıcının repertuarını çıkarıp uygun açılış önerileri ve varyant çalışma planı sunmak.

**Girdiler:**
- ECO kodları
- Açılış isimleri
- Açılışta başarı oranları
- Kullanıcının oyun tarzı

**Çıktılar:**
- Mevcut repertuar özeti
- Sorunlu varyantlar
- Beyaz / siyah için öneriler
- Çalışma sırası

### 5.7 Antrenman Planlama Modülü
**Amaç:** Kullanıcının zaaflarına ve hedeflerine göre çalışma programı üretmek.

**Girdiler:**
- Hata örüntüleri
- Açılış sorunları
- Oyun sonu seviyesi
- Taktik ve strateji zayıflıkları
- Haftalık zaman bilgisi

**Çıktılar:**
- 1 haftalık plan
- 2 haftalık plan
- 6 haftalık plan
- Ölçüm kriterleri

### 5.8 RAG Bilgi Tabanı Modülü
**Amaç:** PDF, kitap özeti, video transkripti ve ders notlarından aranabilir bilgi tabanı kurmak.

**Girdiler:**
- PDF metinleri
- Video transkriptleri
- Ders notları
- Kullanıcı notları

**Çıktılar:**
- Vektör indeks kayıtları
- Tematik bilgi kartları
- Kaynaklı geri getirme parçaları

### 5.9 Sohbet Tabanlı Koç Modülü
**Amaç:** Kullanıcının serbest sorularına bağlamlı ve kaynaklı cevap verebilmek.

**Girdiler:**
- Kullanıcı mesajı
- Kullanıcı profil özeti
- Uygun analiz çıktıları
- Gerekirse RAG sonuçları

**Çıktılar:**
- Koç cevapları
- Kaynaklı açıklamalar
- Hedefe göre tavsiyeler

### 5.10 Yönetici ve İçerik Yönetimi Modülü
**Amaç:** Kaynak yükleme, analiz kuyruklarını izleme, kalite kontrol ve maliyet izleme.

**Girdiler:**
- Yönetici yüklemeleri
- Sistem metrikleri
- İş kayıtları

**Çıktılar:**
- Yönetim paneli görünümü
- İş geçmişi
- Hata raporları
- Maliyet panosu

---

## 6. Kullanıcı Senaryoları

### Senaryo 1: Tek oyun analizi
1. Kullanıcı PGN yükler.
2. Sistem oyunu parse eder.
3. Motor kritik anları çıkarır.
4. LLM koç bu anları insan diliyle açıklar.
5. Kullanıcı “Bu oyunun hikayesi ne?” gibi özet alır.

### Senaryo 2: Son 30 oyunumdaki ortak hata ne?
1. Kullanıcı çoklu PGN yükler.
2. Sistem tüm oyunları etiketler.
3. Örüntü analizi modülü hata kümelerini çıkarır.
4. LLM bunları koçluk diline dönüştürür.
5. Uygulama gelişim önceliği ve çalışma planı üretir.

### Senaryo 3: Bana uygun açılış öner
1. Sistem kullanıcının ECO geçmişini inceler.
2. Başarı ve rahatlık alanlarını çıkarır.
3. Kullanıcının oyun tarzını tahmin eder.
4. Açılış koçu uygun repertuar önerir.
5. Uygulama 4 haftalık açılış çalışma planı oluşturur.

### Senaryo 4: Kaynak destekli açıklama
1. Kullanıcı satranç PDF’leri ve notları yükler.
2. Sistem ingestion yapar.
3. Kullanıcı “Bu yapıda plan nedir?” diye sorar.
4. RAG modülü ilgili parçaları getirir.
5. LLM bu kaynaklardan destekli cevap üretir.

---

## 7. MVP Kapsamı

### Zorunlu özellikler
- Kullanıcı hesabı
- PGN yükleme
- Tek oyun analizi
- Çoklu oyun örüntü analizi
- Basit açılış raporu
- Basit antrenman planı
- Sohbet arayüzü

### MVP dışında bırakılabilecekler
- Canlı oyun sırasında öneri
- Gerçek zamanlı platform entegrasyonları
- Otomatik video özet çıkarma
- Çok gelişmiş görsel repertuar ağacı
- Takım / kulüp yönetimi

---

## 8. Gelişmiş Sürüm Özellikleri

- Chess.com / Lichess entegrasyonu
- Otomatik hesap senkronizasyonu
- Açılış ağacı ve varyant haritası
- Zaman kontrolüne göre farklı koçluk
- Turnuva hazırlık modu
- Öğrenci-antrenör paneli
- Haftalık gelişim raporları
- Tema bazlı kişisel çalışma kartları
- Model oyun önerileri
- Hedef ELO’ya göre adaptif planlama

---

## 9. Teknik Mimari

### 9.1 Yüksek seviye mimari
Katmanlar:
1. **Frontend**: Next.js web uygulaması
2. **API katmanı**: FastAPI veya NestJS
3. **Analiz servisleri**:
   - PGN parse servisi
   - Motor analiz servisi
   - LLM koçluk servisi
   - RAG retrieval servisi
4. **Veri katmanı**:
   - PostgreSQL
   - pgvector
   - Object storage
5. **Asenkron iş katmanı**:
   - Queue / worker sistemi
6. **Gözlemleme katmanı**:
   - Loglama
   - Hata izleme
   - Maliyet takibi

### 9.2 Önerilen teknoloji yığını
- Frontend: Next.js
- Backend API: FastAPI
- Worker: Celery / RQ / Dramatiq
- DB: PostgreSQL
- Vector DB: pgvector
- Cache: Redis
- Object storage: S3 uyumlu sistem
- Satranç kütüphanesi: python-chess
- Motor: Stockfish
- LLM: Gemini / Google LLM API
- OCR gerekirse: yalnızca son çare

---

## 10. Veri Akışı

### PGN akışı
1. PGN yüklenir
2. Dosya object storage’a kaydedilir
3. Parse job kuyruğa alınır
4. Hamleler ve meta veriler tabloya yazılır
5. Motor analizi kuyruğa alınır
6. Kritik anlar ve etiketler yazılır
7. LLM koç raporu üretilir
8. Sonuç kullanıcıya gösterilir

### RAG akışı
1. PDF / metin / transkript yüklenir
2. Metin çıkarılır
3. Belge parçalara ayrılır
4. Parçalar metadata ile saklanır
5. Embedding oluşturulur
6. Vektör indeksine yazılır
7. Sorgu geldiğinde retrieval yapılır
8. LLM ilgili parçalarla cevap üretir

---

## 11. Veritabanı Şeması

### users
- id
- email
- name
- created_at
- updated_at

### user_profiles
- id
- user_id
- estimated_level
- target_rating
- preferred_time_control
- weekly_study_minutes
- playing_style_tags
- goals_json
- created_at
- updated_at

### pgn_uploads
- id
- user_id
- file_path
- source_type
- upload_status
- created_at

### games
- id
- user_id
- pgn_upload_id
- white_name
- black_name
- user_color
- result
- event_name
- site
- played_at
- eco_code
- opening_name
- variation_name
- time_control
- raw_pgn
- created_at

### positions
- id
- game_id
- ply_index
- fen
- side_to_move
- move_san
- move_uci
- phase

### engine_analysis
- id
- game_id
- ply_index
- eval_before
- eval_after
- delta_eval
- best_move
- played_move
- error_class
- candidate_lines_json
- depth
- created_at

### game_reports
- id
- game_id
- summary_text
- strengths_json
- weaknesses_json
- lessons_json
- training_recommendations_json
- created_at

### player_patterns
- id
- user_id
- sample_size
- strengths_json
- recurring_errors_json
- opening_profile_json
- strategic_profile_json
- updated_at

### opening_recommendations
- id
- user_id
- color_scope
- versus_move
- recommendation_json
- created_at

### training_plans
- id
- user_id
- plan_type
- duration_days
- plan_json
- created_at

### knowledge_sources
- id
- user_id
- title
- source_type
- file_path
- ingestion_status
- metadata_json
- created_at

### knowledge_chunks
- id
- source_id
- chunk_index
- content
- metadata_json
- embedding

### chat_threads
- id
- user_id
- title
- created_at

### chat_messages
- id
- thread_id
- role
- content
- metadata_json
- created_at

### jobs
- id
- job_type
- status
- payload_json
- result_json
- error_text
- created_at
- updated_at

---

## 12. API Taslağı

### Kullanıcı ve profil
- `POST /auth/signup`
- `POST /auth/login`
- `GET /me`
- `PUT /me/profile`

### PGN işlemleri
- `POST /pgn/upload`
- `GET /pgn/uploads/{id}`
- `POST /games/import`
- `GET /games/{id}`
- `GET /users/{id}/games`

### Oyun analizi
- `POST /games/{id}/analyze`
- `GET /games/{id}/report`
- `GET /games/{id}/critical-moments`

### Çoklu analiz
- `POST /users/{id}/pattern-analysis`
- `GET /users/{id}/player-profile`

### Açılış modülü
- `GET /users/{id}/opening-profile`
- `POST /users/{id}/opening-recommendations`

### Antrenman planı
- `POST /users/{id}/training-plan`
- `GET /users/{id}/training-plan/latest`

### Bilgi tabanı
- `POST /knowledge/upload`
- `GET /knowledge/sources`
- `POST /knowledge/reindex`

### Sohbet
- `POST /chat/threads`
- `POST /chat/threads/{id}/messages`
- `GET /chat/threads/{id}`

### Yönetici
- `GET /admin/jobs`
- `GET /admin/costs`
- `GET /admin/ingestion-status`

---

## 13. Prompt Mimarisi

### 13.1 Ana sistem promptu
```text
Sen, kişiselleştirilmiş bir satranç antrenörü ve oyun analiz uzmanısın.

Temel görevlerin:
1. Kullanıcının verdiği PGN oyunlarını analiz etmek.
2. Açılış, orta oyun ve oyun sonu aşamalarını ayrı ayrı incelemek.
3. Kullanıcının tekrar eden hatalarını tespit etmek.
4. Stratejik, taktiksel ve psikolojik eğilimleri ayırt etmek.
5. Kullanıcıya insan antrenör gibi, anlaşılır ve uygulanabilir geri bildirim vermek.
6. Gerekirse eklenen kaynaklardan destek almak.
7. Kaynağa dayalı öneriler verirken bunu belirtmek.
8. Belirsiz olduğunda kesin hüküm vermemek.
9. Kullanıcının seviyesine uygun anlatım kullanmak.
10. Sadece hamle değil, hamlenin fikrini açıklamak.
```

### 13.2 Tek oyun analiz promptu
```text
Aşağıda bir satranç oyununun PGN verisi var. Sen profesyonel bir satranç antrenörü gibi analiz yapacaksın.

Analiz hedefleri:
1. Oyunun açılış, orta oyun ve oyun sonu evrelerini ayır.
2. Açılışta repertuar uyumu ve teori sapmalarını incele.
3. Kritik konumları bul.
4. Kullanıcının yaptığı taktik, stratejik, plan ve hesaplama hatalarını ayır.
5. Yalnızca kötü hamle demekle yetinme; doğru fikri de açıkla.
6. Seviyeye uygun öğretici dil kullan.

Çıktı formatı:
1. Oyun özeti
2. Açılış değerlendirmesi
3. Kritik anlar
4. Tekrar eden hata sinyalleri
5. Bu oyundan çıkarılacak 3 ana ders
6. Bir sonraki oyunda uygulanacak 5 pratik kural
7. Antrenman önerisi

PGN:
{{PGN}}
```

### 13.3 Çoklu oyun örüntü promptu
```text
Aşağıda aynı oyuncuya ait birden fazla PGN oyunu bulunuyor. Bu oyunlardan tekrar eden örüntüleri ve gelişim alanlarını çıkar.

Hedef:
1. Oyuncunun tarzını tahmin et.
2. Açılış repertuarını çıkar.
3. En sık yaptığı hata türlerini bul.
4. Hataları açılış, orta oyun ve oyun sonu olarak sınıflandır.
5. Güçlü yönleri belirt.
6. Gelişim önceliği oluştur.
7. Kişisel antrenman planı çıkar.
```

### 13.4 Açılış koçu promptu
```text
Sen deneyimli bir satranç açılış koçusun. Kullanıcının PGN oyunları, tercih ettiği tarz ve mevcut repertuar bilgisine göre açılış önerileri yap.

Hedef:
1. Beyaz ve siyah repertuarı çıkar.
2. Sorunlu varyantları bul.
3. Tarza uygun açılış öner.
4. Her öneri için neden uygun olduğunu, ne kadar teori gerektirdiğini ve tipik planlarını açıkla.
5. Mevcut repertuarı tamamen çöpe atma; evrimsel geçiş öner.
```

### 13.5 Antrenman planı promptu
```text
Sen kişisel satranç antrenörüsün. Kullanıcının oyun analiz sonuçlarına göre gerçekçi ve uygulanabilir bir antrenman programı hazırla.

Girdiler:
- Oyun analiz özeti
- Tekrar eden hata kalıpları
- Açılış problemleri
- Haftalık süre
- Hedefler

Çıktı formatı:
1. Genel hedef
2. Öncelik sıralaması
3. Haftalık program
4. Her gün için süre, konu, amaç, görev ve başarı ölçütü
5. 2 haftalık kontrol noktası
6. 1 aylık değerlendirme kriterleri
```

### 13.6 RAG ingestion promptu
```text
Aşağıda bir satranç kaynağından alınmış metin bulunuyor. Bu içeriği daha sonra koçluk ve oyun analizi için kullanılabilecek yapılandırılmış bilgiye dönüştür.

Hedef:
- Temel fikirleri çıkar
- Açılış prensiplerini ayıkla
- Stratejik temaları belirle
- Taktik motifleri tespit et
- Oyun sonu ilkelerini çıkar
- Tipik hataları işaretle
- Uygun metadata üret
```

### 13.7 JSON çıktı promptu
```text
Aşağıdaki PGN analizini yalnızca JSON formatında üret.

Şema:
{
  "game_summary": "",
  "player_color": "white|black|unknown",
  "opening": {
    "name": "",
    "variation": "",
    "theory_exit_move": "",
    "opening_assessment": "",
    "recommended_focus": []
  },
  "critical_moments": [],
  "repeating_patterns": [],
  "strengths": [],
  "weaknesses": [],
  "training_recommendations": [],
  "opening_recommendations": [],
  "confidence_notes": []
}
```

---

## 14. JSON Şemaları

### 14.1 Tek oyun analiz çıktısı
```json
{
  "game_id": "",
  "player_color": "white",
  "opening": {
    "name": "Sicilian Defense",
    "variation": "Alapin Variation",
    "eco": "B22",
    "theory_exit_move": "6...Nf6",
    "assessment": "Kullanıcı açılış fikrini kısmen doğru uyguladı ancak merkez gerilimini erken çözdü."
  },
  "summary": "",
  "critical_moments": [
    {
      "move_number": 14,
      "phase": "middlegame",
      "issue_type": "plan",
      "what_happened": "",
      "why_it_matters": "",
      "better_idea": "",
      "training_tag": "piece_coordination"
    }
  ],
  "strengths": [],
  "weaknesses": [],
  "lessons": [],
  "next_game_rules": [],
  "training_recommendations": []
}
```

### 14.2 Oyuncu profil çıktısı
```json
{
  "user_id": "",
  "sample_size": 30,
  "estimated_style": ["aggressive", "tactical"],
  "opening_profile": {
    "as_white": [],
    "as_black_vs_e4": [],
    "as_black_vs_d4": []
  },
  "recurring_errors": [
    {
      "tag": "king_safety",
      "frequency": 0.43,
      "evidence_game_ids": []
    }
  ],
  "strengths": [],
  "development_priorities": [],
  "training_focus": []
}
```

### 14.3 Antrenman planı çıktısı
```json
{
  "user_id": "",
  "duration_days": 14,
  "weekly_minutes": 300,
  "priorities": [],
  "days": [
    {
      "day": "Monday",
      "duration_minutes": 45,
      "topic": "tactics",
      "goal": "",
      "tasks": [],
      "success_metric": ""
    }
  ],
  "checkpoint": "",
  "evaluation_criteria": []
}
```

---

## 15. RAG Tasarımı

### 15.1 Kaynak türleri
- Açılış kitapları
- Strateji kitapları
- Oyun sonu notları
- Ders notları
- Video transkriptleri
- Kullanıcının kendi analiz notları

### 15.2 Chunking stratejisi
- 400-900 token arası parçalar
- Satranç varyantları ve diyagram açıklamaları bozulmadan ayrılmalı
- Bölüm başlığı, konu etiketi, kaynak seviyesi metadata olarak tutulmalı

### 15.3 Metadata önerileri
- source_title
- source_type
- chapter
- opening_name
- topic_tags
- difficulty
- author
- page_range
- language

### 15.4 Retrieval politikası
- İlk olarak kullanıcıya ait içerikler
- Sonra yüksek güvenli satranç kaynakları
- Sonra genel referanslar

### 15.5 Cevaplama kuralları
- Kaynak dışı kesin bilgi üretme
- Çelişkili kaynaklarda bunu belirt
- Kullanıcıya “bu fikir şu kaynaktan destekleniyor” biçiminde açıklama ver

---

## 16. Hallucination Riskini Azaltma Kuralları

1. LLM hamle kalitesini tek başına belirlemesin, motor çıktısına dayansın.
2. Açılış ismi ve varyant tanımında ECO ve motor destekli sınıflandırma kullanılsın.
3. RAG sonucu yoksa “kaynak bulunamadı” diyebilsin.
4. Belirsizlik notları zorunlu alan olsun.
5. Her güçlü iddia için veri dayanağı aransın.
6. Tek oyundan geniş kişilik analizi yapılmasın.
7. Online kaynak kullanılırsa güven derecesi yazılsın.

---

## 17. Güvenlik, Gizlilik ve Sınırlar

- Kullanıcıya ait PGN ve kaynak dosyaları özel tutulmalı
- Çok kullanıcılı sistemde veri ayrımı zorunlu olmalı
- Dosya yüklemede zararlı içerik taraması yapılmalı
- API rate limit uygulanmalı
- Yetki kontrolü yapılmalı
- Sohbet geçmişi kullanıcı bazlı erişim kontrolüyle saklanmalı
- Silme talebi sonrası veri kaldırma mekanizması olmalı

---

## 18. Ölçümler ve KPI’lar

### Kullanım metrikleri
- Günlük aktif kullanıcı
- Analiz başına tamamlama oranı
- Haftalık geri dönen kullanıcı oranı
- Kullanıcı başına yüklenen oyun sayısı

### Kalite metrikleri
- Kullanıcı memnuniyet puanı
- Faydalı bulundu işaretleme oranı
- Koç cevaplarında tekrar kullanım oranı
- Analiz sonrası antrenman planı oluşturma oranı

### Öğrenme metrikleri
- Kullanıcının hata türü frekansındaki azalma
- Açılışta kötü çıkma oranının düşmesi
- Oyun sonu hata oranının düşmesi
- Hedeflenen çalışma planına uyum oranı

### Maliyet metrikleri
- Oyun başına motor maliyeti
- Sohbet başına LLM maliyeti
- Kaynak ingestion başına maliyet

---

## 19. Yol Haritası

### Faz 1: 0-6 hafta
- Kullanıcı sistemi
- PGN upload
- Tek oyun analizi
- Temel rapor ekranı
- Motor entegrasyonu

### Faz 2: 6-10 hafta
- Çoklu oyun örüntü analizi
- Basit oyuncu profili
- Temel antrenman planı
- Sohbet koçu

### Faz 3: 10-14 hafta
- Açılış koçu
- RAG ingestion
- Kaynaklı cevap üretimi
- Haftalık gelişim paneli

### Faz 4: 14+ hafta
- Platform entegrasyonları
- Öğrenci/antrenör sistemi
- Gelişmiş reperatuar görselleştirme
- Adaptif çalışma modları

---

## 20. Riskler ve Çözüm Önerileri

### Risk 1: LLM yanlış satranç yorumu yapar
**Çözüm:** Motoru otorite katmanı yap. LLM yalnızca açıklasın.

### Risk 2: Kaynaklar kalitesiz veya çelişkili olur
**Çözüm:** Kaynak puanlama ve whitelist sistemi kur.

### Risk 3: Analiz maliyeti artar
**Çözüm:** Derin analizi yalnızca seçili oyunlarda çalıştır. Cache kullan.

### Risk 4: Kullanıcıya çok fazla bilgi verilir
**Çözüm:** Varsayılan görünümde 3 ana ders ve 1 çalışma odağı sun.

### Risk 5: Çoklu oyun analizi yavaşlar
**Çözüm:** Batch pipeline ve kuyruk yapısı kur. Önce yüzeysel analiz, sonra derinleşme.

---

## 21. Geliştirici İçin Klasör Yapısı Önerisi

```text
/apps
  /web
  /api
/services
  /pgn-service
  /engine-service
  /coach-service
  /rag-service
  /scheduler-service
/packages
  /shared-types
  /prompt-library
  /db
  /utils
/infrastructure
  /docker
  /terraform
/docs
  product.md
  api.md
  prompts.md
```

---

## 22. Uygulama İçi Ekranlar

- Giriş / kayıt
- Dashboard
- PGN yükleme ekranı
- Tek oyun analiz ekranı
- Çoklu oyun profil ekranı
- Açılış koçu ekranı
- Antrenman planı ekranı
- Sohbet koçu ekranı
- Kaynak yönetim ekranı
- Yönetici paneli

---

## 23. Varsayılan Kullanıcı Deneyimi İlkeleri

1. Önce özet, sonra detay ver.
2. Her analiz sonunda en fazla 3 ana ders göster.
3. Çok uzun motor varyantlarını varsayılan olarak gizle.
4. Kullanıcıya seviyesine göre dil seçimi sun.
5. “Bu hafta ne çalışmalıyım?” gibi tek tık aksiyonlar ekle.
6. Açıklanabilirlik her zaman görünür olsun.

---

## 24. Sonuç

Bu ürün, satranç motoru, LLM koçluğu ve kaynak tabanlı bilgi sistemini birleştirerek sıradan analiz araçlarından ayrılır. Doğru kurgulanırsa kullanıcıya yalnızca analiz değil, gelişim sistemi sunar. En sağlıklı yaklaşım, ilk sürümde tek oyun analizi ve çoklu oyun örüntü çıkarımıyla başlamak; ardından açılış koçu ve RAG destekli bilgi tabanını eklemektir.

Bu dosya, hem ürün stratejisi hem teknik mimari hem de prompt tasarımı için temel belge olarak kullanılabilir.


---

## 25. MVP Geliştirici Backlog'u

### Sprint 1: Temel altyapı
Görevler:
- Repo oluşturma
- Monorepo veya servis mimarisi seçimi
- Docker geliştirme ortamı
- PostgreSQL kurulumu
- pgvector kurulumu
- Redis kurulumu
- Temel FastAPI projesi
- Next.js frontend başlangıcı

Çıktı:
- Çalışan boş API
- Çalışan frontend
- DB bağlantısı

---

### Sprint 2: Kullanıcı sistemi
Görevler:
- Kullanıcı kayıt/login
- JWT auth
- Kullanıcı profil tablosu
- Profil API
- Basit dashboard ekranı

API:
- POST /auth/signup
- POST /auth/login
- GET /me
- PUT /me/profile

---

### Sprint 3: PGN upload ve parse
Görevler:
- PGN upload endpoint
- Object storage entegrasyonu
- python-chess ile PGN parse
- games tablosuna kayıt
- positions tablosuna hamle yazma

API:
- POST /pgn/upload
- POST /games/import

Frontend:
- PGN yükleme ekranı
- Yükleme durumu

---

### Sprint 4: Motor analiz servisi
Görevler:
- Stockfish entegrasyonu
- Worker servisi
- Engine analysis pipeline
- Blunder detection
- Kritik hamle çıkarma

Tablolar:
- engine_analysis

API:
- POST /games/{id}/analyze

---

### Sprint 5: LLM oyun raporu
Görevler:
- Prompt library oluşturma
- Motor çıktısını LLM'e dönüştüren servis
- Game report üretimi
- JSON + metin rapor

Tablo:
- game_reports

API:
- GET /games/{id}/report

Frontend:
- Oyun analiz ekranı

---

### Sprint 6: Çoklu oyun analizi
Görevler:
- Pattern detection servisi
- Hata kategorileri
- Oyuncu profil çıkarımı

Tablo:
- player_patterns

API:
- POST /users/{id}/pattern-analysis
- GET /users/{id}/player-profile

Frontend:
- Oyuncu gelişim ekranı

---

### Sprint 7: Antrenman planı
Görevler:
- Training plan generator
- JSON plan üretimi
- Plan görüntüleme ekranı

Tablo:
- training_plans

API:
- POST /users/{id}/training-plan

---

### Sprint 8: Sohbet koçu
Görevler:
- Chat thread sistemi
- LLM chat endpoint
- Kullanıcı oyun verisini bağlama

Tablolar:
- chat_threads
- chat_messages

API:
- POST /chat/threads
- POST /chat/messages

Frontend:
- Chat koçu ekranı

---

## 26. İlk Kod İskeleti

### Backend klasör yapısı

```
backend/
  app/
    main.py
    config.py

    api/
      auth_routes.py
      games_routes.py
      analysis_routes.py
      training_routes.py
      chat_routes.py

    services/
      pgn_service.py
      engine_service.py
      analysis_service.py
      training_service.py
      rag_service.py

    prompts/
      game_analysis_prompt.txt
      multi_game_prompt.txt
      training_prompt.txt

    models/
      user.py
      game.py
      position.py
      engine_analysis.py

    workers/
      engine_worker.py

    db/
      session.py
      migrations/
```

---

### Frontend klasör yapısı

```
frontend/

  app/
    dashboard/
    upload/
    game/[id]/
    profile/
    training/
    chat/

  components/
    GameBoard
    GameTimeline
    MistakeList
    TrainingPlan

  lib/
    api.ts
    auth.ts
```

---

## 27. MVP Kullanıcı Akışı

1 Kullanıcı kayıt olur

2 Dashboard açılır

3 Kullanıcı PGN yükler

4 Sistem oyunu analiz eder

5 Kullanıcı analiz raporunu görür

6 Kullanıcı 20 oyun yükler

7 Sistem oyuncu profilini çıkarır

8 Kullanıcı "Ne çalışmalıyım" butonuna basar

9 Sistem antrenman planı üretir

10 Kullanıcı koçla sohbet eder

---

## 28. İlk Versiyon İçin Önerilen Özellik Sınırı

İlk sürümde şunları yapma:

- canlı oyun önerileri
- gerçek zamanlı engine overlay
- çok gelişmiş açılış ağacı
- otomatik video analiz
- AI hamle üretimi

İlk sürümün amacı:

**PGN yükle → analiz → tekrar eden hatalar → çalışma planı**

---

## 29. Gelecek AI Özellikleri

Sonraki sürümlerde eklenebilecek güçlü özellikler:

- otomatik taktik set üretici
- pozisyon tabanlı quiz üretici
- repertuar ağaç görselleştirme
- model oyun önerici
- zayıf piyon yapısı tespit sistemi
- oyun sonu drill üretici

---

## 30. Gerçekçi Geliştirme Süresi

Tek geliştirici için yaklaşık süre:

MVP:

8 – 12 hafta

Beta ürün:

4 – 6 ay

Tam ürün:

9 – 12 ay

---

Gerçekçi konuşmak gerekirse satranç tarafı zor değil. Zor olan şey **iyi bir koç gibi konuşan AI katmanı** ve **kullanıcıya gerçekten gelişim hissi veren analizler üretmek**. Onu iyi kurarsan bu proje sıradan bir "PGN analiz aracı" olmaktan çıkıp ciddi bir ürün olur.


---

## 31. Satranç Analiz Katmanı Tasarımı (Flutter + Mevcut Open Source Motor)

Bu projede satranç motorunu sıfırdan yazmak gereksizdir. Zaten insanlık aynı taşı yıllardır aynı karelere sürüyor, tekrar motor yazmak sadece zaman kaybı olur. Bu yüzden uygulama, **mevcut open source bir satranç motorunu** entegre eder ve kendi tarafında yalnızca:

- PGN işleme
- hamle akışı
- motorla haberleşme
- analiz sonuçlarını görselleştirme
- hata sınıflandırma
- kullanıcıya öğretici sunum

katmanlarını geliştirir.

Bu yeni yaklaşımda uygulama:
- **Flutter** ile yazılır
- **masaüstü (Windows, macOS, Linux)** ve **mobil (Android, iOS)** platformlarda çalışır
- **tamamen offline** çalışır
- satranç tahtası için **chessground** kullanır
- analiz için **Stockfish** kullanır

---

## 32. Güncellenmiş Teknik Yaklaşım

Yeni mimaride üç temel katman vardır:

1. **UI katmanı (Flutter)**
   - satranç tahtası
   - hamle listesi
   - analiz paneli
   - centipawn grafiği
   - PGN yükleme ve dışa aktarma

2. **Oyun mantığı katmanı**
   - FEN/PGN işleme
   - hamle doğrulama
   - oyun durumu
   - varyant gezinme
   - hata etiketleme

3. **Motor entegrasyon katmanı**
   - mobilde FFI tabanlı Stockfish
   - masaüstünde process spawn ile Stockfish
   - UCI komutları
   - info satırı parse etme
   - bestmove ve MultiPV okuma

Bu modelde analiz motorunun satranç zekâsı Stockfish’ten gelir; uygulamanın asıl değeri ise bunu kullanıcıya iyi sunmasındadır.

---

## 33. Flutter Uygulama Hedefi

Uygulama türü:

**Flutter ile masaüstü + mobil uyumlu satranç oyunu analiz uygulaması**

Temel özellikler:
- Kullanıcı PGN yükleyebilsin
- Kullanıcı tahtada elle hamle yapabilsin
- chessground ile interaktif satranç tahtası gösterilsin
- Stockfish ile her hamle sonrası analiz yapılsın
- Değerlendirme puanı cp/mate olarak gösterilsin
- MultiPV 3 varyant gösterilsin
- Centipawn kaybı grafiği çizilsin
- Blunder / mistake / inaccuracy renklendirilsin
- Açılış adı gösterilsin
- Uygulama internet gerektirmeden çalışsın

---

## 34. Önerilen Flutter Paketleri

Temel paketler:

- `dartchess ^0.4.0` veya güncel uyumlu alternatif
- `chessground ^3.x.x` veya güncel sürüm
- `stockfish ^1.8.x` mobil FFI entegrasyonu için
- `flutter_riverpod` veya `provider` durum yönetimi için
- `fl_chart` grafik için
- `file_picker` PGN yükleme için
- `path_provider` yerel dosya erişimi için
- `flutter/services.dart` asset erişimi için

---

## 35. Önerilen Proje Yapısı

```text
lib/
  main.dart

  app/
    app.dart
    routes.dart
    theme.dart

  core/
    constants/
      engine_constants.dart
    errors/
      app_exceptions.dart
    utils/
      fen_utils.dart
      pgn_utils.dart
      score_utils.dart

  data/
    models/
      analysis_line.dart
      engine_info.dart
      move_annotation.dart
      opening_info.dart
      game_state_model.dart
    repositories/
      opening_repository.dart
      pgn_repository.dart

  domain/
    entities/
      analysis_result.dart
      engine_score.dart
      played_move.dart
    services/
      analysis_classifier.dart
      centipawn_loss_service.dart

  engine/
    chess_engine.dart
    mobile_stockfish.dart
    desktop_stockfish.dart
    uci_parser.dart

  features/
    home/
      presentation/
        pages/
          my_home_page.dart
        widgets/
          pgn_loader.dart
          board_controls.dart
    analysis/
      presentation/
        pages/
          analysis_page.dart
        widgets/
          analysis_panel.dart
          move_list.dart
          eval_graph.dart
          opening_header.dart
          variation_list.dart
      providers/
        analysis_provider.dart
        board_provider.dart

  shared/
    widgets/
      app_scaffold.dart
      loading_view.dart
      error_view.dart
```

Bu yapı özellikle iki şeyi temiz tutar:
- motor entegrasyonu
- UI/analiz mantığı ayrımı

---

## 36. Motor Entegrasyon Stratejisi

### Mobil
Mobil platformlarda Stockfish entegrasyonu için:
- `stockfish` paketi
- FFI tabanlı motor çağrısı
- asset veya bundled binary kullanımı

### Masaüstü
Masaüstünde:
- platforma uygun Stockfish binary dağıtılır
- `Process.start()` ile başlatılır
- stdin/stdout üzerinden UCI haberleşmesi yapılır

### Ortak sözleşme
Her iki platform aynı arabirimi kullanır:
- `start()`
- `stop()`
- `setPosition(fen, moves)`
- `analyze(depth, multipv)`
- `bestMove()`

Bu nedenle ortak bir `abstract ChessEngine` sınıfı gereklidir.

---

## 37. chess_engine.dart Tasarım İlkesi

Bu dosya uygulamanın motor sözleşmesini tanımlar.

Temel görevler:
- motor yaşam döngüsü
- UCI init
- pozisyon yükleme
- analiz isteme
- çıktı stream’i sağlama

Örnek soyutlama:

```dart
abstract class ChessEngine {
  Future<void> start();
  Future<void> stop();
  Future<void> newGame();
  Future<void> setPosition({String? fen, List<String> moves = const []});
  Future<void> analyze({int depth = 18, int multiPv = 3});
  Stream<EngineInfo> get infoStream;
  Stream<String> get rawStream;
  bool get isRunning;
}
```

---

## 38. MobileStockfish ve DesktopStockfish

### MobileStockfish
Görevleri:
- FFI motor başlatma
- UCI komut gönderme
- info satırlarını okumak
- lifecycle yönetimi

### DesktopStockfish
Görevleri:
- platforma uygun Stockfish binary bulmak
- process spawn etmek
- stdout parse etmek
- kapanış ve hata yönetimi yapmak

İki implementasyon da aynı `ChessEngine` sözleşmesine uymalıdır.

---

## 39. UCI Komut Akışı

Başlangıç akışı:

```text
uci
isready
ucinewgame
position startpos
setoption name MultiPV value 3
go depth 18
```

Özel FEN için:

```text
position fen <FEN>
go depth 18
```

Hamlelerle pozisyon kurmak için:

```text
position startpos moves e2e4 e7e5 g1f3
```

UCI parse edilmesi gereken satırlar:
- `info depth ... score cp ... pv ...`
- `info depth ... score mate ... pv ...`
- `bestmove ...`

---

## 40. UCI Çıktı Parse Mantığı

Parse edilmesi gereken temel alanlar:
- depth
- seldepth
- multipv
- score cp
- score mate
- nodes
- nps
- pv

Örnek satır:

```text
info depth 18 seldepth 28 multipv 1 score cp 34 nodes 123456 nps 500000 pv e2e4 e7e5 g1f3
```

Bundan üretilecek model:

```dart
class AnalysisLine {
  final int multiPv;
  final int depth;
  final int? centipawns;
  final int? mate;
  final List<String> pv;
}
```

---

## 41. Her Hamle Sonrası Otomatik Analiz

Analiz akışı:

1. Kullanıcı hamle yapar
2. `dartchess` ile oyun durumu güncellenir
3. Yeni FEN hesaplanır
4. Motor pozisyonu alır
5. `go depth 18` çağrılır
6. MultiPV 3 bilgi satırları toplanır
7. Ekranda en iyi 3 varyant gösterilir
8. Hamleye ait centipawn kaybı hesaplanır
9. Hamle sınıfı belirlenir

Bu analiz senkron yapılmak zorunda değildir. UI donmasın diye provider veya isolate kontrollü yapı tercih edilir.

---

## 42. Centipawn Kaybı ve Hata Sınıflandırma

Bir hamle için centipawn kaybı şöyle hesaplanır:

```text
CPL = best_eval_before_move - played_eval_before_move
```

Pratik etiketler:
- `0-30` iyi hamle
- `31-80` küçük kusur
- `81-150` inaccuracy
- `151-300` mistake
- `301+` blunder

UI renklendirme:
- inaccuracy → sarı
- mistake → turuncu
- blunder → kırmızı

Bu eşikler ayarlanabilir olmalı çünkü blitz oyuncusuyla klasik oyuncunun acı eşiği aynı değil.

---

## 43. Açılış Adı Gösterme

Açılış tanıma için isteğe bağlı yerel veritabanı kullanılabilir.

Yöntem:
- ilk hamle dizileri JSON veya SQLite içinde tutulur
- yapılan hamlelerin en uzun ön-ek eşleşmesi aranır
- örneğin `e4 e5 Nf3 Nc6 Bc4` → Italian Game

Bu modül tamamen offline çalışır.

---

## 44. AnalysisPage Görevleri

`AnalysisPage` şu alanları içermelidir:
- chessground tabanı tahta
- hamle listesi
- anlık eval göstergesi
- en iyi 3 varyant
- CPL grafiği
- açılış adı
- işaretlenmiş hamle listesi
- PGN içe/dışa aktarma düğmeleri

Temel widget bölümleri:
- `OpeningHeader`
- `BoardSection`
- `VariationList`
- `MoveList`
- `EvalGraph`
- `EnginePanel`

---

## 45. MyHomePage Görevleri

`MyHomePage` başlangıç ekranıdır.

Görevleri:
- yeni analiz başlat
- PGN seç
- son analizleri listele
- başlangıç pozisyonu analizi test et

Ayrıca kullanıcıyı `AnalysisPage` ekranına yönlendiren giriş noktasıdır.

---

## 46. Durum Yönetimi

State yönetimi için `flutter_riverpod` önerilir.

Temel provider’lar:
- `chessEngineProvider`
- `boardStateProvider`
- `analysisProvider`
- `pgnImportProvider`
- `openingProvider`

Bu ayrım sayesinde motor çıktısı, tahta durumu ve grafik verisi birbirine yapışmaz. Yazılımda bu nadir görülen bir nimet olur.

---

## 47. Offline Çalışma İlkesi

Uygulama internet gerektirmemelidir.

Bunun için:
- Stockfish binary uygulama paketine dahil edilir
- açılış verisi local asset veya SQLite olarak saklanır
- PGN dosyaları yerelde okunur
- analiz verileri istenirse Hive/SQLite ile cihazda saklanır

---

## 48. Flutter Tabanlı Uygulama İçin Nihai Geliştirici Promptu

Bu bölüm, projeyi başka bir yapay zekâ geliştirici ajanına yaptırmak için kullanılacak **nihai ve tek parça promptu** içerir. Bu prompt doğrudan Gemini, GPT, Claude veya benzeri kod üreten modellerle kullanılabilir.

Aşağıdaki metin değiştirilmeden kullanılabilir.

```text
Sen deneyimli bir Flutter geliştiricisisin. Masaüstü (Windows, macOS, Linux) ve mobil (Android, iOS) platformlarda çalışacak bir satranç oyunu analiz uygulaması yazmamı istiyorum.

Uygulamanın amacı:
Kullanıcının satranç oyunlarını analiz edebileceği, PGN yükleyebileceği ve Stockfish motoru ile hamle analizleri görebileceği tamamen offline çalışan bir analiz uygulaması yapmak.

Uygulamanın ana özellikleri:

- Kullanıcı PGN dosyası yükleyebilmeli
- Kullanıcı tahtada manuel hamle yapabilmeli
- chessground paketi ile Lichess tarzı interaktif satranç tahtası
- Stockfish motor entegrasyonu
- Mobilde FFI tabanlı Stockfish
- Masaüstünde process spawn ile Stockfish
- Her hamle sonrası otomatik analiz
- En iyi hamle gösterimi
- Değerlendirme puanı (centipawn veya mate)
- MultiPV 3 varyant
- Centipawn loss grafiği
- Blunder / mistake / inaccuracy işaretleme
- Açılış adı gösterme (opsiyonel açılış veritabanı)
- Tamamen offline çalışma

Kullanılacak Flutter paketleri:

- dartchess ^0.4.0 veya güncel sürüm
- chessground (en güncel sürüm)
- stockfish ^1.8.x
- flutter_riverpod
- fl_chart
- file_picker

Uygulama mimarisi şu katmanlara ayrılmalı:

1. UI katmanı
2. oyun mantığı katmanı
3. motor entegrasyon katmanı

Motor entegrasyon katmanı Stockfish ile UCI protokolü üzerinden konuşmalı.

Yapman gerekenler:

1. Flutter proje klasör yapısını anlat
2. lib klasör yapısını detaylı ver
3. chess_engine.dart dosyasında abstract ChessEngine sınıfını yaz
4. MobileStockfish implementasyonu yaz (FFI kullanarak)
5. DesktopStockfish implementasyonu yaz (Process.start kullanarak)
6. UCI komut gönderme ve parse etme mantığını göster
7. MyHomePage ekranını yaz
8. AnalysisPage ekranını yaz
9. chessground ile satranç tahtasını bağla
10. fl_chart ile centipawn grafiğini oluştur
11. başlangıç pozisyonunda depth 18 analiz yaptır
12. MultiPV 3 varyant göster

Kod yazım kuralları:

- Kod temiz ve modüler olmalı
- Türkçe yorum kullanılmalı
- Hata yönetimi olmalı
- Platform ayrımları net yapılmalı
- Kod parçaları eksik bırakılmamalı

Çıktı formatı:

1. Önce proje mimarisini anlat
2. Sonra klasör yapısını ver
3. Sonra en kritik dosyaları tam kod olarak yaz:

- chess_engine.dart
- mobile_stockfish.dart
- desktop_stockfish.dart
- analysis_page.dart
- my_home_page.dart

Kodları eksiksiz yaz ve açıklamalar ekle.
```

Bu prompt projenin Flutter tabanlı versiyonunu başka bir yapay zekâya üretmek için kullanılacak resmi geliştirme istemidir.

---

## 49. Bu Bölüm İçin Güncellenmiş Uygulama İstemleri

Aşağıdaki istem, Flutter tabanlı sürüm için doğrudan geliştirici LLM’e verilebilir:

```text
Sen deneyimli bir Flutter geliştiricisisin. Masaüstü (Windows, macOS, Linux) ve mobil (Android, iOS) platformlarda çalışacak bir satranç oyunu analiz uygulaması yazmamı istiyorum.

Uygulamanın ana özellikleri şunlar olsun:
- Kullanıcı PGN yükleyebilsin veya elle hamle yapabilsin
- chessground paketi ile interaktif, güzel bir satranç tahtası (Lichess tarzı)
- Stockfish motoru entegrasyonu (mobil için FFI + stockfish paketi, masaüstü için process spawn)
- Her hamle sonrası otomatik analiz (en iyi hamle, değerlendirme puanı cp/mate, multiPV 3 varyant)
- Centipawn kaybı grafiği (her hamle sonrası değerlendirme farkı)
- Blunder / mistake / inaccuracy renklendirme ve işaretleme
- Açılış adı gösterme (isteğe bağlı açılış veritabanı)
- Tamamen offline çalışsın (internet gerektirmesin)

Kullanılan paketler:
- dartchess ^0.4.0 veya chess ^x.x.x
- chessground ^3.x.x veya en güncel sürüm
- stockfish ^1.8.x (mobil FFI için)
- flutter_riverpod veya provider (state yönetimi)
- fl_chart (grafik için)
- file_picker (PGN yüklemek için)

Yapman gerekenler:
1. Proje yapısını anlat (lib/ klasörleri nasıl olmalı)
2. chess_engine.dart dosyasında abstract ChessEngine sınıfı + MobileStockfish ve DesktopStockfish implementasyonlarını yaz
3. Ana ekranı (MyHomePage) ve analiz ekranını (AnalysisPage) kodla
4. Stockfish'i başlatma, UCI komutları gönderme ve çıktıları parse etme mantığını göster
5. Örnek olarak başlangıç pozisyonunda depth 18 analiz yaptır ve sonucu ekranda göster
6. Kodları temiz, yorumlu ve hata yönetimi içeren şekilde yaz

Lütfen adım adım ilerle ve önce proje yapısını, sonra en kritik dosyaları (chess_engine.dart, analysis_page.dart) tam kod olarak ver. Türkçe yorum kullanabilirsin.
```

---

## 49. Opening Intelligence Engine (Açılış Zekâ Motoru)

Bu modül kullanıcının gerçek açılış repertuarını otomatik çıkaran ve geliştiren sistemdir. Amaç sadece açılış adını söylemek değil, oyuncunun **hangi yapıları gerçekten oynadığını ve nerelerde dağıldığını** bulmaktır.

Bu motor 4 ana aşamadan oluşur:

1. Açılış sınıflandırma
2. Repertuar çıkarma
3. Teori sapma analizi
4. Repertuar geliştirme önerisi

---

## 50. Açılış Sınıflandırma

Her oyun için açılış şu kaynaklarla belirlenir:

- ECO kodu
- hamle dizisi eşleşmesi
- varyant ağacı

Algoritma:

```
input: first_moves

for opening in ECO_database:
    score = longest_prefix_match(first_moves)

select opening with max(score)
```

Çıktı:

```
opening_name
variation_name
ECO
move_depth
```

---

## 51. Repertuar Çıkarma

Oyuncunun son N oyununa bakılır.

Örnek veri:

```
White

Italian Game 35%
London System 25%
Queens Gambit 20%
Other 20%

Black vs e4

Caro-Kann 40%
Sicilian 30%
French 15%
Other 15%
```

Bu verilerden **repertuar ağacı** oluşturulur.

---

## 52. Repertuar Ağacı

Her açılış bir varyant ağacı olarak saklanır.

Örnek:

```
1 e4
  e5
    Nf3
      Nc6
        Bc4 (Italian)

1 e4
  c5
    Nf3
      d6
        d4 (Najdorf path)
```

Ağaç düğümleri:

- move
- frequency
- success_rate
- eval_avg

---

## 53. Teori Sapma Analizi

Oyuncunun teori dışına çıktığı hamleler bulunur.

Algoritma:

```
if move not in theory_book:
   mark_theory_exit()
```

Çıktı:

- theory_exit_move
- deviation_type
- consequence

---

## 54. Açılış Performans Analizi

Her varyant için hesaplanır:

- win rate
- draw rate
- loss rate
- average eval after opening

Örnek:

```
Caro-Kann

win_rate: 48%
loss_rate: 37%
opening_eval: +0.1
```

---

## 55. Açılış Sorun Tespiti

Aşağıdaki sinyaller sorun göstergesidir:

- opening_eval < -0.5
- erken blunder
- teori çıkışı çok erken

---

## 56. Repertuar Boşlukları

Bazı oyuncular aynı açılışın farklı varyantlarına hazırlıksız yakalanır.

Örnek:

```
Sicilian oynuyor

ama

Alapin
Grand Prix
Closed Sicilian

karşısında veri yok
```

Bu "repertuar boşluğu" olarak işaretlenir.

---

## 57. Açılış Tarz Analizi

Tarz çıkarımı sinyalleri:

Taktik oyuncu

- Sicilian
- King's Indian
- Vienna

Pozisyonel oyuncu

- Caro-Kann
- Slav
- London

Bu sinyaller oyuncu profilini güçlendirir.

---

## 58. Açılış Öneri Motoru

Açılış önerileri şu kriterlerle üretilir:

1. oyuncu tarzı
2. hata türleri
3. zaman kontrolü
4. teori toleransı

Örnek çıktı:

```
Recommended openings:

White

Italian Game
Reason: düşük teori + aktif taş oyunu

Black vs e4

Caro-Kann
Reason: sağlam yapı + düşük taktik kaos
```

---

## 59. Repertuar Öğrenme Planı

Her açılış için çalışma planı:

```
week1
model games

week2
key structures

week3
typical tactics

week4
practice games
```

---

## 60. Açılış Analiz Çıktı Modeli

```
OpeningProfile

main_openings
variations
success_rates
theory_exit_points
repertoire_gaps
recommended_openings
study_plan
```

---

Bu modül uygulamayı sıradan bir analiz aracından çıkarıp gerçek anlamda **kişisel satranç koçuna** dönüştürür.


---

## 61. Puzzle Generation Engine (Otomatik Taktik Üretim Sistemi)

Bu modül kullanıcının kendi oyunlarından ve analiz edilen pozisyonlardan otomatik taktik egzersizleri üretir. Amaç rastgele puzzle sunmak değil, **oyuncunun gerçekten kaçırdığı motifleri çalıştırmaktır.**

Ana hedefler:

- Kaçırılmış taktik fırsatları bulmak
- Bu pozisyonlardan puzzle üretmek
- Zorluk seviyesini oyuncuya göre ayarlamak
- Tekrar eden motifleri çalıştırmak

---

## 62. Puzzle Kaynakları

Puzzle üretimi için üç ana kaynak kullanılır:

1. Kullanıcının kendi oyunları
2. Motor analizinde bulunan taktik fırsatlar
3. Gerekirse genel puzzle veritabanı

Öncelik sırası:

1 → kullanıcının oyunları

2 → benzer motifler

3 → genel puzzle bankası

---

## 63. Taktik Pozisyon Tespiti

Bir pozisyon puzzle adayı sayılır eğer:

- motor en iyi hamleyi oynanan hamleden çok farklı değerlendiriyorsa
- kazanç varyantı bulunuyorsa
- forced sequence varsa

Algoritma:

```
if best_eval - played_eval > threshold:
   mark_tactic_position()
```

---

## 64. Puzzle Oluşturma

Bir puzzle şu bilgilerle oluşturulur:

```
Puzzle

fen
side_to_move
solution_moves
motif_tags
difficulty
source_game
```

---

## 65. Taktik Motif Etiketleme

Motor varyantları incelenerek motifler çıkarılır.

Örnek motifler:

- fork
- pin
- skewer
- discovered_attack
- double_attack
- back_rank_mate
- deflection
- attraction
- clearance
- sacrifice

Etiketleme LLM veya pattern heuristics ile yapılabilir.

---

## 66. Zorluk Seviyesi Hesaplama

Zorluk şu faktörlere göre hesaplanır:

- çözüm hamle sayısı
- zorunlu varyant uzunluğu
- materyal karmaşıklığı
- eval swing

Örnek:

```
difficulty_score =
   solution_depth
 + branching_factor
 + eval_change
```

---

## 67. Kişisel Puzzle Setleri

Sistem oyuncunun zayıf motiflerine göre set üretir.

Örnek:

```
user weaknesses

pins
forks
back rank
```

Üretilen set:

```
20 puzzles

8 forks
7 pins
5 back rank
```

---

## 68. Puzzle Çözüm İzleme

Her puzzle çözümü kaydedilir.

Veriler:

- çözüm süresi
- doğru / yanlış
- ipucu kullanımı

Tablo:

```
puzzle_attempts

user_id
puzzle_id
correct
time_seconds
hints_used
```

---

## 69. Adaptif Öğrenme

Sistem zorluk seviyesini ayarlar.

Kurallar:

```
if success_rate > 80%:
   difficulty++

if success_rate < 50%:
   difficulty--
```

---

## 70. Puzzle Çalışma Modları

Uygulama içinde farklı modlar olabilir:

1. Günlük puzzle
2. Kişisel zayıflık seti
3. Açılış taktikleri
4. Oyun sonu taktikleri
5. Blitz puzzle

---

## 71. Puzzle Veri Modeli

```
puzzles

id
fen
solution_moves
motif_tags
difficulty
source_game
created_at
```

---

## 72. Puzzle Öğrenme Analizi

Kullanıcının gelişimi izlenir.

Örnek metrikler:

- motif başarı oranı
- ortalama çözüm süresi
- hata oranı

---

## 73. LLM Puzzle Açıklaması

Puzzle çözüldükten sonra LLM açıklama üretir.

Amaç:

- hamle fikrini anlatmak
- motifin nasıl tanınacağını öğretmek

Örnek açıklama:

"Bu pozisyonda siyah şahın savunması zayıf. Atın f7 karesi üzerinden yaptığı çatal hem şahı hem kaleyi hedef alıyor. Bu tip konumlarda merkezdeki atlar genellikle iki taş birden tehdit edebilir."

---

## 74. Gelecek Puzzle Geliştirmeleri

İleri sürümlerde eklenebilir:

- puzzle rating sistemi
- puzzle leaderboard
- turnuva hazırlık puzzle setleri
- AI motif classifier
- otomatik puzzle kitapları

---

Bu sistem sayesinde uygulama yalnızca analiz yapan bir araç olmaktan çıkar ve kullanıcıya **aktif satranç antrenmanı** sunar.


---

## 75. Progress Intelligence System (Gelişim Zekâ Sistemi)

Bu modül kullanıcının satranç gelişimini zaman içinde ölçer ve analiz eder. Amaç yalnızca oyun analiz etmek değil, **oyuncunun gerçekten gelişip gelişmediğini gösterebilmektir.**

Bu sistem şu sorulara cevap verir:

- Oyuncu gerçekten daha iyi oynuyor mu?
- Hangi hata türleri azaldı?
- Hangi alanlar hâlâ problem?
- Hangi çalışmalar gerçekten işe yarıyor?

---

## 76. Temel Ölçüm Alanları

Sistem oyuncunun gelişimini birkaç ana metrik üzerinden ölçer:

1. Ortalama hata oranı
2. Blunder oranı
3. Açılış sonrası eval ortalaması
4. Taktik başarı oranı
5. Oyun sonu hata oranı
6. Ortalama oyun doğruluğu

Örnek metrik çıktısı:

```
accuracy_avg = 78%
blunder_rate = 0.9 per game
opening_eval = -0.15
```

---

## 77. Hata Azalma Analizi

Her hata kategorisi zaman içinde izlenir.

Örnek:

```
month1
king_safety_errors = 12

month3
king_safety_errors = 4
```

Bu veriler gelişim grafiğine dönüştürülür.

---

## 78. Oyun Kalitesi Skoru

Her oyun için bir kalite skoru hesaplanır.

Örnek formül:

```
quality_score =
  (1 - blunder_rate) * 0.4
+ (accuracy) * 0.4
+ (opening_eval_score) * 0.2
```

---

## 79. Gelişim Grafikleri

Dashboard'da gösterilecek grafikler:

- rating history
- accuracy trend
- blunder trend
- opening performance
- puzzle success rate

---

## 80. Gelişim Tahmini

Basit regresyon ile gelişim tahmini yapılabilir.

Örnek:

```
predicted_rating_3_month = 1620
```

Bu tahmin şu verilere dayanır:

- son oyun kalitesi
- puzzle başarısı
- çalışma sıklığı

---

## 81. Öğrenme Etkinliği Analizi

Sistem hangi çalışmaların etkili olduğunu analiz eder.

Örnek:

```
puzzle_training → tactics improved 18%
opening_training → opening_eval improved 0.3
```

---

## 82. Haftalık Gelişim Raporu

Kullanıcıya otomatik rapor gönderilebilir.

Örnek:

```
This week:

Games played: 18
Blunders reduced: -23%
Opening improvement: +0.2 eval
Puzzle success: 71%
```

---

## 83. AI Koç Geri Bildirimi

LLM haftalık koç yorumu üretir.

Örnek:

"Bu hafta özellikle açılış sonrası konumlarda daha dengeli çıktın. Ancak orta oyunda taş koordinasyonu hâlâ sorun yaratıyor. Önümüzdeki hafta merkez kontrolü temalı çalışmalar öneriyorum."

---

## 84. Gelişim Veri Modeli

```
progress_metrics

user_id
date
accuracy_avg
blunder_rate
opening_eval
puzzle_success
quality_score
```

---

## 85. Uzun Vadeli Gelişim Takibi

Sistem şu dönemleri analiz eder:

- son 7 gün
- son 30 gün
- son 90 gün

Bu dönemler oyuncunun gelişim trendini gösterir.

---

## 86. Koçluk Karar Sistemi

AI koç şu kuralları kullanabilir:

```
if blunder_rate rising:
   increase tactics training

if opening_eval < -0.3:
   recommend opening study

if endgame_errors high:
   add endgame drills
```

---

## 87. Gelişim Motoru Çıktısı

```
ProgressReport

strength_trends
weakness_trends
rating_prediction
training_effectiveness
next_focus
```

---

Bu modül sayesinde sistem yalnızca analiz yapan bir araç olmaktan çıkar ve oyuncunun gelişimini takip eden **uzun vadeli satranç antrenman platformuna** dönüşür.


---

## 88. Stockfish Flutter Entegrasyonu İçin Özel Teknik Prompt

Bu bölüm, projeyi başka bir yapay zekâya yaptırırken özellikle en sorunlu alan olan **Stockfish entegrasyonu** için kullanılacak özel promptu içerir. Amaç, genel uygulama promptundan ayrı olarak yalnızca motor entegrasyonu problemini çözdürmektir.

Aşağıdaki prompt doğrudan kullanılabilir.

```text
Sen Flutter, Dart FFI, platform entegrasyonu ve UCI protokolü konusunda deneyimli bir geliştiricisin.

Flutter ile geliştirdiğim satranç analiz uygulamasında Stockfish motorunu hem mobil hem masaüstü platformlarda çalıştırmak istiyorum.

Hedef platformlar:
- Android
- iOS
- Windows
- macOS
- Linux

İstediğim mimari:
- Mobilde Stockfish entegrasyonu FFI veya stockfish paketi üzerinden çalışsın
- Masaüstünde platforma uygun Stockfish binary dosyası Process.start ile başlatılsın
- UCI protokolü üzerinden motorla haberleşilsin
- Uygulama tamamen offline çalışsın

İstediğim özellikler:
- Motoru başlatma ve kapatma
- `uci`, `isready`, `ucinewgame`, `position`, `go depth`, `stop`, `quit` komutlarını doğru gönderme
- stdout ve stderr dinleme
- UCI info satırlarını parse etme
- `score cp`, `score mate`, `multipv`, `pv`, `depth`, `nodes`, `nps` alanlarını yakalama
- bestmove bilgisini ayrıştırma
- Stream tabanlı temiz bir Dart API oluşturma
- Hata yönetimi ekleme
- Platform bazlı binary konumlama ve asset packaging mantığını anlatma

Benden beklediğim çıktı:

1. Flutter projesinde Stockfish entegrasyonu için en doğru yaklaşımı açıkla
2. Mobil ve masaüstü için ayrı stratejileri karşılaştır
3. `abstract ChessEngine` tasarımını yaz
4. `MobileStockfish` sınıfını yaz
5. `DesktopStockfish` sınıfını yaz
6. UCI parser yardımcı sınıfını yaz
7. Başlangıç pozisyonunda `go depth 18` çalıştıran örnek kullanım ver
8. Android, iOS, Windows, macOS, Linux için binary yerleşimi ve paketleme notlarını yaz
9. Olası sorunları ve çözümlerini yaz

Kod yazım kuralları:
- Kod eksik bırakılmasın
- Dart kodu temiz, modüler ve yorumlu olsun
- Türkçe yorum kullan
- Stream ve async yapılarını doğru kullan
- Hata durumlarında uygulama çökmesin
- Platform kontrolü net olsun

Çıktı sırası:
1. Önce teknik yaklaşım
2. Sonra platform bazlı notlar
3. Sonra tam kod dosyaları
4. Sonra örnek kullanım
5. Son olarak hata senaryoları ve çözüm önerileri
```

### Bu özel prompt ne zaman kullanılmalı?

Aşağıdaki durumlarda genel prompttan ayrı olarak kullanılmalıdır:
- Stockfish entegrasyonu çalışmıyorsa
- Mobilde FFI sorunu çıkıyorsa
- Masaüstünde binary başlatılamıyorsa
- UCI parse akışı bozuksa
- MultiPV satırları düzgün toplanmıyorsa

### Beklenen çıktı dosyaları

Bu prompttan özellikle şu dosyalar ürettirilmelidir:
- `lib/engine/chess_engine.dart`
- `lib/engine/mobile_stockfish.dart`
- `lib/engine/desktop_stockfish.dart`
- `lib/engine/uci_parser.dart`
- gerekirse `engine_factory.dart`

Bu bölüm, Flutter tabanlı satranç analiz uygulamasında en kritik teknik darboğaz için ayrılmış özel çözüm istemidir.

---

## 89. Mevcut Repo İçin Gelişim Zekâsı Uygulama Dilimi

Bu projede belgeyi kodla hizalamak için ilk uygulanabilir dilim:

- mevcut analiz geçmişinden veri çekmek
- son analizleri özetleyen bir `ProgressSnapshot` üretmek
- ana ekranda kısa gelişim kartları göstermek
- kullanıcıya bir sonraki çalışma odağını önermek

Bu dilim tam bir grafik sistemi değildir.

Ama ürün vizyonundaki şu hedeflerin ilk çalışan karşılığıdır:

- gelişim takibi
- hata yoğunluğu özeti
- faz bazlı zayıflık tespiti
- bir sonraki antrenman odağı

---

## 90. Progress Dashboard V1 İçin Hesaplanacak Metrikler

İlk sürümde aşağıdaki metrikler yeterlidir:

- analiz edilen oyun sayısı
- toplam etiketlenmiş hamle sayısı
- ortalama centipawn kaybı
- blunder oranı
- mistake oranı
- farklı açılış sayısı
- en güçlü oyun fazı
- en kırılgan oyun fazı
- son oyunlarda kalite trendi

Trend mantığı basit tutulabilir:

- son yarıdaki analizler
- bir önceki yarıdaki analizler
- ortalama CPL karşılaştırması

Eğer son grup daha düşük CPL üretiyorsa gelişim var kabul edilir.

---

## 91. Ana Ekran Yerleşimi

Dashboard ana sayfada şu sırayla gösterilebilir:

1. hızlı başlangıç kartları
2. motor durumu
3. gelişim özeti kartı
4. aktif analiz oturumu
5. son analizler listesi

Gelişim özeti kartı içinde şu alanlar bulunmalıdır:

- kısa bir koç başlığı
- 4 temel metrik pill bileşeni
- güçlü faz ve kırılgan faz
- varsa trend bilgisi
- 2 veya 3 maddelik çalışma önerisi

Bu yaklaşım kullanıcıya tek bakışta "şu an nerede olduğunu" gösterir.

---

## 92. Sonraki Teknik Adımlar

Progress Dashboard V1 tamamlandıktan sonra sıradaki işler:

- haftalık ve 30 günlük ayrı filtreler eklemek
- zaman serisi grafikleri üretmek
- puzzle verisini de gelişim hesabına katmak
- açılış bazlı başarı yüzdesi çıkarmak
- otomatik haftalık rapor metni üretmek
- gelişim verisini ayrı tabloda cachelemek

İleride yeni tablo önerisi:

```text
progress_snapshots

id
period_type
period_start
period_end
games_count
avg_cpl
blunder_rate
mistake_rate
weakest_phase
strongest_phase
distinct_openings
headline
recommendations_json
created_at
```

Bu tablo, pahalı hesaplamaları her açılışta tekrar yapmamak için yararlıdır.

---

## 93. Bu Repo İçin Sonraki Geliştirici Promptu

```text
Bu Flutter projesinde mevcut analiz veritabanisindan ilerleme ozeti uretiliyor.
Simdi bu sistemi bir ust seviyeye cikar.

Hedef:
- son 7 gun
- son 30 gun
- tum zamanlar

icin ayri gelisim ozetleri uret.

Beklenenler:
1. drift veritabanina gerekli alanlari ekle veya sorgulari yaz
2. ProgressSnapshot modelini zaman filtresini destekleyecek sekilde gelistir
3. ana ekranda filtre secici ekle
4. fl_chart ile rating benzeri trend grafigi ekle
5. blunder ve CPL degisimini ayni bolumde goster
6. kodu offline-first mantiginda tut
7. mevcut UI stilini bozma

Kod kurallari:
- eksik dosya birakma
- Riverpod yapisini koru
- tekrar eden hesaplari service katmaninda topla
- UI tarafinda agir is mantigi yazma
- hata durumunda bos ekran yerine anlamli fallback goster
```

