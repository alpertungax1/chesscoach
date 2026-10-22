# ChessCoach (chessanti) — Kod ve Strateji Hata Raporu

**Tarih:** 2026-07-12  
**Kapsam:** `D:\bot\chessanti` — `lib/`, `test/`, config, opening assets  
**Yöntem:** 2 paralel ajan incelemesi  
- **Ajan 1 — Kod kalitesi:** güvenlik, race condition, resource leak, null/logic bug  
- **Ajan 2 — Strateji:** CPL, hata etiketleme, koçluk, opening, training/puzzle pipeline  

---

## 1. Proje özeti

ChessCoach, Flutter tabanlı offline/online hibrit satranç analiz ve antrenman uygulamasıdır (Windows + Android). Katmanlar net ayrılmıştır: engine → domain → application (Riverpod) → data (Drift/SQLite) → UI.

Oyun analizi waterfall: Opening Explorer (ply ≤ 15) → tablebase → cloud-eval → yerel Stockfish. Ardından `_buildAnnotations` ile CPL/severity üretilir; koçluk ve progress servisleri bu etiketler üzerinde şablon tabanlı çalışır.

---

## 2. En kritik bulgular (öncelik sırası)

| Öncelik | ID | Severity | Konu |
|--------:|-----|----------|------|
| 1 | CODE-001 | Critical | Cihaz senkronu `0.0.0.0:8787`, auth yok |
| 2 | CODE-002 | Critical | Google OAuth `client_secret` asset/repo |
| 3 | CODE-003 | Critical | Yerel şifreler düz metin SQLite |
| 4 | STRAT-001 / CODE-006 | Critical | CPL `abs()` — iyi hamleler hata sayılıyor |
| 5 | STRAT-002 | Critical | Best move vs played karşılaştırılmıyor |
| 6 | STRAT-003 | Critical | Son hamle her zaman CPL=0 |
| 7 | CODE-005 | Critical | Engine stop/go bestmove race |
| 8 | CODE-004 | Critical | `ensureDesktopHost` build döngüsü |
| 9 | STRAT-004 / CODE-007 | High | Opening explorer sahte eval + motor karışımı |
| 10 | STRAT-005 | High | Progress/koçluk her iki rengi sayıyor |

---

## 3. Kod kalitesi bulguları (Ajan 1)

### CODE-001 — Critical
**Dosya:** `lib/domain/services/device_sync_service.dart` (~37–52, 134–147)  
**Başlık:** Kimlik doğrulamasız cihaz senkron HTTP sunucusu tüm arayüzlerde dinliyor  

Desktop host `InternetAddress.anyIPv4` (0.0.0.0) ve port 8787’ye bağlanıyor. `/profile-sync` GET ile aktif profil + oyun + analiz + öğrenilmiş bellek JSON olarak dönüyor; token/auth yok.

**Etki:** Aynı LAN’daki (veya port yönlendirmeli) herhangi bir istemci kullanıcının tüm satranç verisini çekebilir.  
**Öneri:** Varsayılan `loopbackIPv4`; LAN için pairing + tek kullanımlık token; en azından shared secret header.

---

### CODE-002 — Critical
**Dosya:** `google_oauth_client.json`, `pubspec.yaml` (asset), `lib/domain/services/google_oauth_service.dart` (~224–231)  
**Başlık:** OAuth `client_secret` uygulama asset’ine gömülü  

`installed.client_secret` gerçek secret ile repoda duruyor ve Flutter asset olarak paketleniyor. APK/exe içinden çıkarılabilir.

**Etki:** Client secret sızıntısı; OAuth abuse / kota riski.  
**Öneri:** Secret’i repodan ve release asset’lerinden kaldır; PKCE public client veya secure storage; secret’i hemen rotate et; `.gitignore` + example dosya.

---

### CODE-003 — Critical
**Dosya:** `lib/data/database/app_database.dart` (~326–333, 367–368)  
**Başlık:** Yerel şifreler düz metin saklanıyor ve karşılaştırılıyor  

`profiles.password` hash/salt olmadan yazılıyor; login `==` ile karşılaştırıyor.

**Etki:** DB dosyası, yedek veya cihaz erişimi ile tüm hesap şifreleri okunur.  
**Öneri:** bcrypt/argon2 (veya `package:cryptography`) ile salted hash; migration ile mevcut düz metinleri zorla sıfırla/hash’le.

---

### CODE-004 — Critical
**Dosya:** `lib/app.dart` (~46–47), `lib/application/controllers/device_sync_controller.dart` (~88–94)  
**Başlık:** `build` içinde `ensureDesktopHost` → sürekli state güncelleme / rebuild döngüsü  

