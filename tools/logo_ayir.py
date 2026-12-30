# Logoyu oyunun iki katmanına (yazı, lamba+adam) ve simgeye ayırır.  python3 tools/logo_ayir.py logo.jpg
# Ölçüler 1344x756'ya göre; daha büyük dosyada kendiliğinden büyür.
import sys
from PIL import Image, ImageFilter
import numpy as np
im = Image.open(sys.argv[1]).convert('RGB')
k = im.width / 1344
a = np.clip((np.asarray(im).astype(float) - 4) * 255 / 251, 0, 255)
h, w = a.shape[:2]
Y, X = np.mgrid[0:h, 0:w] / k
let = (a.max(2) > 150) & (Y > 280) & (Y < 480) & ((X < 832) | (X > 961) | ((X < 859) & (Y < 318)))
L = Image.fromarray((let * 255).astype('uint8')).filter(ImageFilter.MaxFilter(int(8 * k) * 2 + 1)).filter(ImageFilter.BoxBlur(5 * k))
mask = 1 - np.asarray(L) / 255.0
mask *= np.clip((X - 700) / 90, 0, 1) * np.clip((1120 - X) / 90, 0, 1)
isik = (a * mask[..., None]).round()
yazi = a - isik
I = Image.fromarray(isik.astype('uint8'))
I.save('art/ui/logo_isik.png', optimize=True)
Image.fromarray(yazi.round().astype('uint8')).save('art/ui/logo_yazi.png', optimize=True)
box = lambda *c: I.crop([round(v * k) for v in c])
big, sm = box(761, 222, 1041, 502), box(796, 290, 1006, 500)
big.resize((256, 256), Image.LANCZOS).save('icon.png')
ims = [(big if s >= 48 else sm).resize((s, s), Image.LANCZOS).convert('RGBA') for s in (256, 128, 64, 48, 32, 16)]
ims[0].save('icon.ico', sizes=[i.size for i in ims], append_images=ims[1:])
