import re
exec(open('gen.py').read().split('stickers = {')[0])  # Farben, svg(), Augen etc.

GL="#16171A"; GL2="#2A2C31"
from hands import hand
def visor_defs():
    return '''<defs><linearGradient id="vz" x1="0" y1="0" x2="1" y2="0.4">
<stop offset="0" stop-color="#FFE45C"/><stop offset="0.45" stop-color="#FD7906"/><stop offset="1" stop-color="#D81B60"/></linearGradient></defs>'''

def glove(kind, x, y, rot):
    g = f'<g transform="translate({x} {y}) rotate({rot})" stroke="#FFFFFF" stroke-width="2.5" paint-order="stroke">'
    palm = f'<rect x="-20" y="-6" width="40" height="40" rx="14" fill="{GL}"/><rect x="-22" y="30" width="44" height="14" rx="4" fill="{OR}"/>'
    if kind == "peace":
        g += palm + f'<rect x="-19" y="-56" width="14" height="58" rx="7" fill="{GL}" transform="rotate(-12)"/><rect x="5" y="-56" width="14" height="58" rx="7" fill="{GL}" transform="rotate(12)"/><path d="M-14 -44 v12 M12 -44 v12" stroke="{OR}" stroke-width="4" stroke-linecap="round" transform="rotate(0)"/>'
    elif kind == "thumb":
        g += f'<rect x="-22" y="-10" width="44" height="44" rx="14" fill="{GL}"/><rect x="-8" y="-50" width="16" height="46" rx="8" fill="{GL}"/><path d="M-20 4 h40 M-20 16 h40" stroke="{GL2}" stroke-width="3"/><rect x="-24" y="30" width="48" height="14" rx="4" fill="{OR}"/><path d="M0 -42 v10" stroke="{OR}" stroke-width="4" stroke-linecap="round"/>'
    elif kind == "ok":
        g += palm + f'<rect x="-4" y="-56" width="13" height="56" rx="6.5" fill="{GL}" transform="rotate(4)"/><rect x="10" y="-50" width="12" height="52" rx="6" fill="{GL}" transform="rotate(14)"/><circle cx="-18" cy="-14" r="13" fill="none" stroke="{GL}" stroke-width="11"/><path d="M0 -46 v10 M16 -40 v10" stroke="{OR}" stroke-width="4" stroke-linecap="round"/>'
    elif kind == "wave":
        g += palm + ''.join(f'<rect x="{-20+i*11}" y="-50" width="10" height="52" rx="5" fill="{GL}"/>' for i in range(4)) + f'<rect x="-34" y="-8" width="12" height="30" rx="6" fill="{GL}" transform="rotate(-30)"/>'
    elif kind == "fist":
        g += f'<rect x="-22" y="-14" width="44" height="46" rx="14" fill="{GL}"/><path d="M-20 -2 h40 M-20 10 h40" stroke="{GL2}" stroke-width="3"/><rect x="-24" y="28" width="48" height="14" rx="4" fill="{OR}"/>'
    return g + '</g>'

