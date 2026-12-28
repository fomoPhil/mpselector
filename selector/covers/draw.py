#!/usr/bin/env python3
"""Draws the covers MP Selector has for firmware whose maker ships none.

usage: uvx --with pillow python selector/covers/draw.py [contact sheet.png]
Needs rsvg-convert and the macOS font DIN Condensed. Writes one
96 x 96 RGB565 file per cover next to this script. Melodee, RHYTHMER OS and SampQOL
have older drawings of their own, so they are not redrawn here. All of it is original
art: no maker's logo, screen or character is in it."""
import math
from pathlib import Path
import subprocess
import sys
import tempfile
from PIL import Image

HERE = Path(__file__).resolve().parent
SCALE = 8


def rect(x, y, w, h, fill, more=''):
    return f'<rect x="{x}" y="{y}" width="{w}" height="{h}" fill="{fill}" {more}/>'


def circle(x, y, r, fill, more=''):
    return f'<circle cx="{x:.2f}" cy="{y:.2f}" r="{r}" fill="{fill}" {more}/>'


def poly(points, fill, more=''):
    return f'<polygon points="{" ".join(f"{x:.2f},{y:.2f}" for x, y in points)}" fill="{fill}" {more}/>'


def path(d, fill='none', more=''):
    return f'<path d="{d}" fill="{fill}" {more}/>'


def title(text, y, size, fill):
    return f'<text x="48" y="{y}" font-family="DIN Condensed" font-weight="bold" font-size="{size}" text-anchor="middle" fill="{fill}">{text}</text>'


def fade(name, top, bottom, across=False):
    return (f'<linearGradient id="{name}" x1="0" y1="0" x2="{int(across)}" y2="{int(not across)}">'
            f'<stop offset="0" stop-color="{top}"/><stop offset="1" stop-color="{bottom}"/></linearGradient>')


def pixels(rows, colors, x, y, size):
    return ''.join(rect(x + i * size, y + j * size, size, size, colors[c])
                   for j, row in enumerate(rows) for i, c in enumerate(row) if c in colors)


def mpc_600_s():
    """Sixteen-pad sampler, one pad hit."""
    out = rect(0, 0, 96, 96, '#d8cfbd') + rect(0, 0, 96, 70, '#c9bfab')
    for row in range(3):
        for col in range(4):
            x, y, hit = 9 + col * 20, 7 + row * 20, (row, col) == (1, 2)
            out += rect(x, y + 1, 18, 18, '#8d8474', 'rx="2"') + rect(x, y, 18, 17, '#e2452e' if hit else '#3a3937', 'rx="2"')
            out += rect(x + 2, y + 1.5, 14, 2, '#ff9a7d' if hit else '#5c5a56', 'rx="1"')
    return out + title('MPC 600 S', 91, 25, '#2c2b29')


def dfos():
    """Sixteen tracks on a mixer."""
    out = rect(0, 0, 96, 96, '#0d0e11')
    for i, n in enumerate((5, 8, 11, 7, 9, 13, 10, 6, 8, 12, 14, 9, 6, 10, 7, 4)):
        for k in range(14):
            color = ('#fff3cf' if k == n - 1 else '#ffb31a' if k < n - 1 and k > 6 else '#e0761a') if k < n else '#1d2026'
            out += rect(9 + i * 5, 61 - k * 4, 4, 3, color)
    return out + title('DFOS', 91, 30, '#ffffff')


def dsb():
    """A loop chopped into slices."""
    out = rect(0, 0, 96, 96, '#0f3d3e')
    for i in range(8):
        a, b = math.radians(i * 45 - 87), math.radians(i * 45 - 48)
        push = 6 if i in (0, 5) else 1
        dx, dy = (push * math.cos((a + b) / 2), push * math.sin((a + b) / 2))
        x = lambda r, t: 48 + dx + r * math.cos(t)
        y = lambda r, t: 36 + dy + r * math.sin(t)
        d = (f'M{x(11, a):.2f} {y(11, a):.2f}L{x(26, a):.2f} {y(26, a):.2f}A26 26 0 0 1 {x(26, b):.2f} {y(26, b):.2f}'
             f'L{x(11, b):.2f} {y(11, b):.2f}A11 11 0 0 0 {x(11, a):.2f} {y(11, a):.2f}Z')
        out += path(d, '#ff6d4d' if i in (0, 5) else '#f4e7c9' if i % 2 else '#d9c69b')
    return out + title('DSB', 92, 28, '#f4e7c9')


