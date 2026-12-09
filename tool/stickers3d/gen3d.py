"""3D-Sticker (Rider mit Helm, Anzug, Handschuhen) – erzeugt SVG + PNG (512 px).
Aufruf: python3 gen3d.py  → assets/stickers/<name>.png
Die 3D-Wirkung entsteht durch Verläufe, Glanzlichter und weiche Schatten (SVG-Filter),
darum werden PNGs ausgeliefert (Flutter-SVG kann keine Filter)."""
import os, subprocess

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, '..', '..', 'assets', 'stickers')
SRC = os.path.join(HERE, 'svg')
os.makedirs(SRC, exist_ok=True)

DEFS = '''
<filter id="blur2" x="-20%" y="-20%" width="140%" height="140%"><feGaussianBlur stdDeviation="2"/></filter>
<filter id="blur6" x="-30%" y="-30%" width="160%" height="160%"><feGaussianBlur stdDeviation="6"/></filter>
<filter id="blur12" x="-40%" y="-40%" width="180%" height="180%"><feGaussianBlur stdDeviation="12"/></filter>
<filter id="drop" x="-20%" y="-20%" width="140%" height="150%">
  <feGaussianBlur in="SourceAlpha" stdDeviation="9"/><feOffset dy="10" result="b"/>
  <feComponentTransfer><feFuncA type="linear" slope="0.45"/></feComponentTransfer>
  <feMerge><feMergeNode/><feMergeNode in="SourceGraphic"/></feMerge></filter>
<filter id="outline" x="-10%" y="-10%" width="120%" height="120%">
  <feMorphology in="SourceAlpha" operator="dilate" radius="9" result="d"/>
  <feFlood flood-color="#FFFFFF"/><feComposite in2="d" operator="in" result="w"/>
  <feMerge><feMergeNode in="w"/><feMergeNode in="SourceGraphic"/></feMerge></filter>

<radialGradient id="shell" cx="0.36" cy="0.26" r="0.85">
  <stop offset="0" stop-color="#5A5F6A"/><stop offset="0.35" stop-color="#23262C"/><stop offset="1" stop-color="#060708"/></radialGradient>
<linearGradient id="visor" x1="0.05" y1="0.1" x2="0.95" y2="0.95">
  <stop offset="0" stop-color="#FFF27E"/><stop offset="0.25" stop-color="#FFB52B"/><stop offset="0.5" stop-color="#FF5B1E"/>
  <stop offset="0.75" stop-color="#E5234A"/><stop offset="1" stop-color="#7E1766"/></linearGradient>
<linearGradient id="irid" x1="0" y1="0" x2="1" y2="0">
  <stop offset="0" stop-color="#6FF0C0"/><stop offset="0.35" stop-color="#F6EA6A"/><stop offset="0.7" stop-color="#FF9A3C"/><stop offset="1" stop-color="#B96CFF"/></linearGradient>
<radialGradient id="skin" cx="0.5" cy="0.42" r="0.65">
  <stop offset="0" stop-color="#F6CDAA"/><stop offset="0.7" stop-color="#E3A884"/><stop offset="1" stop-color="#B9785A"/></radialGradient>
<radialGradient id="bala" cx="0.5" cy="0.5" r="0.6">
  <stop offset="0.6" stop-color="#2A2C31"/><stop offset="1" stop-color="#0E0F12"/></radialGradient>
<radialGradient id="iris" cx="0.45" cy="0.4" r="0.6">
  <stop offset="0" stop-color="#9C7650"/><stop offset="0.7" stop-color="#5E3F25"/><stop offset="1" stop-color="#2E1E12"/></radialGradient>
<linearGradient id="suit" x1="0" y1="0" x2="0" y2="1">
  <stop offset="0" stop-color="#FF7A3A"/><stop offset="0.5" stop-color="#FF4F16"/><stop offset="1" stop-color="#C9370B"/></linearGradient>
<linearGradient id="suitDark" x1="0" y1="0" x2="0" y2="1">
  <stop offset="0" stop-color="#3B3E45"/><stop offset="1" stop-color="#0B0C0F"/></linearGradient>
<radialGradient id="leather" cx="0.35" cy="0.3" r="0.9">
  <stop offset="0" stop-color="#55585F"/><stop offset="0.45" stop-color="#1E2025"/><stop offset="1" stop-color="#050506"/></radialGradient>
<linearGradient id="finger" x1="0" y1="0" x2="1" y2="0">
  <stop offset="0" stop-color="#0A0B0D"/><stop offset="0.35" stop-color="#4C4F57"/><stop offset="0.55" stop-color="#25272C"/><stop offset="1" stop-color="#060607"/></linearGradient>
<linearGradient id="carbon" x1="0" y1="0" x2="0" y2="1">
  <stop offset="0" stop-color="#6A6E78"/><stop offset="1" stop-color="#15171A"/></linearGradient>
<radialGradient id="gloss" cx="0.5" cy="0.5" r="0.5">
  <stop offset="0" stop-color="#FFFFFF" stop-opacity="0.95"/><stop offset="1" stop-color="#FFFFFF" stop-opacity="0"/></radialGradient>
<radialGradient id="shade" cx="0.5" cy="0.5" r="0.5">
  <stop offset="0" stop-color="#000000" stop-opacity="0.55"/><stop offset="1" stop-color="#000000" stop-opacity="0"/></radialGradient>
'''