def rider(eyes, brows, extra="", hand="", tilt=0, speed=False, visor_down=False):
    lines = ''
    if speed:
        lines = f'<g stroke="{WH}" stroke-width="6" stroke-linecap="round" opacity="0.55"><path d="M10 90 h40"/><path d="M0 120 h56"/><path d="M14 150 h36"/><path d="M206 100 h44"/><path d="M212 136 h40"/></g>'
    body = f'''
<path d="M18 270 C26 206 70 184 128 184 C186 184 230 206 238 270 Z" fill="{OR}"/>
<path d="M60 206 C80 196 100 192 116 192 L100 270 L52 270 Z" fill="{WH}"/>
<path d="M196 206 C176 196 156 192 140 192 L156 270 L204 270 Z" fill="{INK}"/>
<path d="M120 192 L136 192 L140 270 L116 270 Z" fill="{INK}"/>
<path d="M70 222 l26 -10 M66 240 l28 -10" stroke="{INK}" stroke-width="5" stroke-linecap="round"/>
<path d="M30 230 C40 210 60 198 84 194" stroke="{INK}" stroke-width="6" fill="none"/>
<path d="M226 230 C216 210 196 198 172 194" stroke="{WH}" stroke-width="6" fill="none"/>'''
    face_open = f'''<clipPath id="fo"><path d="M80 100 C84 88 100 84 128 84 C156 84 172 88 176 100 L172 134 C160 140 96 140 84 134 Z"/></clipPath>'''
    face = f'''<g clip-path="url(#fo)"><rect x="70" y="80" width="116" height="70" fill="{SKIN}"/>
<path d="M120 112 q8 18 16 0" fill="{SKIN2}"/>
{brows}{eyes}</g>'''
    if visor_down:
        face = f'''<defs><linearGradient id="dv" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#2B3A55"/><stop offset="0.6" stop-color="#0B0C10"/><stop offset="1" stop-color="#3A1A0C"/></linearGradient></defs>
<path d="M70 96 C74 74 98 62 128 62 C158 62 182 74 186 96 L180 136 C164 144 92 144 76 136 Z" fill="url(#dv)"/>
<path d="M86 80 C104 70 136 68 160 76" stroke="{WH}" stroke-width="5" opacity="0.55" fill="none" stroke-linecap="round"/>
<circle cx="90" cy="110" r="7" fill="none" stroke="{OR}" stroke-width="2.5"/><text x="87" y="114" font-family="DejaVu Sans, Arial" font-weight="bold" font-size="9" fill="{OR}">5</text>
<text x="100" y="116" font-family="DejaVu Sans, Arial" font-weight="bold" font-size="17" fill="{OR}" textLength="74" lengthAdjust="spacingAndGlyphs">51_BRANDY</text>
<path d="M150 124 l18 -4" stroke="{OR}" stroke-width="2" opacity="0.6"/>'''
    helmet = f'''{visor_defs()}<defs>{face_open}</defs>
<ellipse cx="128" cy="112" rx="72" ry="76" fill="{INK}"/>
<path d="M58 118 C58 70 92 38 128 38 C164 38 198 70 198 118" fill="#1C1D21"/>
{face}
<path d="M80 100 C84 88 100 84 128 84 C156 84 172 88 176 100" stroke="{INK}" stroke-width="5" fill="none"/>
''' + ('' if visor_down else f'''<path d="M66 92 C70 58 98 44 128 44 C158 44 186 58 190 92 C170 80 150 76 128 76 C106 76 86 80 66 92 Z" fill="url(#vz)"/>
<path d="M90 62 C104 54 124 52 144 56" stroke="{WH}" stroke-width="5" opacity="0.75" fill="none" stroke-linecap="round"/>''') + f'''
<path d="M78 138 C92 146 164 146 178 138 L170 172 C156 186 100 186 86 172 Z" fill="#1C1D21"/>
<g fill="{INK}"><rect x="104" y="150" width="8" height="18" rx="2"/><rect x="116" y="150" width="8" height="18" rx="2"/><rect x="132" y="150" width="8" height="18" rx="2"/><rect x="144" y="150" width="8" height="18" rx="2"/></g>
<path d="M92 176 L164 176" stroke="{OR}" stroke-width="3"/>
<text x="150" y="134" font-family="DejaVu Sans, Arial" font-weight="bold" font-style="italic" font-size="12" fill="{OR}" transform="rotate(-8 160 130)"></text>
<g font-family="DejaVu Sans, Arial" font-weight="bold" font-style="italic" fill="{OR}">
<text x="66" y="150" font-size="15" transform="rotate(-24 70 150)">51</text>
<text x="166" y="160" font-size="13" transform="rotate(24 170 156)">1031</text></g>
<path d="M150 46 C168 52 182 64 190 80" stroke="{OR}" stroke-width="3" fill="none" opacity="0.8"/>'''
    return lines + f'<g transform="translate(128 140) scale(0.86) translate(-128 -128) rotate({tilt} 128 150)">' + body + helmet + extra + '</g>' + hand

