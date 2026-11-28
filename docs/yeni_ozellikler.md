# Yeni özellikler: yalan sezme, çözüm sayfası, Vesper duvarı

Görseller `art/` altında. Aşağıda her özelliğin nasıl çalışacağı ve gereken veriler var.

## 1. Yalan sezme ("Oscar'ın Gözü" sorguda)

Oscar açılışta "biri bana yalan söylerse anlarım" diyor. Bu özellik o cümleyi oynanabilir yapar.

Nasıl çalışır:
- Bir şüpheli `claim` cümlesini (ya da işaretli bir konu satırını) söylerken, yalan varsa karakter kısa bir tik oynatır (`art/<ad>_tik.png`, 6 kare, başa döner). Tikin üstünde küçük bir göz parıltısı (`art/ui/icon_eye.png`) yanıp söner.
- Diyalog kutusunun altında iki düğme çıkar: "Bastır" ve "Devam".
- Yalan cümlede "Bastır": şüpheli çözülür, `press_lines` oynar, varsa `gives` ipucu ya da `hint` bayrağı açılır. Ses: `deduce`.
- Doğru cümlede "Bastır": şüpheli bozulur, Maya laf sokar (`truth_quips`), `wrong_shows` bir artar. Ses: `wrong`.
- Her yalan bir kez bastırılır. Bastırıldıktan sonra o cümle tekrar söylenirse tik oynamaz.
- Tik yalnızca Oscar o kişiyle tanıştıktan sonra görünür (ilk sohbette de olur).

`data/case1.json` içine her diyaloğa eklenecek alan:

```json
"lie": {
  "on": "claim",
  "tik": "harold_tik",
  "press_lines": [["Harold", "..."]],
  "hint": "Ofis telefonunun kayıtlarına bak."
}
```

Doğruyu söyleyenlerde (`felix`, `edith`) `"truth": true` yeter; onlarda tik oynamaz ama oyuncu yine "Bastır" diyebilir.

### Yalanlar ve bastırma satırları

Harold, konu "21:39'da ofisinizde ne yapıyordunuz?" içindeki "Gözlüğümü almaya gittim" satırı (`on: "topic:0:0"`), tik `harold_tik` (kravatını düzeltir, alnını siler):
- Oscar: "Gözlüğünüz cebinizde, Harold. Kravatınızı da beşinci kez düzeltiyorsunuz."
- Harold: "...Bir telefon etmem gerekiyordu. Özel bir konu. Müdürün özel hayatı da mı suç oldu?"
- Maya (alçak sesle): "Ofis hattının kayıtlarına bakalım, Penn."
- hint: "Harold'ın ofis telefonundan kimi aradığını bul."

Toby, `claim` "Galanın sonunu hatırlamıyorum, tamam mı?", tik `toby_tik` (başını çevirip ensesini kaşır):
- Oscar: "Hatırlıyorsun. Sadece anlatmak istemiyorsun. Ensen kaşınıyor, Toby, hep yalan söylerken kaşınır."
- Toby: "Tamam! Bodrumdaydım. Amcamın şarap rafından bir şişe aldım, olay bu."
- Toby: "Orada tuhaf bir sandık vardı. Kilitliydi. Amcam ona eskiden kimseyi yaklaştırmazdı."
- hint: "Bodrumdaki sandığa bak."

Vivian, `claim` "21:30'da çıktım. Sıkıcı bir partiydi.", tik `vivian_tik` (kulak memesine dokunur, gözünü kaçırır):
- Oscar: "Kulağınıza dokunup duruyorsunuz. Küpenizin teki eksik. Bence 21:30'da hâlâ buradaydınız."
- Vivian: "Peki. Biraz kaldım. Yazım için taşa yakından bakmak istedim."
- Vivian: "Vitrinin önündeydim, ışıklar gitti. Gelince taş yoktu. Hepsi bu, yemin ederim. Ve evet, korktum."
- hint: "Salonda Vivian'ın düşürdüğü bir şey olabilir."

Gus, `claim` "Ben nöbette uyumam! Bütün gece gözüm salondaydı.", tik `gus_tik` (esneyip gözlerini ovar):
- Oscar: "Şu an bile esniyorsun, Gus. Gece kaçta uyudun?"
- Gus: "...Belki bir dakikalığına daldım. Harold Bey kahve getirmişti, çok naziktir. Sonra gözlerim kapandı."
- Gus: "Uyandığımda saat on bir olmuştu. Bunu kimseye söylemeyin, işimi kaybederim."
- hint: "Güvenlik odasındaki kahve fincanına bak."