def hdslaveos():
    """A synth knob turned up."""
    out = '<defs>' + fade('k', '#5b34a8', '#1c1036') + '</defs>' + rect(0, 0, 96, 96, '#0d0717')
    for i in range(23):
        t = math.radians(135 + i * 270 / 22)
        color = '#c792ff' if i < 16 else '#38225c'
        out += f'<line x1="{48 + 27 * math.cos(t):.2f}" y1="{39 + 27 * math.sin(t):.2f}" x2="{48 + 34 * math.cos(t):.2f}" y2="{39 + 34 * math.sin(t):.2f}" stroke="{color}" stroke-width="2.4"/>'
    t = math.radians(135 + 15 * 270 / 22)
    out += circle(48, 39, 22, '#241344') + circle(48, 39, 19, 'url(#k)')
    out += f'<line x1="{48 + 7 * math.cos(t):.2f}" y1="{39 + 7 * math.sin(t):.2f}" x2="{48 + 18 * math.cos(t):.2f}" y2="{39 + 18 * math.sin(t):.2f}" stroke="#fff" stroke-width="3.4" stroke-linecap="round"/>'
    return out + title('hdslaveOS', 90, 23, '#d9b8ff')


def samplos():
    """A record with a red label."""
    out = rect(0, 0, 96, 96, '#c81e2b') + circle(48, 38, 33, '#130c0e')
    for r in (29, 25.5, 22, 18.5):
        out += circle(48, 38, r, 'none', 'stroke="#3b2a2d" stroke-width="1"')
    out += path('M48 38L22 16A33 33 0 0 1 34 8.2Z', '#ffffff', 'opacity=".16"') + path('M48 38L74 60A33 33 0 0 1 62 67.8Z', '#ffffff', 'opacity=".16"')
    out += circle(48, 38, 13.5, '#fff1e4')
    for i, h in enumerate((5, 11, 16, 8, 13, 6)):
        out += rect(39.5 + i * 3, 38 - h / 2, 2, h, '#c81e2b')
    return out + title('SamplOS', 92, 24, '#fff1e4')


def oddform():
    """One form is odd."""
    out = rect(0, 0, 96, 96, '#efeade')
    for row in range(3):
        for col in range(4):
            x, y = 15 + col * 22, 14 + row * 21
            if (row, col) == (1, 2):
                star = [(x + (13 if k % 2 == 0 else 7.5) * math.cos(math.radians(k * 22.5 + 8)), y + (13 if k % 2 == 0 else 7.5) * math.sin(math.radians(k * 22.5 + 8))) for k in range(16)]
                out += poly(star, '#ff2e88')
            else:
                out += circle(x, y, 8.5, '#17181c')
    return out + title('0DDFORM', 92, 25, '#17181c')


def minimod():
    """A live loop with its playhead."""
    loop = 'M48 38C39 22 32 19 27 19A19 19 0 0 0 27 57C32 57 39 54 48 38S64 19 69 19A19 19 0 0 1 69 57C64 57 57 54 48 38'
    out = rect(0, 0, 96, 96, '#f2b632') + path(loop, more='stroke="#1a1a1f" stroke-width="11" stroke-linejoin="round"')
    out += path(loop, more='stroke="#f2b632" stroke-width="1.6" stroke-dasharray="3 3"')
    return out + circle(69, 19, 8.5, '#f2b632') + circle(69, 19, 6.5, '#e23d28') + title('MINIMOD', 91, 25, '#1a1a1f')