Desktop `ChessCoachApp.build` her çalıştığında `deviceSyncControllerProvider` watch ediliyor ve hemen `ensureDesktopHost()` çağrılıyor. Metod her seferinde `state = state.copyWith(...)` yapıyor → dinleyiciler tetiklenir → yeniden build.

**Etki:** Desktop’ta sürekli rebuild, gereksiz CPU, UI jank.  
**Öneri:** Host’u tek seferlik bootstrap’ta başlat; state’i yalnızca durum gerçekten değişince güncelle.

---

### CODE-005 — Critical
**Dosya:** `lib/engine/desktop_stockfish.dart` (~95–112, 127–156), `lib/engine/mobile_stockfish.dart` (~28–45)  
**Başlık:** Analiz iptali ile yeni `go` arasında bestmove yarışı  

`cancelAnalysis` `stop` gönderip completer’ı hemen hata ile bitiriyor. Yeni `analyze` yeni completer + `go depth` yolluyor. Eski aramanın `bestmove` satırı yeni completer’a düşebilir → boş/eksik satırlarla “tamamlanmış” analiz.

**Etki:** Hamle atlama, yanlış bestmove, batch analizde bozulmuş annotation.  
**Öneri:** Search generation/id; `stop` sonrası `bestmove` gelene kadar yeni `go` yok; stale bestmove’u generation ile yoksay.

---

### CODE-006 — High
**Dosya:** `lib/application/controllers/analysis_controller.dart` (~1419–1439)  
**Başlık:** Centipawn loss `abs()` ile hesaplanıyor — iyi hamleler hata sayılıyor  

```dart
final loss = (before - after).abs();
final severity = switch (loss) {
  >= 250 => AnnotationSeverity.blunder,
  >= 120 => AnnotationSeverity.mistake,
  >= 60 => AnnotationSeverity.inaccuracy,
  _ => AnnotationSeverity.good,
};
```

Pozisyon iyileştiğinde fark da “kayıp” olur ve blunder/mistake basılır.

**Etki:** Progress, puzzle, coach, haftalık rapor metrikleri bozulur.  
**Öneri:** Oyuncu perspektifinde `max(0, evalBeforePlayer - evalAfterPlayer)`; mate için ayrı ölçek.  
*(Aynı hata: STRAT-001)*

---

### CODE-007 — High
**Dosya:** `analysis_controller.dart` (~749–757), `opening_explorer_service.dart` (~161–188)  
**Başlık:** Opening explorer “win-rate skoru” oyun analizi eval zincirine karışıyor  

Ply ≤ 15 için explorer sonucu gerçek motor/cloud eval yerine kullanılıyor. Explorer skoru `(white-black)/games * 700` uydurma CP; depth=60. Sonraki hamle motor/cloud ise aradaki “CPL” anlamsız.

**Etki:** Açılış hamlelerinde sahte blunder/mistake, bozulmuş progress.  
**Öneri:** Book yalnızca best-move ipucu; annotation için tutarlı eval kaynağı veya book satırlarını CPL’den çıkar.  
*(Aynı hata: STRAT-004)*

---

### CODE-008 — High
**Dosya:** `lib/data/database/app_database.dart` (~515–558, 448–480)  
**Başlık:** Google girişi yerel profili display name / e-posta local-part ile devralabiliyor  

Eşleşme: (1) email, (2) `username == email@öncesi`, (3) tekil `display_name`. Eşleşen satır `auth_provider='google'` yapılıp oturum açılıyor.

**Etki:** Hesap ele geçirme / yanlış profil birleştirme.  
**Öneri:** Yalnızca doğrulanmış e-posta eşleşmesi; display name ile auto-link yok; kullanıcıya açık “birleştir” onayı.

---

### CODE-009 — High
**Dosya:** `lib/domain/services/lichess_service.dart` (~188–192) vs `chesscom_service.dart` (~86–91)  
**Başlık:** Lichess cursor senkronunda boş yanıt exception fırlatıyor  

`sinceMs` ile yeni oyun yokken Chess.com boş liste döndürür; Lichess `pgns.isEmpty` → exception. “Yeni oyun yok” dalına düşmeden hata yolu çalışır.

**Etki:** Akıllı/cursor senkron her seferinde hata mesajı.  
**Öneri:** Chess.com gibi `sinceMs != null` iken boş response dön.

---