Felix ve Edith doğruyu söylüyor (`"truth": true`). Bastırılırlarsa:
- Felix: "Bana bakın, Bay Penn. Elim titriyor mu? Kırk bir yıl taş tuttum, titremez."
- Edith: "Benim işim yalan yakalamak, Penn. Bu numarayı bana yapma."

`truth_quips` (doğruyu söyleyene bastırınca, rastgele):
- Maya: "Adam doğruyu söylüyor, Penn. Her terleyen suçlu değil."
- Maya: "Seyircin bu numarayı sevmedi."
- Oscar: "...Tamam. Yanlış kart."

## 2. Final çözüm sayfası

Suçlama sorgu odasında yapılmadan önce Oscar çözümünü bir sayfaya yazar (Golden Idol tarzı). Arka plan `art/ui/cozum_sayfasi.png` (masada boş dosya kağıdı). Metin kod ile kağıdın üstüne yazılır.

Cümleler (boşluklar `___`):
1. "___ bekçiye ___ verdi."  (Harold, ilaçlı kahve)
2. "Saat ___'ta ışıkları ___ kapattı."  (21:40, kendi ofisinden)
3. "Yakut ___ ___ düştü."  (sahte tabandan, bodrumdaki sandığa)
4. "Sigortayı ___ çıkarmıştı. ___ İskele 14'teki alıcıya satacaktı."  (iki katına, cam kopyayı)

Kelime havuzu. Her kelime, yanındaki ipucu bulununca açılır:
- Harold (her zaman), Toby, Vivian, Gus, Felix (tanışınca)
- ilaçlı kahve (fincan), şampanya (her zaman, yanıltıcı)
- 21:40 (kamera), 22:05 (sigorta_arama), 21:20 (rosa_ifadesi)
- kendi ofisinden (kart), sigorta kutusundan (her zaman, yanıltıcı)
- sahte tabandan (taban), kırık camdan (her zaman, yanıltıcı)
- bodrumdaki sandığa (oluk), Vivian'ın çantasına (kupe)
- iki katına (sigorta), yarıya (her zaman, yanıltıcı)
- cam kopyayı (replika), gerçek yakutu (her zaman)

Oyuncu kelimeyi sürükler ya da boşluğa tıklayıp seçer. "Kontrol et":
- Hepsi doğruysa Oscar: "Perde açılıyor." ve sorgu odasına geçilir.
- Yanlışsa kaç boşluğun doğru olduğunu söyler ("8 boşluktan 5'i doğru.") ama hangileri olduğunu söylemez. Maya laf sokar. Ceza yok, tekrar denenir.
- Mevcut `final.required` sonuç kartları yine şart kalır; sayfa onların üstüne gelir.

## 3. Vesper duvarı

Oscar'ın ofisinde, masanın arkasındaki duvarda bir pano. Tıklayınca tam ekran `art/ui/vesper_duvar.png` açılır.
- Vesper'le ilgili bulunan ipuçları panoya iğnelenmiş küçük resimler olarak çıkar: `afis` (Valentino afişi, arkasındaki -V notu), `fatura` (Vesper & Co.), `foto` (V rozetli adam). Ortada `art/items/v_kart.png` (siyah kart, altın V) durur.
- Kod, bulunan her ipucu ile ortadaki kart arasına kırmızı bir ip çizer. Bulunmamış yerlerde boş iğne ve "?" kalır.
- Her ipucuna tıklayınca Oscar'ın kısa yorumu:
  - afis: "Beş yıl önce arkasına biri '-V' yazmış. O gece kulisteydi."
  - fatura: "Vesper & Co. Harold'a sahte tabanlı vitrini satan firma. Adresi boş bir depo."
  - foto: "Yakasında V rozeti. Yüzü hep gölgede. Tesadüf mü? Ben tesadüfe inanmam."
- Üçü de bulunduysa Vaka 1 sonunda Oscar: "'Valentino'ya selamlar.' Bu iş benimle ilgili. Hep öyleydi." (mevcut `reveal_lines` son satırıyla birleşir).
- Bu pano sonraki vakalarda da kalır; her vakada yeni ipuçları eklenir.