def doc(body, outline=True):
    inner = f'<g filter="url(#drop)"><g filter="url(#outline)">{body}</g></g>' if outline else f'<g filter="url(#drop)">{body}</g>'
    return f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 512 512" width="512" height="512"><defs>{DEFS}</defs>{inner}</svg>'

# ------------------------------------------------------------------ Körper
def body():
    return '''
<path d="M38 520 C46 410 120 360 256 356 C392 360 466 410 474 520 Z" fill="url(#suit)"/>
<path d="M38 520 C44 440 80 392 140 372 C120 420 112 470 116 520 Z" fill="url(#suitDark)"/>
<path d="M474 520 C468 440 432 392 372 372 C392 420 400 470 396 520 Z" fill="url(#suitDark)"/>
<path d="M150 372 C138 420 132 470 136 520" stroke="#FFFFFF" stroke-width="14" fill="none" opacity="0.92"/>
<path d="M362 372 C374 420 380 470 376 520" stroke="#FFFFFF" stroke-width="14" fill="none" opacity="0.92"/>
<path d="M196 362 C226 392 286 392 316 362 L310 420 C280 440 232 440 202 420 Z" fill="url(#suitDark)"/>
<path d="M214 380 C240 398 272 398 298 380" stroke="#FF5B1E" stroke-width="5" fill="none"/>
<path d="M256 400 L256 520" stroke="#0B0C0F" stroke-width="5" opacity="0.6"/>
<ellipse cx="130" cy="410" rx="60" ry="22" fill="url(#gloss)" opacity="0.35" transform="rotate(-25 130 410)"/>
<ellipse cx="380" cy="410" rx="50" ry="18" fill="url(#gloss)" opacity="0.25" transform="rotate(25 380 410)"/>'''