def arpeggigator():
    """A gator with a rising arpeggio in its jaws."""
    out = '<defs>' + fade('s', '#1d6b57', '#0d3a33') + '</defs>' + rect(0, 0, 96, 96, 'url(#s)')
    skin, dark, teeth = '#8fd14f', '#5c9c33', '#fdf8e3'
    # Lower jaw, then the notes, then the upper jaw.
    out += path('M4 46L16 42L90 57Q94 60 90 64L20 70Q4 68 4 56Z', dark)
    for i in range(6):
        x = 28 + i * 10
        out += poly([(x, 45.2 + i * 2), (x + 3.5, 38.5 + i * 2), (x + 7, 46.6 + i * 2)], teeth)
    out += path('M4 48L4 26Q6 14 18 13Q24 5 32 12L36 17L78 5Q90 3 92 11Q92 16 86 18L30 36L16 44Z', skin)
    for i in range(5):
        x, y = 34 + i * 10.5, 34.2 - i * 3.35
        out += poly([(x, y), (x + 5.5, y + 6), (x + 7.4, y - 2.3)], teeth)
    out += circle(25, 16, 5.2, '#fdf8e3') + rect(24, 12.5, 2.4, 7, '#17241c', 'rx="1.2"') + circle(83, 9, 1.6, dark)
    for i in range(4):
        out += rect(50 + i * 11, 43 - i * 5, 9, 5, '#ffd23e', 'rx="1"')
    return out + title('ARPEGGIGATOR', 90, 19, '#fdf8e3')


def emupler():
    """A cartridge that plays."""
    out = rect(0, 0, 96, 96, '#232a6b')
    for y in range(0, 70, 6):
        out += rect(0, y, 96, 1, '#2d3580')
    out += rect(20, 7, 56, 54, '#141a47') + rect(18, 5, 56, 54, '#ff7f6a') + rect(18, 5, 56, 3, '#ffb3a3')
    for i in range(5):
        out += rect(25 + i * 9, 10, 6, 3, '#c9523f')
    out += rect(24, 17, 44, 32, '#141a47') + rect(26, 19, 40, 28, '#5df0c8')
    for i in range(9):
        out += rect(39 + i * 2, 23 + i, 2, 20 - i * 2 if i < 9 else 2, '#141a47')
    out += rect(26, 53, 40, 9, '#c9523f') + ''.join(rect(28 + i * 6, 55, 4, 7, '#ffd98a') for i in range(6))
    return out + title('EMUPLER', 91, 25, '#5df0c8')


def mpctracker():
    """Eight tracks of a pattern with the cursor row."""
    out = rect(0, 0, 96, 96, '#07130f')
    lit = {0: '0457', 1: '26', 2: '0135', 3: '7', 4: '0246', 5: '35', 6: '0127', 7: '46', 8: '025', 9: '17', 10: '034'}
    for row in range(11):
        y = 5 + row * 6
        if row == 4:
            out += rect(0, y - 1.5, 96, 7, '#1d5a45')
        for col in range(8):
            on = str(col) in lit[row]
            color = ('#ffffff' if row == 4 else '#3df29b' if col % 2 == 0 else '#1fb8a8') if on else '#4c9a80' if row == 4 else '#143a2e'
            out += rect(5 + col * 11, y, 9, 4, color)
    out += rect(48, 27.5, 11, 7, '#ff9d2e')
    return out + rect(0, 73, 96, 23, '#3df29b') + title('MPCTRACKER', 91, 21, '#07130f')


def epicycle():
    """The path of a wheel rolling around a wheel."""
    out = '<defs>' + fade('p', '#ff8ad1', '#58d7ff', True) + '</defs>' + rect(0, 0, 96, 96, '#171034')
    at = lambda t: (48 + 22 * math.cos(t) + 11.5 * math.cos(-6 * t), 37 + 22 * math.sin(t) + 11.5 * math.sin(-6 * t))
    points = ' '.join(f'{x:.2f},{y:.2f}' for x, y in (at(math.radians(i)) for i in range(361)))
    out += circle(48, 37, 22, 'none', 'stroke="#4a3a86" stroke-width="1"')
    out += f'<polyline points="{points}" fill="none" stroke="url(#p)" stroke-width="2.2"/>'
    for degrees, r in ((12, 5), (128, 4), (246, 4.4)):
        out += circle(*at(math.radians(degrees)), r, '#ffd23e')
    return out + title('EPICYCLE', 92, 24, '#f4eaff')