### CODE-010 — High
**Dosya:** `lib/engine/desktop_stockfish.dart` (~114–117)  
**Başlık:** `readyok` complete’inde `isCompleted` kontrolü yok  

Mobile tarafı koruyor; desktop `_readyCompleter?.complete()` çift `readyok` veya yarışta `StateError: Future already completed` fırlatabilir.

**Etki:** Motor başlatma/analiz çökmesi.  
**Öneri:** Mobile ile aynı `isCompleted` guard.

---

### CODE-011 — High
**Dosya:** `lib/domain/services/hybrid_ai_analysis_service.dart` (~42–59)  
**Başlık:** Learned memory her zaman depth-99 “kesin” sonuç gibi öncelikli  

FEN için kayıtlı `bestMove` varsa cloud/tablebase/local hiç denenmiyor; depth 99 + tek PV ile dönülüyor. Memory sığ analizden veya opening book’tan gelmiş olabilir.

**Etki:** Canlı tahta analizi yanlış “en iyi hamle” ve yanlış skor.  
**Öneri:** Memory’yi soft hint yap; minimum depth/source güven eşiği; stale memory invalidate.  
*(Aynı hata: STRAT-007)*

---

### CODE-012 — Medium
**Dosya:** `lib/domain/services/cloud_eval_service.dart` (~42–49, 27–34)  
**Başlık:** Yetersiz derinlikli cloud eval cache’lenip tekrar tekrar network’e çıkılıyor  

Remote depth `< minDepth` olsa bile cache’e yazılıyor; `loadCloudEvalCache` minDepth yüzünden null dönüyor → her hamlede yeniden istek.

**Etki:** Lichess rate-limit (429), yavaş batch analiz.  
**Öneri:** Yetersiz depth’i “negative cache” veya “max known depth” ile işaretle.

---

### CODE-013 — Medium
**Dosya:** `lib/engine/desktop_stockfish.dart` (~44–47, 61–69)  
**Başlık:** stderr aboneliği iptal edilmiyor; StreamController kapatılmıyor  

`stdout` cancel ediliyor; `stderr.listen` saklanmıyor. `_analysisController` hiç `close` edilmiyor (mobile de).

**Etki:** Resource leak, dispose sonrası olası event.  
**Öneri:** stderr subscription tut/cancel; `stop()` içinde controller close.

---

### CODE-014 — Medium
**Dosya:** `desktop_stockfish.dart` / `mobile_stockfish.dart` `newGame()`  
**Başlık:** `ucinewgame` + `isready` readyok beklenmiyor  

`newGame` isready sonrası await yok; hemen `setPosition`/`go` gidebilir.

**Etki:** Nadiren hash/table tutarsızlığı veya reddedilen komut sırası.  
**Öneri:** `isready` → `readyok` await pattern’i `start()` ile aynı.

---

### CODE-015 — Medium
**Dosya:** `lib/application/controllers/analysis_controller.dart` (~1857–1861)  
**Başlık:** CBH UCI hamleleri legalite kontrolü olmadan `makeSan`  

`NormalMove.fromUci` + `makeSan` — illegal/bozuk UCI’de exception, import tamamen düşer.

**Etki:** Kısmen bozuk CBH ailesinde tüm import fail.  
**Öneri:** `isLegal` kontrolü; hatalı hamlede oyunu atla veya satır bilgili exception.

**Durum (22.10.2026): Düzeltildi.** `CbhImportService` artık yerel Dart
çözücüden gelen her ana hattı `dartchess` ile doğruluyor; geçersiz bir oyun
`_buildStoredGamesFromCbhGames` tarafından atlanıyor, import günlüğüne oyun
numarası ve neden yazılıyor. En az bir oyun geçerliyse içe aktarma devam ediyor;
hiçbiri geçerli değilse anlaşılır bir `CbhImportException` üretiliyor. Test:
`test/chessbase_format_test.dart` (dartchess ana hat yeniden oynatma ve
`CBH game mapper` geçersiz oyun atlama testi).

---

### CODE-016 — Medium
**Dosya:** `lib/engine/desktop_stockfish.dart`  
**Başlık:** Process exit / crash dinlenmiyor  

Process öldüğünde `_analysisCompleter` timeout’a (30s) kadar asılı kalır; `_process = null` yapılmaz.

**Etki:** UI “analiz ediyor” takılı kalabilir.  
**Öneri:** `process.exitCode` dinle; completer error; auto-restart.

---

### CODE-017 — Medium
**Dosya:** `lib/domain/services/pgn_service.dart` (~103–112)  
**Başlık:** Çoklu PGN yalnızca `[Event "` ile bölünüyor  