# ------------------------------------------------------------------ Helm
def helmet(face=None, visor_open=False):
    """face: SVG für das Gesicht (nur bei offenem Visier)"""
    s = '''
<ellipse cx="256" cy="372" rx="150" ry="26" fill="url(#shade)" opacity="0.7"/>
<path d="M104 230 C104 120 170 52 256 52 C342 52 408 120 408 230 C408 300 392 340 366 362 C330 384 182 384 146 362 C120 340 104 300 104 230 Z" fill="url(#shell)"/>
<path d="M300 60 C360 80 400 136 404 210" stroke="#8C93A0" stroke-width="5" fill="none" opacity="0.45" filter="url(#blur2)"/>
<path d="M236 56 C232 86 232 116 236 140 M276 56 C280 86 280 116 276 140" stroke="#E2302A" stroke-width="4" fill="none" stroke-linecap="round" opacity="0.9"/>
<g><path d="M150 112 l30 -10 l8 22 l-30 8 Z" fill="#14161A"/><path d="M150 112 l30 -10" stroke="#5E636D" stroke-width="3"/>
<path d="M362 112 l-30 -10 l-8 22 l30 8 Z" fill="#14161A"/><path d="M362 112 l-30 -10" stroke="#5E636D" stroke-width="3"/></g>
<ellipse cx="186" cy="104" rx="62" ry="26" fill="url(#gloss)" opacity="0.75" transform="rotate(-28 186 104)"/>
<ellipse cx="170" cy="96" rx="20" ry="8" fill="#FFFFFF" opacity="0.8" transform="rotate(-30 170 96)"/>
'''
    port = 'M126 186 C150 140 362 140 386 186 L376 292 C332 312 180 312 136 292 Z'
    if not visor_open:
        s += f'''
<path d="{port}" fill="url(#visor)"/>
<clipPath id="vc"><path d="{port}"/></clipPath>
<g clip-path="url(#vc)">
  <path d="M120 250 L190 214 L232 238 L282 200 L330 234 L392 214 L392 320 L120 320 Z" fill="#3A0A20" opacity="0.32"/>
  <path d="M256 232 L210 320 M256 232 L302 320" stroke="#FFE7A0" stroke-width="5" opacity="0.45"/>
  <path d="M150 182 C200 158 300 156 362 180" stroke="#FFFFFF" stroke-width="22" opacity="0.55" fill="none" filter="url(#blur6)"/>
  <path d="M168 200 C220 178 286 176 330 188" stroke="#FFFFFF" stroke-width="6" opacity="0.9" fill="none" stroke-linecap="round"/>
  <ellipse cx="340" cy="270" rx="40" ry="16" fill="url(#gloss)" opacity="0.35"/>
</g>
<path d="M126 186 C150 140 362 140 386 186" stroke="url(#irid)" stroke-width="9" fill="none" stroke-linecap="round"/>
<path d="{port}" fill="none" stroke="#0B0C0F" stroke-width="6"/>
<text x="256" y="282" text-anchor="middle" font-family="DejaVu Sans" font-weight="bold" font-style="italic" font-size="22" fill="#FFF4D6" opacity="0.75">51_BRANDY</text>
'''
    else:
        s += f'''
<path d="{port}" fill="url(#bala)"/>
<clipPath id="pc"><path d="{port}"/></clipPath>
<g clip-path="url(#pc)">{face or ''}</g>
<path d="{port}" fill="none" stroke="#0B0C0F" stroke-width="7"/>
<path d="M112 168 C140 70 372 70 400 168 C350 134 162 134 112 168 Z" fill="url(#visor)"/>
<path d="M112 168 C140 70 372 70 400 168" stroke="url(#irid)" stroke-width="7" fill="none"/>
<path d="M150 124 C200 96 300 92 352 112" stroke="#FFFFFF" stroke-width="7" opacity="0.85" fill="none" stroke-linecap="round"/>
<path d="M112 168 C162 134 350 134 400 168" stroke="#0B0C0F" stroke-width="6" fill="none"/>
'''
    # Kinnteil
    s += '''
<path d="M136 292 C180 312 332 312 376 292 L362 352 C330 382 182 382 150 352 Z" fill="url(#shell)"/>
<path d="M142 300 C186 318 326 318 370 300" stroke="#5E636D" stroke-width="3" fill="none" opacity="0.6"/>
<g fill="#08090A"><rect x="222" y="322" width="14" height="30" rx="5"/><rect x="242" y="324" width="12" height="30" rx="5"/><rect x="258" y="324" width="12" height="30" rx="5"/><rect x="276" y="322" width="14" height="30" rx="5"/></g>
<path d="M200 362 C236 376 276 376 312 362" stroke="#E2302A" stroke-width="4" fill="none"/>
<text x="118" y="300" font-family="DejaVu Sans" font-weight="bold" font-style="italic" font-size="30" fill="#E2302A" transform="rotate(-28 128 296)">51</text>
'''
    return s

def face(eyes, brows, cheeks=True):
    s = '''<rect x="150" y="176" width="212" height="140" rx="60" fill="url(#skin)"/>
<path d="M150 296 C200 286 312 286 362 296 L362 320 L150 320 Z" fill="#2A2C31"/>
<path d="M246 268 C252 288 260 288 266 268" fill="#C98864" opacity="0.8"/>'''
    if cheeks:
        s += '<ellipse cx="196" cy="268" rx="22" ry="12" fill="#E8806A" opacity="0.35" filter="url(#blur6)"/><ellipse cx="316" cy="268" rx="22" ry="12" fill="#E8806A" opacity="0.35" filter="url(#blur6)"/>'
    s += '<ellipse cx="256" cy="186" rx="110" ry="20" fill="#000" opacity="0.25" filter="url(#blur6)"/>'
    return s + brows + eyes