def beat_train():
    """A train coming down the note lanes."""
    out = '<defs>' + fade('d', '#ff8f3f', '#e8453c') + '</defs>' + rect(0, 0, 96, 96, 'url(#d)')
    out += poly([(40, 40), (56, 40), (104, 96), (-8, 96)], '#251a3a')
    for i, color in enumerate(('#ffd23e', '#4fe0d0', '#ff6fae', '#ffffff')):
        y = 75 + i * 5.6
        half = 5 + (y - 40) * .84
        out += rect(48 - half, y, half * 2, 3, color)
    for a, b in ((44, 20), (52, 76)):
        out += f'<line x1="{a}" y1="40" x2="{b}" y2="98" stroke="#e8e3f2" stroke-width="3"/>'
    out += rect(23, 27, 50, 46, '#251a3a', 'rx="12"') + rect(25, 29, 46, 41, '#fff4df', 'rx="10"')
    out += rect(30, 33, 17, 14, '#2b3a67', 'rx="3"') + rect(49, 33, 17, 14, '#2b3a67', 'rx="3"') + poly([(33, 45), (39, 35), (43, 35), (37, 45)], '#6f8fd6')
    out += rect(25, 51, 46, 6, '#e8453c') + circle(34, 63, 4, '#ffd23e') + circle(62, 63, 4, '#ffd23e') + rect(42, 61, 12, 4, '#2b3a67', 'rx="1"')
    return out + title('BEAT-TRAIN', 23, 24, '#251a3a')


def mpc_furnace():
    """A fire made of note bars."""
    out = rect(0, 0, 96, 96, '#2a2326') + path('M13 71V38A35 33 0 0 1 83 38V71Z', '#5a4a4a') + path('M18 71V39A30 28 0 0 1 78 39V71Z', '#170b0a')
    for i, n in enumerate((3, 6, 5, 9, 12, 10, 13, 8, 10, 6, 7, 4)):
        for k in range(n):
            part = k / n
            color = '#fff0a8' if part < .25 and 2 < i < 9 else '#ffc53a' if part < .5 else '#ff8a24' if part < .78 else '#e2401f'
            out += rect(21.5 + i * 4.5, 67 - k * 3.8, 3.7, 3.1, color)
    return out + rect(9, 71, 78, 3, '#7b6766') + title('FURNACE', 92, 24, '#ffc53a')


def gen1recomp():
    """Red, blue and yellow cartridges in tall grass."""
    out = rect(0, 0, 96, 96, '#d5e59b')
    for i, (color, light) in enumerate((('#d63b36', '#f28a80'), ('#3566c9', '#8db0f5'), ('#eebc2c', '#ffe697'))):
        x, y = 9 + i * 27, (14, 7, 14)[i]
        out += rect(x, y, 24, 40, '#24402d') + rect(x + 1.5, y + 1.5, 21, 40, color) + rect(x + 1.5, y + 1.5, 21, 3, light)
        out += rect(x + 5, y + 9, 14, 13, '#f7f4e4') + rect(x + 7, y + 11, 10, 2, color) + rect(x + 7, y + 15, 7, 2, '#a9a58f')
    tuft = ('.d..d..d', 'dl.dl.dl', 'dlldlldl', 'dlllllll')
    out += ''.join(pixels(tuft, {'d': '#2f6b3a', 'l': '#6bab45'}, i * 16, 41, 2) for i in range(6)) + rect(0, 49, 96, 12, '#6bab45')
    out += ''.join(pixels(tuft, {'d': '#24402d', 'l': '#4d8f3f'}, i * 16 - 6, 49, 2) for i in range(7)) + rect(0, 57, 96, 39, '#4d8f3f') + ''.join(rect(x, y, 2, 4, '#2f6b3a') for x, y in ((8, 60), (30, 63), (52, 60), (74, 63), (88, 60)))
    return out + rect(0, 70, 96, 26, '#24402d') + title('GEN1 RECOMP', 89.5, 20, '#d5e59b')


def tic_80():
    """Three in a row, in pixels."""
    out = rect(0, 0, 96, 96, '#1a1c2c')
    cross, ring = ('x...x', '.x.x.', '..x..', '.x.x.', 'x...x'), ('.xxx.', 'x...x', 'x...x', 'x...x', '.xxx.')
    for i in (1, 2):
        out += rect(14 + i * 22 + 1, 6, 2, 64, '#566c86') + rect(16, 4 + i * 22 - 1, 64, 2, '#566c86')
    board = ('XOO', '.XO', 'O.X')
    for row in range(3):
        for col in range(3):
            what = board[row][col]
            if what != '.':
                color = '#ffcd75' if what == 'X' else '#41a6f6'
                out += pixels(cross if what == 'X' else ring, {'x': color}, 18 + col * 22, 6 + row * 22, 3)
    return out + title('TIC-80', 92, 26, '#f4f4f4')