Event tag’i olmayan veya farklı formatlı multi-game dosyalar tek chunk sanılır veya yanlış birleşir.

**Etki:** Eksik/bozuk multi-game import.  
**Öneri:** Boş satır + header bloğu veya dartchess multi-parse stratejisi.

---

### CODE-018 — Medium
**Dosya:** `cloud_eval_service.dart` / `tablebase_service.dart` / `opening_explorer_service.dart`  
**Başlık:** Statik serial queue’da per-request timeout yok  

Bir istek asılı kalırsa sonraki tüm cloud/tablebase/explorer çağrıları kuyrukta bekler.

**Etki:** Uygulama geneli “online eval” donması.  
**Öneri:** `timeout` + queue hata yalıtımı.

---

### CODE-019 — Medium
**Dosya:** `analysis_controller.dart` `analyzeFenLocally` (~1007–1020) + full game analysis  
**Başlık:** Tek paylaşımlı motor; live ve full analysis çakışması  

Full analiz sırasında `analyzeFenLocally` null döner; live hybrid book/memory’ye düşer. `stop()` full analizi kesip motoru öldürürse concurrent path bozulabilir.

**Etki:** Manuel varyantta anlamsız live eval; nadiren race.  
**Öneri:** Live sırasında full’u durdur veya kuyrukla; tek analysis owner.

---

### CODE-020 — Low
**Dosya:** `lib/domain/models/analysis_models.dart` `EngineScore.toWhitePerspective`  
**Başlık:** Mate skoru ±100000 sabit; CPL eşikleri mate ile her zaman blunder  

Mate farkı abs ile 200000 → her zaman blunder (CODE-006 ile birleşince daha da kötü).

**Etki:** Mate yakını pozisyonlarda annotation kaba.  
**Öneri:** Mate-distance tabanlı loss veya özel mate severity.

---

### CODE-021 — Low
**Dosya:** `app_database.dart` `_updateExistingGame` (~1825–1844)  
**Başlık:** Mevcut oyun güncellenirken `summary_json` dokunulmuyor  

Re-import/update title/pgn/moves günceller; eski summary kalabilir.

**Etki:** Metadata ile summary uyumsuzluğu.  
**Öneri:** Summary’yi bilinçli merge et veya moves değişince summary null’la.

---

### CODE-022 — Low
**Dosya:** `test/`  
**Başlık:** Kritik path’ler için test yok  

Engine race, CPL formülü, device sync auth, Lichess empty-since, Google link kuralları test edilmiyor.

**Etki:** Regresyon riski yüksek.  
**Öneri:** Unit test: `_buildAnnotations` loss; UCI cancel/go mock; Lichess empty cursor; link policy.

---

## 4. Strateji ve koçluk bulguları (Ajan 2)

### STRAT-001 — Critical
**Dosya:** `lib/application/controllers/analysis_controller.dart` ~1415–1453  
**Başlık:** CPL, `abs()` ile eval swing; iyi hamleler de hata sayılabiliyor  

Centipawn loss `(before - after).abs()` ile hesaplanıyor. Oyuncu perspektifinde kayıp `max(0, before−after)` (beyaz) / `max(0, after−before)` (siyah) olmalı. Mutlak değer, pozisyonu **iyileştiren** büyük swing’leri de blunder/mistake etiketine sokar (parlak fedalar, mat bulma, avantajı büyütme).

**Etki:** Hata etiketleri, ACPL, progress trend, training plan, puzzle focus ve koçluk özeti bozulur; “en pahalı hamle” aslında en iyi hamle olabilir.  
**Öneri:** Side-aware signed CPL; mate↔cp geçişlerini clamp et.  
*(Aynı hata: CODE-006)*

---

### STRAT-002 — Critical
**Dosya:** `lib/application/controllers/analysis_controller.dart` ~1415–1433  
**Başlık:** Best move vs played move karşılaştırılmıyor  

Standart ACPL, oynanan hamlenin eval’ini en iyi (veya MultiPV) alternatifle kıyaslar. Burada sadece ardışık pozisyon eval farkı var; MultiPV/`bestMove` hiç kullanılmıyor. Oynanan hamle engine best olsa bile depth gürültüsü veya kaynak değişimi yüzünden “hata” yazılabilir.

**Etki:** “Blunder” etiketine ve puzzle’a yanlış pozisyonlar girer.  
**Öneri:** `if (played == bestMove) cpl=0`; aksi halde MultiPV’de played score veya played sonrası eval ile best farkı.