def eye(cx, cy, look=(0, 0), lid=0.0):
    """offenes Auge mit Lid (0 = offen, 0.5 = halb zu)"""
    lx, ly = look
    e = f'''<ellipse cx="{cx}" cy="{cy}" rx="21" ry="16" fill="#FFFFFF"/>
<circle cx="{cx+lx}" cy="{cy+ly}" r="11" fill="url(#iris)"/><circle cx="{cx+lx}" cy="{cy+ly}" r="5" fill="#120A05"/>
<circle cx="{cx+lx-4}" cy="{cy+ly-4}" r="3.2" fill="#FFFFFF"/>'''
    if lid > 0:
        h = 32 * lid
        e += f'<path d="M{cx-23} {cy-17} h46 v{h} C{cx+12} {cy-17+h+6} {cx-12} {cy-17+h+6} {cx-23} {cy-17+h} Z" fill="#E0A27E"/>'
        e += f'<path d="M{cx-22} {cy-16+h} C{cx-10} {cy-12+h+4} {cx+10} {cy-12+h+4} {cx+22} {cy-16+h}" stroke="#5A3A28" stroke-width="3" fill="none"/>'
    else:
        e += f'<path d="M{cx-22} {cy-4} C{cx-14} {cy-18} {cx+14} {cy-18} {cx+22} {cy-4}" stroke="#3A2618" stroke-width="3.5" fill="none" stroke-linecap="round"/>'
    return e

def eye_happy(cx, cy):
    return f'<path d="M{cx-20} {cy+6} C{cx-12} {cy-14} {cx+12} {cy-14} {cx+20} {cy+6}" stroke="#2A1A10" stroke-width="7" fill="none" stroke-linecap="round"/>'

def crow(cx, cy, side):
    d = 1 if side > 0 else -1
    return f'<path d="M{cx+d*26} {cy-4} l{d*12} -6 M{cx+d*27} {cy+3} l{d*13} 1 M{cx+d*25} {cy+10} l{d*11} 7" stroke="#B57458" stroke-width="3" stroke-linecap="round"/>'

def brows(kind):
    B = '#3B2A20'
    if kind == 'up':
        return f'<path d="M180 208 C196 192 218 192 232 200 M280 200 C294 192 316 192 332 208" stroke="{B}" stroke-width="10" fill="none" stroke-linecap="round"/>'
    if kind == 'sad':
        return f'<path d="M182 210 C198 208 216 200 232 194 M280 194 C296 200 314 208 330 210" stroke="{B}" stroke-width="10" fill="none" stroke-linecap="round"/>'
    if kind == 'tired':
        return f'<path d="M182 212 C198 208 216 208 232 210 M280 210 C296 208 314 208 330 212" stroke="{B}" stroke-width="9" fill="none" stroke-linecap="round"/>'
    if kind == 'wink':
        return f'<path d="M180 206 C196 194 218 194 232 202 M280 210 C296 206 314 206 332 212" stroke="{B}" stroke-width="10" fill="none" stroke-linecap="round"/>'
    return f'<path d="M182 210 C198 200 218 200 232 206 M280 206 C294 200 314 200 330 210" stroke="{B}" stroke-width="10" fill="none" stroke-linecap="round"/>'

# ------------------------------------------------------------------ Handschuhe
def fingerpath(x, y, w, h, rot, ox, oy):
    return (f'<g transform="rotate({rot} {ox} {oy})"><rect x="{x}" y="{y}" width="{w}" height="{h}" rx="{w/2}" fill="url(#finger)"/>'
            f'<rect x="{x+w*0.18}" y="{y+8}" width="{w*0.64}" height="{h*0.35}" rx="{w*0.3}" fill="url(#carbon)" opacity="0.85"/>'
            f'<path d="M{x+w*0.3} {y+12} v{h*0.3}" stroke="#FFFFFF" stroke-width="3" opacity="0.35" stroke-linecap="round"/>'
            f'<path d="M{x+3} {y+h*0.55} h{w-6}" stroke="#E2302A" stroke-width="2" stroke-dasharray="4 4"/></g>')