def cave_story():
    """A lit door deep in a cave."""
    out = '<defs>' + fade('c', '#2b4a78', '#101a36') + '</defs>' + rect(0, 0, 96, 96, 'url(#c)')
    out += poly([(0, 0), (96, 0), (96, 30), (88, 22), (84, 34), (76, 16), (68, 26), (62, 12), (52, 18), (44, 10), (36, 24), (30, 14), (22, 36), (14, 18), (8, 28), (0, 20)], '#1c2c52')
    out += poly([(0, 0), (96, 0), (96, 16), (90, 10), (82, 20), (74, 7), (60, 12), (52, 5), (40, 12), (26, 6), (18, 20), (10, 9), (0, 14)], '#0b1022')
    out += poly([(28, 62), (68, 62), (90, 72), (6, 72)], '#f7b955', 'opacity=".35"') + rect(36, 34, 24, 30, '#0b1022') + path('M39 64V44A9 9 0 0 1 57 44V64Z', '#ffd98a')
    out += path('M43 64V46A5 5 0 0 1 53 46V64Z', '#fff6d8')
    out += poly([(0, 40), (10, 46), (18, 58), (30, 62), (30, 72), (0, 72)], '#0b1022') + poly([(96, 44), (84, 50), (78, 60), (66, 63), (66, 72), (96, 72)], '#0b1022')
    out += rect(0, 70, 96, 26, '#0b1022') + rect(72, 33, 2, 2, '#bfe3ff') + rect(20, 42, 2, 2, '#bfe3ff') + rect(80, 40, 2, 2, '#7fa8d8')
    return out + title('CAVE STORY', 90, 22, '#ffd98a')


def sampleterm():
    """A prompt drawn on pads."""
    out = rect(0, 0, 96, 96, '#101512')
    prompt = ('.x.......', '..x......', '...x.....', '..x......', '.x..ccc..', '.........')
    for row, line in enumerate(prompt):
        for col, c in enumerate(line):
            x, y = 4 + col * 10, 7 + row * 10
            out += rect(x, y, 8, 8, {'x': '#4dff88', 'c': '#ffffff', '.': '#25302a'}[c], 'rx="1"')
    return out + title('SampleTERM', 91, 22, '#4dff88')


COVERS = {'mpc600s': mpc_600_s, 'dfos': dfos, 'dsb': dsb, 'hdslaveos': hdslaveos, 'samplos': samplos, '0ddform': oddform,
          'minimod': minimod, 'arpeggigator': arpeggigator, 'emupler': emupler, 'mpctracker': mpctracker, 'epicycle': epicycle,
          'beattrain': beat_train, 'furnace': mpc_furnace, 'gen1recomp': gen1recomp, 'tic80': tic_80, 'cavestory': cave_story,
          'sampleterm': sampleterm}


def rgb565(image):
    data = image.tobytes()
    return b''.join(((r >> 3) << 11 | (g >> 2) << 5 | b >> 3).to_bytes(2, 'little') for r, g, b in zip(data[::3], data[1::3], data[2::3]))


def picture(data):
    image = Image.new('RGB', (96, 96))
    values = [int.from_bytes(data[i:i + 2], 'little') for i in range(0, len(data), 2)]
    image.putdata([((v >> 11) * 255 // 31, (v >> 5 & 63) * 255 // 63, (v & 31) * 255 // 31) for v in values])
    return image


def main():
    with tempfile.TemporaryDirectory() as tmp:
        for name, draw in COVERS.items():
            svg, png = Path(tmp) / f'{name}.svg', Path(tmp) / f'{name}.png'
            svg.write_text(f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 96 96">{draw()}</svg>')
            subprocess.run(['rsvg-convert', '-w', str(96 * SCALE), '-h', str(96 * SCALE), '-o', str(png), str(svg)], check=True)
            with Image.open(png) as big:
                (HERE / f'{name}.rgb565').write_bytes(rgb565(big.convert('RGB').resize((96, 96), Image.BOX)))
    if len(sys.argv) > 1:
        files = sorted(HERE.glob('*.rgb565'))
        sheet = Image.new('RGB', (5 * 300, (len(files) + 4) // 5 * 300), '#0b0b0d')
        for i, file in enumerate(files):
            sheet.paste(picture(file.read_bytes()).resize((288, 288), Image.NEAREST), (i % 5 * 300 + 6, i // 5 * 300 + 6))
        sheet.save(sys.argv[1])


if __name__ == '__main__':
    main()