---

### STRAT-003 — Critical
**Dosya:** `lib/application/controllers/analysis_controller.dart` ~1426–1432  
**Başlık:** Son hamle her zaman CPL=0 / “good”  

`i+1 < analyses.length` false olduğunda `after = before` → loss=0. Son hamle hiç cezalandırılmaz; mat kaçırma vb. görünmez. Analiz döngüsü de yalnızca `move.fenBefore` için çalışıyor; final `fenAfter` analiz edilmiyor.

**Etki:** Oyun sonu kritik hatalar kaybolur.  
**Öneri:** Her oyun sonunda son pozisyonu da analiz et; son hamlede `after = eval(fenAfter)`.

---

### STRAT-004 — High
**Dosya:** `analysis_controller.dart` ~748–783; `opening_explorer_service.dart` ~161–188  
**Başlık:** Opening book sahte eval + motor eval karışımı CPL’i bozar  

Ply ≤ 15’te explorer win-rate → sahte cp (`balance * 700`, clamp ±600, depth 60). Sonraki hamle cloud/engine gerçek eval olunca aradaki fark dev CPL üretir.

**Etki:** Açılış “blunder” yağmuru; progress’te weakest phase sıklıkla opening.  
**Öneri:** Book hit’lerde CPL’i atla veya sadece “theory/out of book” etiketle; CPL için tek kaynak (engine/cloud) kullan.  
*(Aynı hata: CODE-007)*

---

### STRAT-005 — High
**Dosya:** `progress_service.dart` ~37–54; `opening_intelligence_service.dart` ~30–44; `coach_service.dart`  
**Başlık:** Her iki renk de progress/koçluk istatistiğine giriyor  

Lichess/Chess.com import’ta kullanıcı tek renkte oynar; annotation’lar tüm hamleler için. Progress ACPL, blunder rate, opening strength hem kendi hem rakip hatalarını sayar.

**Etki:** Profil, haftalık plan, “zayıf açılış” yanlış oyuncuya yazılır.  
**Öneri:** `headers['White'|'Black']` vs import username ile side filtrele; ACPL sadece kullanıcı hamlelerinden.

---

### STRAT-006 — High
**Dosya:** `hybrid_ai_analysis_service.dart`; `analysis_controller.dart` ~690–783, ~1232  
**Başlık:** “Hybrid AI” ne hybrid ne AI; tam oyun analizinde kullanılmıyor  

Hybrid = memory → opening → tablebase → cloud → local. LLM/model yok. `_analyzeGame` hybrid’i çağırmaz; memory’yi sadece **yazar**, okumaz. Hybrid yalnızca manuel pozisyon live eval’de.

**Etki:** Ürün vaadi ile kod uyumsuz; oyun analizi ile live analiz farklı kalite/kaynak.  
**Öneri:** Tek pipeline; memory’yi depth/confidence ile fallback olarak kullan, öncelikli override yapma.

---

### STRAT-007 — High
**Dosya:** `hybrid_ai_analysis_service.dart` ~42–59; `learning_memory_service.dart`  
**Başlık:** Learned memory her zaman kazanır (stale/yanlış bestMove)  

FEN hit’inde depth=99, cloud/tablebase/engine atlanır. Memory sığ depth veya hatalı CPL döneminden gelmiş olabilir.

**Etki:** Canlı analiz ve puzzle expected move kalıcı olarak yanlış kalabilir.  
**Öneri:** Memory’yi hint olarak kullan; depth/source/ttl; engine ≥ depthN ile invalidate.  
*(Aynı hata: CODE-011)*

---

### STRAT-008 — High
**Dosya:** `lib/domain/services/coach_service.dart` ~13–94  
**Başlık:** Koçluk generic şablon; pozisyon/motif yok  

Blunder sayısı, phase bucket, top-3 CPL. Best move, tehdit, material, motif yok. Notlar da generic (`_noteFor`).

**Etki:** Antrenör “her oyunda aynı” hissi; eğitim yönü zayıf.  
**Öneri:** Best vs played, check/hanging/castling rights, phase-specific templates; MultiPV alternatif açıklama.

---

### STRAT-009 — Medium
**Dosya:** `analysis_controller.dart` ~1458–1465; `gm_puzzle_service.dart` ~164–172; `learning_memory_service.dart` ~43–52  
**Başlık:** Faz tespiti tutarsız ve çoğunlukla ply-only  

Annotation: ply≤16 opening, ≤60 middlegame. GM puzzle: moveStep≤12 / ≤35. Learning memory: material ≤10 endgame. Aynı oyun farklı fazlara düşer.