def glove(kind, tx, ty, rot=0, scale=1.0):
    g = f'<g transform="translate({tx} {ty}) rotate({rot}) scale({scale})">'
    palm = '''<path d="M-56 -10 C-58 -34 -40 -46 0 -46 C40 -46 58 -34 56 -10 L52 50 C40 66 -40 66 -52 50 Z" fill="url(#leather)"/>
<path d="M-40 -30 C-20 -40 20 -40 40 -30 L36 0 C20 8 -20 8 -36 0 Z" fill="url(#carbon)" opacity="0.9"/>
<path d="M-30 -26 C-10 -34 12 -34 28 -28" stroke="#FFFFFF" stroke-width="4" opacity="0.4" fill="none" stroke-linecap="round"/>
<path d="M-48 20 C-30 30 30 30 48 20" stroke="#E2302A" stroke-width="2.5" stroke-dasharray="5 4" fill="none"/>
<rect x="-56" y="50" width="112" height="34" rx="12" fill="url(#leather)"/>
<path d="M-54 60 h108" stroke="#E2302A" stroke-width="7"/>
<text x="-34" y="80" font-family="DejaVu Sans" font-weight="bold" font-style="italic" font-size="14" fill="#C9CDD4">51</text>'''
    if kind == 'peace':
        g += fingerpath(-46, -150, 34, 124, -20, -29, -36) + fingerpath(12, -150, 34, 124, 20, 29, -36)
        g += palm
        # eingeklappter Ring- und kleiner Finger + Daumen davor
        g += '<path d="M6 -22 C30 -30 52 -22 54 -4 C40 6 18 6 4 -4 Z" fill="url(#finger)"/>'
        g += '<path d="M-58 -10 C-56 -34 -40 -40 -20 -30 C-4 -22 10 -14 16 -2 C0 6 -30 8 -52 4 Z" fill="url(#finger)"/>'
        g += '<path d="M-44 -26 C-30 -30 -10 -22 4 -12" stroke="#FFFFFF" stroke-width="4" opacity="0.35" fill="none" stroke-linecap="round"/>'
    elif kind == 'thumb':
        g += palm.replace('<path d="M-40 -30', '<path d="M-40 -26')
        g += '<path d="M-52 -40 C-60 -100 -46 -128 -26 -128 C-8 -128 -6 -104 -10 -84 L-14 -40 Z" fill="url(#finger)"/>'
        g += '<path d="M-38 -118 C-34 -110 -32 -96 -34 -82" stroke="#FFFFFF" stroke-width="4" opacity="0.35" stroke-linecap="round" fill="none"/>'
        g += '<path d="M-20 -40 h66 M-24 -18 h70 M-26 4 h70" stroke="#0A0B0D" stroke-width="5" opacity="0.8"/>'
    elif kind == 'ok':
        g += fingerpath(-4, -146, 30, 116, 2, 11, -40) + fingerpath(28, -136, 28, 106, 14, 42, -40) + fingerpath(56, -112, 26, 86, 26, 69, -36)
        g += palm
        g += '<circle cx="-36" cy="-46" r="30" fill="none" stroke="url(#finger)" stroke-width="24"/><circle cx="-36" cy="-46" r="30" fill="none" stroke="#000" stroke-width="2" opacity="0.4"/>'
        g += '<path d="M-60 -64 C-50 -76 -30 -78 -16 -70" stroke="#FFFFFF" stroke-width="4" opacity="0.35" fill="none" stroke-linecap="round"/>'
    elif kind == 'wave':
        for i, (x, r) in enumerate([(-50, -16), (-20, -5), (10, 5), (38, 15)]):
            g += fingerpath(x, -140 + abs(i - 1.5) * 8, 28, 112, r, x + 14, -40)
        g += palm
        g += '<path d="M-56 -4 C-90 -20 -104 -50 -96 -62 C-82 -64 -64 -40 -50 -26 Z" fill="url(#finger)"/>'
    return g + '</g>'