# Augen für die Helmöffnung (y ~ 108)
def eyes_open(): return f'<ellipse cx="108" cy="110" rx="6" ry="7" fill="{INK}"/><ellipse cx="148" cy="110" rx="6" ry="7" fill="{INK}"/><circle cx="110" cy="108" r="2.2" fill="{WH}"/><circle cx="150" cy="108" r="2.2" fill="{WH}"/>'
def eyes_happy(): return f'<path d="M98 114 Q108 100 118 114 M138 114 Q148 100 158 114" stroke="{INK}" stroke-width="5" fill="none" stroke-linecap="round"/><path d="M96 124 q6 4 12 0 M148 124 q6 4 12 0" stroke="{SKIN2}" stroke-width="3" fill="none" stroke-linecap="round"/>'
def eyes_wink(): return f'<ellipse cx="108" cy="110" rx="6" ry="7" fill="{INK}"/><circle cx="110" cy="108" r="2.2" fill="{WH}"/><path d="M138 112 Q148 120 158 110" stroke="{INK}" stroke-width="5" fill="none" stroke-linecap="round"/><path d="M160 116 l8 4 M158 122 l7 6" stroke="{SKIN2}" stroke-width="3" stroke-linecap="round"/>'
def eyes_tired(): return f'<path d="M98 112 Q108 118 118 112 M138 112 Q148 118 158 112" stroke="{INK}" stroke-width="5" fill="none" stroke-linecap="round"/>'
def eyes_sad(): return f'<ellipse cx="108" cy="112" rx="5.5" ry="6.5" fill="{INK}"/><ellipse cx="148" cy="112" rx="5.5" ry="6.5" fill="{INK}"/><circle cx="110" cy="110" r="2" fill="{WH}"/><circle cx="150" cy="110" r="2" fill="{WH}"/>'
def brows_n(): return f'<path d="M96 96 Q108 90 120 96 M136 96 Q148 90 160 96" stroke="{HAIR}" stroke-width="5" fill="none" stroke-linecap="round"/>'
def brows_up(): return f'<path d="M96 94 Q108 86 120 92 M136 92 Q148 86 160 94" stroke="{HAIR}" stroke-width="5" fill="none" stroke-linecap="round"/>'
def brows_sad(): return f'<path d="M98 98 L120 92 M136 92 L158 98" stroke="{HAIR}" stroke-width="5" fill="none" stroke-linecap="round"/>'
def brows_w(): return f'<path d="M96 94 Q108 88 120 94 M136 100 Q148 96 160 100" stroke="{HAIR}" stroke-width="5" fill="none" stroke-linecap="round"/>'

SPARK2 = f'<g fill="#FFE45C"><path d="M200 54 l5 12 l12 5 l-12 5 l-5 12 l-5 -12 l-12 -5 l12 -5 Z"/><path d="M48 60 l3 8 l8 3 l-8 3 l-3 8 l-3 -8 l-8 -3 l8 -3 Z"/><path d="M214 150 l3 7 l7 3 l-7 3 l-3 7 l-3 -7 l-7 -3 l7 -3 Z"/></g>'
ZZZ2 = f'<g font-family="DejaVu Sans, Arial" font-weight="bold" fill="{WH}"><text x="176" y="78" font-size="30">z</text><text x="196" y="58" font-size="22">z</text><text x="210" y="42" font-size="16">z</text></g>'
RAIN = f'<path d="M168 40 a13 13 0 0 1 24 -6 a11 11 0 0 1 18 10 a10 10 0 0 1 -4 19 h-36 a11 11 0 0 1 -2 -23 Z" fill="#C9CED6"/><path d="M176 70 l-5 12 M190 70 l-5 12 M204 70 l-5 12" stroke="#8FD0FF" stroke-width="4" stroke-linecap="round"/>'
DROP = f'<path d="M160 120 q-6 10 0 14 q6 -4 0 -14 Z" fill="#8FD0FF"/>'

def glove(kind, x, y, rot):
    return hand(kind, x, y, rot, 0.95)

new = {
  "mood_mega": svg(rider(eyes_happy(), brows_up(), "", glove("fist",208,170,16) + glove("fist",48,170,-16), tilt=-4, speed=False) + SPARK2, OR2),
  "mood_zwinker": svg(rider(eyes_wink(), brows_w(), "", glove("ok",206,172,12), tilt=-6, speed=True), OR),
  "mood_passt": svg(rider(eyes_open(), brows_n(), "", hand("thumb",196,180,6,0.85), tilt=-3), "#FF8A3D"),
  "mood_muede": svg(rider(eyes_tired(), brows_n(), "", "", tilt=8) + ZZZ2, "#8E8F9A"),
  "mood_mies": svg(rider(eyes_sad(), brows_sad(), DROP, "", tilt=0) + RAIN, "#54595F"),
  "peace": svg(rider(eyes_wink(), brows_w(), "", glove("peace",204,172,12), tilt=-6, speed=True), OR),
  "ok": svg(rider("", "", "", hand("ok",44,182,-8,0.8).replace('scale(0.8)','scale(-0.8 0.8)') + hand("ok",212,182,8,0.8), tilt=0, visor_down=True), "#F0EEE8"),
  "helm51": svg(rider("", "", "", hand("wave",216,184,16,0.8), tilt=-8, speed=True, visor_down=True), OR),
}
import os
OUT="/home/claude/unterwegs-app/assets/stickers"
for k,v in new.items(): open(f"{OUT}/{k}.svg","w").write(v)
print("ok")