**Etki:** Progress weakest phase, training plan, puzzle phase etiketleri güvenilmez.  
**Öneri:** Ortak `detectPhase(fen, ply)` — material + queen presence + ply.

---

### STRAT-010 — Medium
**Dosya:** `lib/data/opening/opening_book.dart`; `assets/openings/basic_openings.json`  
**Başlık:** Opening book 5 satır; yanlış/eksik ECO  

Italian, Caro-Kann (2 hamle), Sicilya (2 hamle “Açık varyant” yanlış isim — Open Sicilian e4 c5 Nf3 d6/e6 + d4 ister), Londra, QG. Prefix match longest wins; çoğu açılış `null`.

**Etki:** Opening intelligence ve plan çoğu oyunda zayıf/yanlış.  
**Öneri:** Lichess opening DB veya geniş ECO JSON; partial depth match.

---

### STRAT-011 — Medium
**Dosya:** `lib/domain/services/opening_intelligence_service.dart` ~28–44  
**Başlık:** Açılış CPL’si tüm oyun hamlelerini sayıyor  

Opening’e göre gruplanan bundle’larda **tüm** annotation’lar ortalanıyor; orta oyun/endgame kayıpları açılışa yazılıyor.

**Etki:** “Zayıf açılış” aslında zayıf orta oyun olabilir.  
**Öneri:** Sadece `GamePhase.opening` veya ply ≤ bookDepth+N.

---

### STRAT-012 — Medium
**Dosya:** `lib/domain/services/progress_service.dart` ~132–146, ~64–66  
**Başlık:** Boş faz averageCPL=0 → “en güçlü faz”  

Hiç endgame yoksa endgame CPL=0; `sortedPhases.first` strongest = endgame.

**Etki:** “Oyun sonun en güçlü” yanlış koçluk.  
**Öneri:** Boş fazları ranking’den çıkar; yetersiz sample flag’i.

---

### STRAT-013 — Medium
**Dosya:** `lib/domain/models/analysis_models.dart` ~55–61; tablebase/cloud skor birleştirme  
**Başlık:** Mate skoru 100000 / 30000 karışık ölçek  

`toWhitePerspective` mate → ±100000; tablebase win/loss bazen cp ±30000. Abs CPL mate↔non-mate’te yüzbinler üretir.

**Etki:** Mate civarı her hamle “blunder” veya anlamsız ACPL.  
**Öneri:** Mate distance farkı; cap (ör. 1000 cp); win/draw/loss özel severity.

---

### STRAT-014 — Medium
**Dosya:** `puzzle_focus_service.dart` ~55–73; `coach_service` notes  
**Başlık:** Puzzle tema çıkarımı notlarda motif arıyor ama notlar generic  

`_inferTheme` “fork/pin/mate” arar; `_noteFor` “kritik bir taktik…”, “eval kaybı” yazar → çoğunlukla phase fallback.

**Etki:** Puzzle focus “Orta oyunda taktik tarama” seviyesinde kalır.  
**Öneri:** Captures, checks, hanging pieces, MultiPV delta ile motif heuristikleri.

---

### STRAT-015 — Medium
**Dosya:** `lib/domain/services/gm_puzzle_service.dart` ~105–131, ~141–161  
**Başlık:** GM puzzle = SAN taktik skoru; doğruluk doğrulanmıyor  

`x`, `+`, `#` skoru; expectedMove = **oynanan** GM hamlesi, engine best değil. Sessiz güçlü hamleler düşük skor.

**Etki:** “Puzzle” aslında “tahmin et ne oynadılar”; yanlış devam da “doğru” sayılır.  
**Öneri:** Cloud/engine ile expected doğrula; yalnızca unique best / forced tactical.

---

### STRAT-016 — Medium
**Dosya:** `analysis_controller.dart` ~588–589, ~935–961  
**Başlık:** Mobil/batch depth MultiPV düşürme kaliteyi parçalıyor  

Mobil default depth 8, multiPv 1; batch ≥12 → depth≤10, multiPv=1. CPL eşikleri aynı (60/120/250).

**Etki:** Mobil/batch blunder oranı desktop’tan farklı; progress karşılaştırılamaz.  
**Öneri:** Severity’yi depth-normalize et veya min depth notu; ACPL’i depth’e göre ayır.

---

### STRAT-017 — Low–Medium
**Dosya:** `lib/domain/services/training_plan_service.dart`  
**Başlık:** Haftalık plan sabit 4 oturum şablonu  

