#!/usr/bin/env python3
"""
Android bootanimation.zip generator (1280x720, 30 fps) with an original
"TV box" mascot that dribbles a ball in, then juggles until boot finishes.

Example:
  python3 make_bootanimation.py --out out \
      --logo my_logo.png --title "ANDROID BOX" --script "Living Room Edition" \
      --tagline "Cleaned and hardened." \
      --footer "Backdoors removed, system hardened." \
      --sans-dir fonts/Poppins --script-font fonts/KaushanScript-Regular.ttf

Fonts (both OFL, from Google Fonts): Poppins (Light, LightItalic, Medium)
and Kaushan Script. Any TTF with the glyphs you need will work.

Output: out/bootanimation.zip (stored, not compressed, as Android requires)
and out/preview.png. Keep the zip small: /system often has only a few MB free.
"""
import argparse, os, zipfile
from PIL import Image, ImageDraw, ImageFont, ImageFilter
from mascot import mascot, ball

W, H, FPS = 1280, 720, 30

def ease(x): x = max(0, min(1, x)); return 1 - (1 - x) ** 3
def frac(f, a, b): return ease((f - a) / (b - a))

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--out', required=True)
    ap.add_argument('--logo', help='PNG with transparency, light-coloured for a black background')
    ap.add_argument('--brand', default='MY BRAND', help='text used when --logo is not given')
    ap.add_argument('--title', default='ANDROID BOX')
    ap.add_argument('--script', default='Home Edition', help='handwritten line')
    ap.add_argument('--tagline', default='')
    ap.add_argument('--footer', action='append', default=[], help='small footer line (repeatable)')
    ap.add_argument('--accent', default='#e22156')
    ap.add_argument('--sans-dir', required=True, help='folder with Poppins-Light/LightItalic/Medium.ttf')
    ap.add_argument('--script-font', required=True)
    ap.add_argument('--colors', type=int, default=96, help='palette size per frame (smaller zip)')
    ap.add_argument('--no-mascot', action='store_true')
    a = ap.parse_args()

    acc = tuple(int(a.accent.lstrip('#')[i:i + 2], 16) for i in (0, 2, 4))
    sd = a.sans_dir
    fTitle = ImageFont.truetype(os.path.join(sd, 'Poppins-Medium.ttf'), 38)
    fTag = ImageFont.truetype(os.path.join(sd, 'Poppins-LightItalic.ttf'), 24)
    fFoot = ImageFont.truetype(os.path.join(sd, 'Poppins-Light.ttf'), 17)
    fBrand = ImageFont.truetype(os.path.join(sd, 'Poppins-Medium.ttf'), 96)

    lw = 600
    if a.logo:
        logo = Image.open(a.logo).convert('RGBA')
        logo = logo.resize((lw, round(logo.height * lw / logo.width)), Image.LANCZOS)
    else:
        d = ImageDraw.Draw(Image.new('L', (1, 1))); b = d.textbbox((0, 0), a.brand, font=fBrand)
        logo = Image.new('RGBA', (b[2] - b[0] + 10, b[3] - b[1] + 10), (0, 0, 0, 0))
        ImageDraw.Draw(logo).text((5 - b[0], 5 - b[1]), a.brand, font=fBrand, fill=(255, 255, 255, 255))
        lw = logo.width

    # handwritten line with outline and glow
    sf = ImageFont.truetype(a.script_font, 54)
    b = ImageDraw.Draw(Image.new('L', (1, 1))).textbbox((0, 0), a.script, font=sf, stroke_width=6)
    sw, sh = b[2] - b[0] + 40, b[3] - b[1] + 40
    script = Image.new('RGBA', (sw, sh), (0, 0, 0, 0)); o = (20 - b[0], 20 - b[1])
    glow = Image.new('RGBA', (sw, sh), (0, 0, 0, 0)); ImageDraw.Draw(glow).text(o, a.script, font=sf, fill=acc + (160,))
    script.alpha_composite(glow.filter(ImageFilter.GaussianBlur(10)))
    ImageDraw.Draw(script).text(o, a.script, font=sf, fill=acc + (255,), stroke_width=5, stroke_fill=(20, 6, 14, 255))
    script = script.rotate(7, resample=Image.BICUBIC, expand=True)

    d0 = ImageDraw.Draw(Image.new('RGB', (1, 1)))
    SP = 11
    tw = sum(d0.textlength(c, font=fTitle) for c in a.title) + SP * (len(a.title) - 1)
    tb = d0.textbbox((0, 0), 'B', font=fTitle)
    LY = 135; BY = LY + logo.height + 14; bx = (W - lw) / 2 + lw - tw - 6
    box_right, box_bottom = bx + tw, BY + tb[3]
    sx = int(min(box_right - script.width * 0.55, W - 70 - script.width)); sy = int(box_bottom - script.height * 0.22)
    tagY = sy + script.height + 4; footY = tagY + (56 if a.tagline else 10)
    MS = 1.15; GY = int(BY + 100); tx = int(bx - 150)

    def frame(f, shine=None, loop=None):
        im = Image.new('RGBA', (W, H), (0, 0, 0, 255))
        k = frac(f, 0, 18)
        if k > 0:
            l = logo.copy(); l.putalpha(l.getchannel('A').point(lambda v: int(v * k)))
            im.alpha_composite(l, ((W - lw) // 2, LY + round(16 * (1 - k))))
        k = frac(f, 10, 28)
        if k > 0:
            lay = Image.new('RGBA', (W, H), (0, 0, 0, 0)); d = ImageDraw.Draw(lay); x = bx
            for c in a.title:
                d.text((x, BY + round(14 * (1 - k))), c, font=fTitle, fill=(255, 255, 255, int(255 * k))); x += d.textlength(c, font=fTitle) + SP
            im.alpha_composite(lay)
        k = frac(f, 26, 40)
        if k > 0:
            s = script.copy()
            if shine is not None:
                m = Image.new('L', s.size, 0); md = ImageDraw.Draw(m); cx = int(-60 + (s.width + 120) * shine)
                for j in range(40, 0, -1): md.line((cx - j + 30, 0, cx - j - 30, s.height), fill=int(110 * (1 - j / 40)), width=2)
                white = Image.new('RGBA', s.size, (255, 255, 255, 255))
                white.putalpha(Image.composite(m, Image.new('L', s.size, 0), s.getchannel('A').point(lambda v: 255 if v > 200 else 0)))
                s.alpha_composite(white)
            s.putalpha(s.getchannel('A').point(lambda v: int(v * k)))
            sc = 0.85 + 0.15 * k; s = s.resize((int(s.width * sc), int(s.height * sc)), Image.LANCZOS)
            im.alpha_composite(s, (sx + (script.width - s.width) // 2, sy + (script.height - s.height) // 2))
        dd = ImageDraw.Draw(im)
        k = frac(f, 38, 52)
        if k > 0 and a.tagline:
            dd.text(((W - dd.textlength(a.tagline, font=fTag)) / 2, tagY), a.tagline, font=fTag, fill=tuple(int(v * k) for v in (150, 150, 162)))
        k = frac(f, 46, 60)
        if k > 0:
            for j, ln in enumerate(a.footer):
                dd.text(((W - dd.textlength(ln, font=fFoot)) / 2, footY + j * 26), ln, font=fFoot, fill=tuple(int(v * k) for v in (100, 100, 112)))
        if not a.no_mascot:
            if loop is None:
                e = (f - 22) / 26
                if e > 0:
                    e2 = min(1, e); xpos = int(-90 + (tx + 90) * (1 - (1 - e2) ** 2)); running = e < 1
                    m = mascot((f * 0.11) % 1, run=running); m = m.resize((int(m.width * MS), int(m.height * MS)), Image.LANCZOS)
                    im.alpha_composite(m, (xpos, GY - int(81 * MS)))
                    bl = ball(xpos * 0.05, 12); im.alpha_composite(bl, (xpos + int(62 * MS) + (0 if running else 6), GY - bl.height + 1))
            else:
                L = loop % 30; kick = max(0, 1 - abs(L - 3) / 3) if L < 7 else 0
                m = mascot(loop / 60, run=False, kick=kick); m = m.resize((int(m.width * MS), int(m.height * MS)), Image.LANCZOS)
                im.alpha_composite(m, (tx, GY - int(81 * MS)))
                t = L / 30; hgt = int(46 * 4 * t * (1 - t))
                bl = ball(loop * 0.25, 12); im.alpha_composite(bl, (tx + int(62 * MS) + 6, GY - bl.height + 1 - hgt))
        return im.convert('RGB')

    def save(img, path):
        img.quantize(colors=a.colors, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE).save(path)

    out = a.out
    for p in ('part0', 'part1'): os.makedirs(os.path.join(out, p), exist_ok=True)
    for f in range(66): save(frame(f), os.path.join(out, 'part0', f'{f:03d}.png'))
    for i in range(30): save(frame(999, i / 29 * 1.1 - 0.05, loop=i), os.path.join(out, 'part1', f'{i:03d}.png'))
    frame(64).save(os.path.join(out, 'preview.png'))
    with open(os.path.join(out, 'desc.txt'), 'w') as fh: fh.write(f'{W} {H} {FPS}\nc 1 0 part0\np 0 0 part1\n')
    zp = os.path.join(out, 'bootanimation.zip')
    with zipfile.ZipFile(zp, 'w', zipfile.ZIP_STORED) as z:
        z.write(os.path.join(out, 'desc.txt'), 'desc.txt')
        for p in ('part0', 'part1'):
            for n in sorted(os.listdir(os.path.join(out, p))): z.write(os.path.join(out, p, n), f'{p}/{n}')
    print(f'{zp}: {os.path.getsize(zp) / 1e6:.1f} MB')

if __name__ == '__main__':
    main()
