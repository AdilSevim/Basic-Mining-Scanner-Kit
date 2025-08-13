# Mining Scanner Kit — Hızlı Başlangıç (TR)

Bu araç seti, bilgisayarında **yetkisiz kripto madenciliği (coinminer)** etkinliklerini **tespit etmeye** ve **güvenli şekilde etkisizleştirmeye** yardımcı olur.
Windows (PowerShell) ve Linux/macOS (Bash) için iki ayrı script içerir.

## İçerik
- `detect_miner_windows.ps1` — Windows PowerShell tarama + temizleme
- `detect_miner_windows_compat.ps1` — **PowerShell 5.1 uyumlu** aynı script (önerilir)
- `detect_miner_unix.sh` — Linux/macOS tarama + temizleme
- `README_TR.md` — bu kılavuz

---

## Gereksinimler
- **Windows:** PowerShell 5.1 veya **PowerShell 7+** (PS7 önerilir). Yönetici yetkisi.
- **Linux/macOS:** Terminal, temel yönetici (sudo) yetkisi.

---

## Kurulum
1. ZIP dosyasını indirip bir klasöre **çıkarın** (Extract).
2. İlgili işletim sistemi için aşağıdaki adımları uygulayın.

---

## Kullanım — Windows

### A) PowerShell 5.1 (Uyumlu sürüm)
1. PowerShell’i **Yönetici** olarak açın.
2. Script’i bu oturumda çalıştırmaya izin verin:
   ```powershell
   Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass -Force
   ```
3. Script’in bulunduğu klasöre geçin ve güvenlik işaretini kaldırın:
   ```powershell
   cd "<klasör_yolu>"
   Unblock-File .\detect_miner_windows_compat.ps1
   ```
4. **Sadece tarama**:
   ```powershell
   .\detect_miner_windows_compat.ps1 -ScanOnly
   ```
5. **Bilinen miner’ları temizleme (isteğe bağlı)**:
   ```powershell
   .\detect_miner_windows_compat.ps1 -Clean
   ```

### B) PowerShell 7+ (pwsh)
1. PS7 yüklüyse aşağıdaki şekilde çalıştırabilirsiniz:
   ```powershell
   pwsh -NoLogo -NoProfile -ExecutionPolicy Bypass -File .\detect_miner_windows.ps1 -ScanOnly
   # veya
   .\detect_miner_windows.ps1 -ScanOnly
   ```
2. Temizleme için:
   ```powershell
   .\detect_miner_windows.ps1 -Clean
   ```

**Çıktılar (Windows):**
- Rapor dosyası: `C:\Users\<kullanıcı>\Desktop\MiningScan_<tarih_saat>.txt`
- Karantina klasörü (temizleme modunda): `C:\Quarantine_Miner`

---

## Kullanım — Linux / macOS
1. Terminal’i açın ve dosyayı çalıştırılabilir yapın:
   ```bash
   chmod +x detect_miner_unix.sh
   ```
2. **Sadece tarama**:
   ```bash
   ./detect_miner_unix.sh scan
   ```
3. **Bilinen miner’ları temizleme (sudo gerekebilir)**:
   ```bash
   sudo ./detect_miner_unix.sh clean
   ```

**Çıktılar (Linux/macOS):**
- Rapor dosyası: `~/MiningScan_<tarih_saat>.txt`
- Karantina klasörü: `~/Quarantine_Miner`

---

## Ne Yapar / Ne Yapmaz
**Yapar:**
- `xmrig`, `nbminer`, `t-rex`, `phoenixminer`, `lolminer`, `ethminer`, `nicehash` vb. **bilinen miner adlarını** tarar.
- **Yüksek CPU** kullanan süreçleri listeler.
- Yaygın **mining pool portlarına** (3333, 4444, 5555, 6666, 7777, 14444, 3334, 13531, 16859, 18080, 18081, 19999) olan **kurulu TCP bağlantıları** kontrol eder.
- Temizleme modunda; **eşleşen süreçleri durdurur**, **başlangıç girdilerini/servisleri devre dışı bırakır**, **dosyaları karantinaya taşır**.

**Yapmaz:**
- Bilinmeyen uygulamaları otomatik silmez (yanlış pozitifleri azaltmak için). Şüpheli ama tanımsız süreçleri **raporlar**; müdahale etmez.

---

## Sık Sorulanlar (SSS)

**1) “ParserError: Unexpected token '??'” hatası aldım.**  
Windows PowerShell 5.1 `??` operatörünü desteklemez. `detect_miner_windows_compat.ps1` kullanın veya PowerShell 7+ ile çalıştırın.

**2) “Access denied”/izin hatası alıyorum.**  
PowerShell’i **Yönetici** olarak açtığınızdan emin olun ve şu komutu uygulayın:  
```powershell
Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass -Force
```

**3) Temizlemeden sonra ne yapmalıyım?**  
Bilgisayarı **yeniden başlatın**, ardından güvenilir bir antivirüs/antimalware (Microsoft Defender, Malwarebytes vb.) ile **tam tarama** yapın.

**4) Yanlış pozitif oldu, nasıl geri alırım?**  
Karantina klasöründeki dosyayı geri taşıyın veya ilgili yazılımı yeniden kurun.

---

## Güvenlik İpuçları
- İşletim sistemi, ekran kartı sürücüleri ve tarayıcıyı güncel tutun.
- Tarayıcı uzantılarını düzenli kontrol edin; bilmediğinizi kaldırın.
- Windows Defender devre dışı kalmışsa tekrar etkinleştirip **Full Scan** çalıştırın.

---

## Sürüm Bilgisi
- v0.31 — PowerShell 5.1 uyumlu sürüm (`detect_miner_windows_compat.ps1`) eklendi.


## Adil Sevim Tarafından Geliştirildi