35+30+25+30 dk her zaman; primary focus weak opening / weak phase string’leri. Puzzle rating, time control, win rate yok.

**Etki:** Plan “kişisel” görünür ama yapı sabittir.  
**Öneri:** Blunder motif frekansı + puzzle rating band + available minutes.

---

### STRAT-018 — Low
**Dosya:** `lib/engine/uci_parser.dart` ~40–49  
**Başlık:** lowerbound/upperbound ve bound score yok  

`score cp/mate` parse edilir; bound flag yok. Fail-high/low değerleri nihai sanılabilir.

**Etki:** Nadiren yanlış MultiPV skor.  
**Öneri:** Bound’lu satırları atla veya tamamlanınca al.

---

### STRAT-019 — Low
**Dosya:** `test/` (özellikle `coach_service_test.dart`)  
**Başlık:** CPL/perspective için unit test yok  

Coach testi önceden üretilmiş annotation ile özet string doğrular; `_buildAnnotations`, `toWhitePerspective`, side-filter test edilmiyor.

**Etki:** STRAT-001–003 regresyonsuz kalır.  
**Öneri:** Fixture FEN + bilinen eval zinciri ile CPL unit testleri.

---

### STRAT-020 — Medium
**Dosya:** `tablebase_service.dart` ~161–183; cloud_eval  
**Başlık:** Kaynak skor semantiği birleştirilmiş varsayılıyor  

Tablebase/category → mate/cp; explorer winrate → fake cp; UCI STM cp; hepsi aynı `EngineScore` + `toWhitePerspective`. Kaynak etiketi CPL’de yok.

**Etki:** Kaynak geçişlerinde sistematik CPL bias.  
**Öneri:** `AnalysisSource` alanı; CPL yalnızca aynı kalite bandında (engine/cloud≥d).

---

### STRAT-021 — Low
**Dosya:** `coach_service.dart` ~97; `profile_coach_service`  
**Başlık:** `_moveStepFromPly` formülü  

`((ply + 1) ~/ 2)` ply=1→1, ply=2→1 doğru. Kritik değil; tutarlı kullanılıyor.

**Etki:** Düşük (doğru).  
**Öneri:** Ortak util; dokümante et.

---

### STRAT-022 — Medium
**Dosya:** `lib/domain/services/puzzle_session_service.dart` ~33–48  
**Başlık:** Puzzle expected = analysis best; severity CPL’ye bağlı  

Exercise, bozuk CPL’li annotation’lardan seçiliyor; expected engine best. Pipeline doğru olsa iyi, STRAT-001 ile yanlış “pahalı” hamleler öncelenir.

**Etki:** Çalışma seti gürültülü.  
**Öneri:** Önce CPL fix; min severity + played≠best filtresi.

---

## 5. Analiz pipeline (koddan)

```
PGN/Import → OpeningService.detect (5 ECO)
    ↓
_analyzeGame (her hamle fenBefore):
  ply≤15? OpeningExplorer (winrate→fake cp)
  else null → Tablebase (≤7 taş)
  else CloudEval (minDepth)
  else Stockfish MultiPV
    ↓
_buildAnnotations: whitePOV swing + abs + thresholds 60/120/250
    ↓
RuleBasedCoachService + save bundle + LearningMemory write
    ↓
Progress / OpeningIntel / TrainingPlan / PuzzleFocus / ProfileCoach
  (şablon metin, her iki renk, faz=ply)
```

**Eval perspective notu:** `toWhitePerspective(whiteToMove)` UCI STM varsayımıyla doğru yönde; asıl strateji hatası abs, last-move, mixed sources ve side filter eksikliği.

---

## 6. Önerilen düzeltme sırası

### Aşama 1 — Güvenlik (hemen)
1. CODE-001 — Sync auth + bind loopback  
2. CODE-002 — OAuth secret rotate + kaldır  
3. CODE-003 — Password hashing  
4. CODE-008 — Google profile link policy  

### Aşama 2 — Analiz doğruluğu (çekirdek)
5. STRAT-001 / CODE-006 — Side-aware CPL (abs kaldır)  
6. STRAT-002 — Best vs played  
7. STRAT-003 — Son pozisyon analizi  
8. STRAT-004 / CODE-007 — Book eval’i CPL’den ayır  
9. STRAT-005 — Kullanıcı rengi filtresi  

### Aşama 3 — Motor stabilitesi
10. CODE-005 — stop/go generation  
11. CODE-010 — readyok guard  
12. CODE-004 — ensureDesktopHost rebuild  
13. CODE-013, CODE-014, CODE-016 — engine lifecycle  