# ------------------------------------------------------------------ Extras
SPARK = '<g fill="#FFE45C" filter="url(#blur2)"><path d="M420 90 l9 22 l22 9 l-22 9 l-9 22 l-9 -22 l-22 -9 l22 -9 Z"/><path d="M84 110 l6 14 l14 6 l-14 6 l-6 14 l-6 -14 l-14 -6 l14 -6 Z"/><path d="M450 230 l5 12 l12 5 l-12 5 l-5 12 l-5 -12 l-12 -5 l12 -5 Z"/></g>'
ZZZ = '<g font-family="DejaVu Sans" font-weight="bold" fill="#FFFFFF" stroke="#2A2C31" stroke-width="3" paint-order="stroke"><text x="372" y="120" font-size="54">Z</text><text x="420" y="78" font-size="38">z</text><text x="452" y="46" font-size="28">z</text></g>'
def rain():
    return '''<g><ellipse cx="400" cy="80" rx="70" ry="38" fill="#B7BDC7"/><circle cx="370" cy="70" r="34" fill="#C9CED6"/><circle cx="420" cy="56" r="40" fill="#D9DDE3"/>
<ellipse cx="404" cy="44" rx="22" ry="10" fill="url(#gloss)" opacity="0.8"/>
<g stroke="#5FB8FF" stroke-width="7" stroke-linecap="round"><path d="M368 128 l-8 20"/><path d="M400 130 l-8 20"/><path d="M432 128 l-8 20"/></g></g>'''

def rider(face_svg=None, glove_kind=None, extra='', visor_open=True, tilt=0):
    s = f'<g transform="rotate({tilt} 256 300)">' + body() + helmet(face_svg, visor_open) + '</g>'
    if glove_kind:
        s += glove(glove_kind, 380, 380, rot=8, scale=1.05)
    return s + extra

def mountain():
    return '''<path d="M40 430 L200 150 L270 260 L320 190 L472 430 Z" fill="#5B7A63"/>
<path d="M200 150 L270 260 L240 300 L200 250 L170 300 L140 250 Z" fill="#F4F7FA"/>
<path d="M200 150 L40 430 L150 430 L200 250 Z" fill="#000" opacity="0.18"/>
<path d="M320 190 L472 430 L380 430 L320 280 Z" fill="#FFFFFF" opacity="0.12"/>
<path d="M320 190 L360 254 L330 270 L300 230 Z" fill="#F4F7FA"/>
<rect x="40" y="420" width="432" height="20" rx="10" fill="#3F5A46"/>'''

