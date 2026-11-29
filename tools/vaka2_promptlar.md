# Vaka 2: Gece Yayını, çizim istemleri (Gemini / ChatGPT)

## Nasıl kullanılır
- Her istemde `tools/olcu_rehberi.png` resmini referans olarak yükle (mekanlar için). Karakterlerde `art/oscar.png` ve `art/maya.png` resimlerini stil referansı olarak yükle.
- Mekanları **1376x768** (16:9) iste. Ben 344x192'ye küçültüp pixel art'a çeviririm.
- Eşyalarda ön ve arka yüz **yan yana, beyaz zemin** üzerinde olsun.
- Çıkan resimleri buraya at, dosya adını yazman yeter (ör. "studyo"). Gerisini ben yaparım.

## Ortak mekan eki (her mekan isteminin sonuna ekle)
side view pixel art game background, 16:9, flat front wall, no perspective, the floor line sits at the bottom 10% of the image, doors are one third of the image height, small furniture (desks reach only knee-to-waist height of a person), lots of wall detail, dark brown, black and warm yellow palette, early 2000s noir, rainy night mood, no people, no text except the signs described

## Mekanlar (5)

1. **radyo_lobi**: Lobby of a small 2003 city radio station. Left: glass entrance door with rain behind it. Center-left: a reception desk with an open sign-in logbook and a small desk radio. Wall behind: framed photos of radio hosts, a station logo sign "RAVENPORT RADYOSU 98.4", a red "ON AIR" lamp above the right door. Right: a wooden door to the studios. A potted plant, a bench, a wall clock showing 23:40.
2. **studyo**: Late-night radio studio. Left: a door back to the lobby. Center: the host's desk with a big microphone on a boom arm, a coffee mug and scattered papers, a small trash bin beside the desk. Left wall: a cork board covered with pinned handwritten listener letters. Right wall: a large dark glass window into the control room, next to it a door. Acoustic foam panels, a glowing red "ON AIR" sign, headphones on the desk.
3. **kontrol**: Radio control room. Left: a door to the studio and a big window looking into the studio. Center: a long mixing console with sliders and small monitor speakers. Right side: a reel-to-reel tape machine on a rolling stand, its counter glowing. Shelves full of tape reel boxes. Right: a door to a small office. A clock showing 23:00.
4. **nina_ofis**: Small cramped producer's office. Left: a door. Center: a desk with an old typewriter, stacks of papers and tape boxes. Back wall: many framed photos, all of the same smiling male radio host, a calendar, a corkboard. A coat rack with a scarf, a rainy window, a desk lamp.
5. **diner**: Small all-night diner. Left: a glass door with a neon "AÇIK" sign. Center: a long counter with stools, coffee pots on a warmer, a pie display, a cash register. A radio on a shelf behind the counter. Right: a booth by a rainy window. Checkered floor strip, hanging lamps.
   - diner ve radyo_lobi için ikinci bir **gündüz** hali de iste: aynı resim, "daytime, grey overcast light through the windows, no rain".

## Eşyalar (8), ön + arka yan yana, beyaz zemin
Her isteme ekle: `pixel art item icon, front view on the left and back view on the right, plain white background, dark brown black and warm yellow palette, early 2000s`

1. **kahve**: a white coffee mug with "SID" printed on it, the cold coffee inside has a wrinkled milk skin on top. Back: the mug's other side with a chipped handle.
2. **otopsi**: a beige autopsy report folder with a paperclip and a "RAVENPORT ADLİ TIP" stamp. Back: the closed folder's back with a coffee ring.
3. **bant_kutusu**: an empty cardboard box for a reel tape, label handwritten "SH-1123 21:15 YEDEK". Back: the open empty box from behind.
4. **bant_makinesi**: a close-up of a reel-to-reel tape machine with a loaded reel labeled "SH-1123" and a mechanical counter showing 23:00. Back: the machine's back panel with cables.
5. **giris_defteri**: an open sign-in logbook with handwritten names and times in columns. Back: the closed worn leather cover.
6. **sozlesme**: a typed two-page contract on letterhead "NEW YORK", one name on the "Yapımcı" line scribbled out hard with a black pen. Back: the signature page.
7. **mektup**: a small stack of typed listener letters signed "Gece Kuşu", one letter on top. Back: an envelope addressed to the radio station.
8. **daktilo**: an old black typewriter with a sheet of paper in it. Back: the typewriter from behind.

## Karakterler (4), tam boy, beyaz zemin
Her isteme ekle: `full body pixel art character, side view facing right, standing, same pixel size and style as the reference images, 32x48 pixel character proportions, plain white background, dark brown black and warm yellow palette, early 2000s`

1. **nina**: a calm woman in her 40s, the radio producer. Short dark bob haircut, black turtleneck, long grey cardigan, headphones around her neck, a pencil behind her ear.
2. **ray**: a heavy-set man in his 50s, sound technician and night guard. Flannel shirt, worn cap, a ring of keys on his belt, tired eyes.
3. **lorraine**: a tired woman in her 40s, diner waitress. Blonde hair in a messy bun, pastel waitress dress with an apron, a notepad in the apron pocket.
4. **teddy**: a vain man in his 30s, morning radio host. Slicked hair, bright mustard blazer, big white smile, sunglasses pushed up on his head.

## Ara sahne (2)
1. **cutscene/radyo** (1376x768): Oscar (bordo velvet jacket, loose bow tie, no hat) sitting in his small dark office at night, an old radio glowing on the desk, rain streaming down the window behind him. Side view pixel art, dark brown black and warm yellow palette.
2. **ui/case2_cover** (1280x720): a radio studio microphone under a red "ON AIR" light, a cold coffee mug beside it, rain on a window in the background. Pixel art, noir.