### Aşama 4 — Koçluk ve eğitim kalitesi
14. STRAT-006/007 — Hybrid pipeline + memory confidence  
15. STRAT-008/009 — Motif + ortak faz tespiti  
16. STRAT-010/011 — Opening book + opening-only CPL  
17. STRAT-012–017, STRAT-020, STRAT-022 — progress/puzzle/plan  

### Aşama 5 — Test ve import
18. CODE-009, CODE-015, CODE-017 — import edge cases  
19. CODE-022 / STRAT-019 — kritik unit testler  

---

## 7. Bulgu indeksi

### Kod (22)

| ID | Severity | Konu |
|----|----------|------|
| CODE-001 | Critical | Sync HTTP anyIPv4, no auth |
| CODE-002 | Critical | OAuth secret in assets |
| CODE-003 | Critical | Plaintext passwords |
| CODE-004 | Critical | ensureDesktopHost in build loop |
| CODE-005 | Critical | Engine stop/go bestmove race |
| CODE-006 | High | CPL abs() |
| CODE-007 | High | Opening explorer scores in annotations |
| CODE-008 | High | Google→local profile takeover |
| CODE-009 | High | Lichess empty-since throws |
| CODE-010 | High | Desktop readyok double-complete |
| CODE-011 | High | Learned memory hard override |
| CODE-012 | Medium | Cloud eval shallow re-fetch |
| CODE-013 | Medium | stderr / StreamController leak |
| CODE-014 | Medium | newGame no readyok wait |
| CODE-015 | Medium | CBH illegal UCI crash |
| CODE-016 | Medium | Process exit unhandled |
| CODE-017 | Medium | PGN multi-game Event-only split |
| CODE-018 | Medium | Serial queue hang risk |
| CODE-019 | Medium | Shared engine live/full conflict |
| CODE-020 | Low | Mate scoring for CPL |
| CODE-021 | Low | Update game leaves stale summary |
| CODE-022 | Low | Missing critical tests |

### Strateji (22)

| ID | Severity | Konu |
|----|----------|------|
| STRAT-001 | Critical | CPL `abs()` — eval swing |
| STRAT-002 | Critical | Best vs played yok |
| STRAT-003 | Critical | Son hamle CPL=0 |
| STRAT-004 | High | Opening fake eval karışımı |
| STRAT-005 | High | İki renk istatistik |
| STRAT-006 | High | Hybrid AI stub / oyun path’inde yok |
| STRAT-007 | High | Memory always wins |
| STRAT-008 | High | Generic koçluk |
| STRAT-009 | Medium | Tutarsız faz tespiti |
| STRAT-010 | Medium | 5 satırlık opening book |
| STRAT-011 | Medium | Opening CPL tüm oyun |
| STRAT-012 | Medium | Boş faz strongest |
| STRAT-013 | Medium | Mate ölçek tutarsızlığı |
| STRAT-014 | Medium | Puzzle tema çıkarımı boş |
| STRAT-015 | Medium | GM puzzle SAN heuristik |
| STRAT-016 | Medium | Depth/MultiPV vs sabit eşik |
| STRAT-017 | Low–Med | Sabit training plan |
| STRAT-018 | Low | UCI bound flags |
| STRAT-019 | Low | CPL test yok |
| STRAT-020 | Medium | Kaynak skor semantiği |
| STRAT-021 | Low | moveStep util (OK) |
| STRAT-022 | Medium | Puzzle set CPL gürültüsü |

**Not:** CODE-006↔STRAT-001, CODE-007↔STRAT-004, CODE-011↔STRAT-007 örtüşen bulgulardır; tek düzeltme her iki kategoriye de hizmet eder.

---

## 8. Olumlu notlar

- Katmanlar (engine / domain / application / data / UI) net ayrılmış; Riverpod DI tutarlı.  
- Analysis run id / live run id ile UI state race kısmen iyi yönetilmiş.  
- Online servislerde rate-limit + serial queue düşünülmüş.  
- `insertGame` PGN/fingerprint ile dedup yapıyor.  
- PGN import illegal SAN’da anlamlı exception veriyor.  
- UCI/PGN/coach için temel testler mevcut (kritik path’ler henüz kapsanmıyor).

---

*Bu rapor iki bağımsız ajanın dosya kanıtlı incelemesinden derlenmiştir. Spekülatif bulgular çıkarılmış; yalnızca koddan doğrulanabilen riskler listelenmiştir.*