STICKERS = {
    'mood_mega': rider(face(eye_happy(206, 236) + eye_happy(306, 236) + crow(206, 236, -1) + crow(306, 236, 1), brows('up')), 'peace', SPARK),
    'mood_zwinker': rider(face(eye(206, 236) + eye_happy(306, 238) + crow(306, 238, 1), brows('wink')), 'ok'),
    'mood_passt': rider(face(eye(206, 238, (2, 2)) + eye(306, 238, (2, 2)) + crow(206, 238, -1) + crow(306, 238, 1), brows('n')), 'thumb'),
    'mood_muede': rider(face(eye(206, 240, (0, 3), 0.55) + eye(306, 240, (0, 3), 0.55), brows('tired'), cheeks=False), None, ZZZ, tilt=-3),
    'mood_mies': rider(face(eye(206, 240, (0, 5)) + eye(306, 240, (0, 5)), brows('sad'), cheeks=False), None, rain()),
    'peace': rider(None, 'peace', visor_open=False),
    'ok': rider(None, 'ok', visor_open=False),
    'helm51': '<g transform="translate(0 40)">' + helmet(None, False) + '</g>',
    'gipfel': mountain() + '<g transform="translate(196 72)"><rect x="0" y="0" width="6" height="84" fill="#5B4330"/><path d="M6 4 L64 16 L6 30 Z" fill="#FF5B1E"/><text x="14" y="23" font-family="DejaVu Sans" font-weight="bold" font-size="13" fill="#FFF">51</text></g>',
    'kreuz': '''<ellipse cx="256" cy="440" rx="170" ry="30" fill="url(#shade)"/>
<path d="M110 440 C140 380 200 360 256 362 C320 360 380 384 402 440 Z" fill="#7C7F86"/><path d="M110 440 C140 380 200 360 256 362 L240 440 Z" fill="#9EA2AA"/>
<rect x="238" y="96" width="36" height="280" rx="6" fill="#8A5A34"/><rect x="246" y="96" width="8" height="280" fill="#B07A4C"/>
<rect x="160" y="160" width="192" height="34" rx="6" fill="#8A5A34"/><rect x="160" y="166" width="192" height="8" fill="#B07A4C"/>
<circle cx="256" cy="177" r="26" fill="#E9C46A"/><circle cx="256" cy="177" r="16" fill="#F6E1A0"/>
<circle cx="410" cy="110" r="44" fill="#FFC93C"/><circle cx="398" cy="98" r="18" fill="#FFF3B0" opacity="0.8"/>''',
    'schuh': '''<ellipse cx="256" cy="430" rx="190" ry="26" fill="url(#shade)"/>
<path d="M120 140 L240 130 L250 300 C320 300 400 320 430 360 L436 410 L100 410 L96 300 Z" fill="#8B5A2B"/>
<path d="M120 140 L240 130 L244 200 L118 210 Z" fill="#6E4420"/>
<path d="M96 380 L436 380 L438 420 C400 432 140 432 96 420 Z" fill="#1E1F23"/>
<path d="M96 396 h342" stroke="#FF5B1E" stroke-width="8"/>
<g stroke="#FF7A2E" stroke-width="7" stroke-linecap="round"><path d="M180 180 l50 14"/><path d="M190 216 l50 14"/><path d="M200 252 l50 14"/><path d="M212 288 l46 12"/></g>
<ellipse cx="170" cy="200" rx="40" ry="70" fill="url(#gloss)" opacity="0.3"/>
<ellipse cx="350" cy="340" rx="60" ry="20" fill="url(#gloss)" opacity="0.35"/>''',
    'toeff': '''<ellipse cx="256" cy="414" rx="214" ry="20" fill="url(#shade)"/>
<g><circle cx="126" cy="350" r="62" fill="#111215"/><circle cx="126" cy="350" r="44" fill="#2B2E34"/><circle cx="126" cy="350" r="34" fill="none" stroke="#FF5B1E" stroke-width="4"/><circle cx="126" cy="350" r="10" fill="#C9CDD4"/>
<circle cx="392" cy="350" r="62" fill="#111215"/><circle cx="392" cy="350" r="44" fill="#2B2E34"/><circle cx="392" cy="350" r="34" fill="none" stroke="#FF5B1E" stroke-width="4"/><circle cx="392" cy="350" r="10" fill="#C9CDD4"/></g>
<path d="M392 350 L346 250" stroke="#C9CDD4" stroke-width="12" stroke-linecap="round"/>
<path d="M126 350 L210 318" stroke="#3A3D44" stroke-width="14" stroke-linecap="round"/>
<path d="M150 246 L196 262 L256 330 L200 330 L150 290 Z" fill="#1A1B1F"/>
<rect x="210" y="270" width="80" height="58" rx="10" fill="#3A3D44"/><path d="M220 282 h60 M220 296 h60 M220 310 h60" stroke="#5E636D" stroke-width="4"/>
<path d="M60 236 L150 250 L200 236 L170 222 L80 214 Z" fill="url(#suit)"/>
<path d="M150 250 L230 220 L300 210 L346 220 L322 250 L250 266 L190 270 Z" fill="url(#suit)"/>
<path d="M300 210 L346 220 L360 206 L322 194 Z" fill="#1A1B1F"/>
<path d="M322 194 L380 180 L430 212 L452 262 L420 312 L330 320 L300 300 L322 250 L346 220 Z" fill="url(#suit)"/>
<path d="M380 180 L430 212 L414 220 L370 196 Z" fill="#6FD3FF" opacity="0.85"/>
<path d="M436 252 L452 262 L446 280 L430 274 Z" fill="#FFF4B0"/>
<path d="M330 320 L300 300 L322 250 L260 290 L250 320 Z" fill="#1A1B1F"/>
<path d="M340 236 C380 236 410 250 430 280" stroke="#FFFFFF" stroke-width="8" fill="none" stroke-linecap="round"/>
<text x="352" y="296" font-family="DejaVu Sans" font-weight="bold" font-style="italic" font-size="34" fill="#FFFFFF">51</text>
<ellipse cx="270" cy="226" rx="60" ry="10" fill="url(#gloss)" opacity="0.55"/>
<ellipse cx="390" cy="210" rx="34" ry="8" fill="url(#gloss)" opacity="0.6" transform="rotate(25 390 210)"/>''',
    'pass': '''<path d="M40 440 L256 110 L472 440 Z" fill="#4E7A57"/><path d="M256 110 L472 440 L320 440 Z" fill="#000" opacity="0.15"/>
<path d="M256 110 L300 180 L270 196 L240 170 L216 180 Z" fill="#F4F7FA"/>
<path d="M150 440 C200 410 330 410 300 380 C270 350 180 360 210 330 C240 300 320 310 290 280 C262 254 220 260 244 236" stroke="#3B3E45" stroke-width="22" fill="none" stroke-linecap="round"/>
<path d="M150 440 C200 410 330 410 300 380 C270 350 180 360 210 330 C240 300 320 310 290 280 C262 254 220 260 244 236" stroke="#FFFFFF" stroke-width="3" stroke-dasharray="10 10" fill="none"/>
<rect x="356" y="120" width="96" height="60" rx="10" fill="#FF5B1E"/><text x="370" y="160" font-family="DejaVu Sans" font-weight="bold" font-size="26" fill="#FFF">PASS</text><rect x="398" y="180" width="10" height="70" fill="#6A6E78"/>''',
    'sonne': '''<g transform="translate(256 256)">''' + ''.join(f'<path d="M0 -150 L18 -110 L-18 -110 Z" fill="#FFB52B" transform="rotate({a})"/>' for a in range(0, 360, 30)) + '''
<circle r="100" fill="#FFC93C"/><circle r="100" fill="url(#shade)" opacity="0.25" transform="translate(30 30)"/><circle cx="-34" cy="-38" r="40" fill="url(#gloss)" opacity="0.8"/>
<path d="M-70 -10 h140 v10 c0 30 -20 44 -40 44 c-24 0 -30 -18 -30 -30 c0 12 -6 30 -30 30 c-20 0 -40 -14 -40 -44 Z" fill="#111215"/>
<path d="M-56 2 l20 0 M14 2 l20 0" stroke="#6FD3FF" stroke-width="6" stroke-linecap="round"/>
<path d="M-36 50 C-16 70 16 70 36 50" stroke="#B35A00" stroke-width="8" fill="none" stroke-linecap="round"/></g>''',
    'bass': '''<rect x="136" y="70" width="240" height="380" rx="36" fill="url(#suitDark)"/><rect x="146" y="80" width="220" height="40" rx="20" fill="url(#gloss)" opacity="0.15"/>
<circle cx="256" cy="320" r="90" fill="#0B0C0F"/><circle cx="256" cy="320" r="74" fill="url(#suit)"/><circle cx="256" cy="320" r="30" fill="#1A1B1F"/><circle cx="244" cy="306" r="10" fill="#FFFFFF" opacity="0.5"/>
<circle cx="256" cy="160" r="44" fill="#0B0C0F"/><circle cx="256" cy="160" r="32" fill="#3A3D44"/><circle cx="250" cy="152" r="8" fill="#FFFFFF" opacity="0.5"/>
<g stroke="#FF5B1E" stroke-width="10" fill="none" stroke-linecap="round" opacity="0.9"><path d="M402 250 C430 290 430 350 402 390"/><path d="M432 220 C474 280 474 360 432 420"/><path d="M110 250 C82 290 82 350 110 390"/><path d="M80 220 C38 280 38 360 80 420"/></g>''',
}

for name, body_svg in STICKERS.items():
    svgp = os.path.join(SRC, name + '.svg')
    with open(svgp, 'w') as f:
        f.write(doc(body_svg))
    subprocess.run(['rsvg-convert', '-w', '512', '-h', '512', svgp, '-o', os.path.join(OUT, name + '.png')], check=True)
print('ok', len(STICKERS))
