import os
OUT = "/home/claude/unterwegs-app/assets/stickers"
os.makedirs(OUT, exist_ok=True)
INK="#0F1012"; OR="#FF6138"; OR2="#FD7906"; WH="#FFFFFF"; WARM="#F0EEE8"
SKIN="#E9B48E"; SKIN2="#D39771"; HAIR="#2A2421"; BEARD="#4B433E"; BEARD2="#7C736C"

def svg(body, bg=INK):
    return f'''<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 256 256">
<defs><clipPath id="c"><circle cx="128" cy="128" r="116"/></clipPath></defs>
<circle cx="128" cy="128" r="126" fill="{WH}"/>
<circle cx="128" cy="128" r="116" fill="{bg}"/>
<g clip-path="url(#c)">{body}</g>
</svg>'''

def avatar(eyes, mouth, brows, extra="", hand=""):
    return f'''
<path d="M20 270 C30 200 80 186 128 186 C176 186 226 200 236 270 Z" fill="{INK}"/>
<path d="M84 196 Q128 236 172 196 L166 186 Q128 214 90 186 Z" fill="#26282C"/>
<path d="M112 208 l-6 30 M144 208 l6 30" stroke="{OR}" stroke-width="4" stroke-linecap="round"/>
<circle cx="106" cy="240" r="5" fill="{OR}"/><circle cx="150" cy="240" r="5" fill="{OR}"/>
<rect x="110" y="160" width="36" height="34" rx="10" fill="{SKIN2}"/>
<ellipse cx="78" cy="122" rx="11" ry="15" fill="{SKIN2}"/>
<ellipse cx="178" cy="122" rx="11" ry="15" fill="{SKIN2}"/>
<ellipse cx="128" cy="112" rx="50" ry="60" fill="{SKIN}"/>
<path d="M78 120 C74 86 84 66 98 58 C92 72 92 86 94 98 C88 104 84 112 82 124 Z" fill="{HAIR}"/>
<path d="M178 120 C182 86 172 66 158 58 C164 72 164 86 162 98 C168 104 172 112 174 124 Z" fill="{HAIR}"/>
<path d="M150 56 l10 -18 l2 16 l12 -12 l-4 18 l14 -6 l-12 14 Z" fill="{HAIR}"/>
<path d="M100 58 l-6 -14 l12 8 l2 -12 l6 12" fill="{HAIR}"/>
<path d="M82 128 C84 160 102 182 128 184 C154 182 172 160 174 128 C168 140 160 146 152 146 C144 140 112 140 104 146 C96 146 88 140 82 128 Z" fill="{BEARD}"/>
<g fill="{BEARD2}" opacity="0.8"><circle cx="110" cy="168" r="2"/><circle cx="122" cy="174" r="2"/><circle cx="138" cy="172" r="2"/><circle cx="150" cy="164" r="2"/><circle cx="98" cy="156" r="2"/><circle cx="160" cy="152" r="2"/></g>
<path d="M106 146 C116 140 140 140 150 146 C142 150 114 150 106 146 Z" fill="{HAIR}"/>
{brows}{eyes}{mouth}{extra}{hand}'''

E_OPEN = f'<ellipse cx="108" cy="112" rx="6" ry="7" fill="{INK}"/><ellipse cx="148" cy="112" rx="6" ry="7" fill="{INK}"/><circle cx="110" cy="110" r="2" fill="{WH}"/><circle cx="150" cy="110" r="2" fill="{WH}"/>'
E_HAPPY = f'<path d="M98 114 Q108 102 118 114 M138 114 Q148 102 158 114" stroke="{INK}" stroke-width="5" fill="none" stroke-linecap="round"/>'
E_WINK = f'<ellipse cx="108" cy="112" rx="6" ry="7" fill="{INK}"/><circle cx="110" cy="110" r="2" fill="{WH}"/><path d="M138 114 Q148 120 158 112" stroke="{INK}" stroke-width="5" fill="none" stroke-linecap="round"/><path d="M160 106 l8 -4 M160 114 l9 1" stroke="{SKIN2}" stroke-width="3" stroke-linecap="round"/>'
E_TIRED = f'<path d="M98 114 L118 114 M138 114 L158 114" stroke="{INK}" stroke-width="5" stroke-linecap="round"/><path d="M100 120 Q108 124 116 120 M140 120 Q148 124 156 120" stroke="{SKIN2}" stroke-width="3" fill="none" stroke-linecap="round"/>'
B_NORMAL = f'<path d="M96 96 Q108 90 120 96 M136 96 Q148 90 160 96" stroke="{HAIR}" stroke-width="6" fill="none" stroke-linecap="round"/>'
B_UP = f'<path d="M96 98 Q106 88 120 94 M136 94 Q150 88 160 98" stroke="{HAIR}" stroke-width="6" fill="none" stroke-linecap="round"/>'
B_SAD = f'<path d="M98 98 Q108 90 120 92 M136 92 Q148 90 158 98" stroke="{HAIR}" stroke-width="6" fill="none" stroke-linecap="round" transform="rotate(0)"/>'
B_WINK = f'<path d="M96 96 Q108 90 120 96 M136 100 Q148 96 160 100" stroke="{HAIR}" stroke-width="6" fill="none" stroke-linecap="round"/>'
M_GRIN = f'<path d="M108 152 Q128 176 148 152 Z" fill="{WH}" stroke="{INK}" stroke-width="4" stroke-linejoin="round"/>'
M_SMIRK = f'<path d="M110 154 Q130 164 150 150" stroke="{INK}" stroke-width="5" fill="none" stroke-linecap="round"/>'
M_SMILE = f'<path d="M114 154 Q128 162 142 154" stroke="{INK}" stroke-width="5" fill="none" stroke-linecap="round"/>'
M_FLAT = f'<path d="M116 156 L140 156" stroke="{INK}" stroke-width="5" stroke-linecap="round"/>'
M_SAD = f'<path d="M114 160 Q128 150 142 160" stroke="{INK}" stroke-width="5" fill="none" stroke-linecap="round"/>'
ZZZ = f'<text x="176" y="74" font-family="DejaVu Sans, Arial" font-weight="bold" font-size="30" fill="{OR}">z</text><text x="196" y="52" font-family="DejaVu Sans, Arial" font-weight="bold" font-size="22" fill="{OR}">z</text>'
TEAR = f'<path d="M156 124 q-6 10 0 14 q6 -4 0 -14 Z" fill="#7FC3F0"/>'
CLOUD = f'<path d="M172 70 a12 12 0 0 1 22 -6 a10 10 0 0 1 16 10 a9 9 0 0 1 -4 17 h-32 a10 10 0 0 1 -2 -21 Z" fill="#B9BEC6"/><path d="M180 98 l-4 10 M192 98 l-4 10 M204 98 l-4 10" stroke="#7FC3F0" stroke-width="4" stroke-linecap="round"/>'
SPARK = f'<path d="M190 60 l5 12 l12 5 l-12 5 l-5 12 l-5 -12 l-12 -5 l12 -5 Z" fill="{OR2}"/><path d="M64 70 l3 8 l8 3 l-8 3 l-3 8 l-3 -8 l-8 -3 l8 -3 Z" fill="{OR2}"/>'
PEACE = f'''<g transform="translate(196 176) rotate(-12)">
<rect x="-22" y="-6" width="44" height="46" rx="16" fill="{SKIN}"/>
<rect x="-20" y="-58" width="15" height="60" rx="7.5" fill="{SKIN}" transform="rotate(-10)"/>
<rect x="4" y="-58" width="15" height="60" rx="7.5" fill="{SKIN}" transform="rotate(10)"/>
<path d="M-22 18 q-10 -2 -6 -12 q8 -6 18 4" fill="{SKIN2}"/>
<rect x="-24" y="34" width="48" height="16" rx="4" fill="{OR}"/></g>'''

stickers = {
  "mood_mega": svg(avatar(E_HAPPY, M_GRIN, B_UP, SPARK), OR),
  "mood_zwinker": svg(avatar(E_WINK, M_SMIRK, B_WINK), OR),
  "mood_passt": svg(avatar(E_OPEN, M_SMILE, B_NORMAL), OR2),
  "mood_muede": svg(avatar(E_TIRED, M_FLAT, B_NORMAL, ZZZ), "#8E8F9A"),
  "mood_mies": svg(avatar(E_OPEN, M_SAD, B_SAD, TEAR + CLOUD), "#54595F"),
  "peace": svg(avatar(E_WINK, M_SMIRK, B_WINK, "", PEACE), OR),
}

# Aktivitäten im Logo-Stil (dunkel, weisse Linie, oranger Weg)
stickers["gipfel"] = svg(f'''
<path d="M40 176 L96 96 L128 136 L160 92 L218 176" stroke="{WH}" stroke-width="14" fill="none" stroke-linejoin="round" stroke-linecap="round"/>
<path d="M86 230 C96 200 130 206 150 190 C170 174 168 160 186 150" stroke="{OR}" stroke-width="18" fill="none" stroke-linecap="round"/>
<path d="M86 230 C96 200 130 206 150 190 C170 174 168 160 186 150" stroke="{INK}" stroke-width="3" stroke-dasharray="8 8" fill="none"/>''')

stickers["helm51"] = svg(f'''
<path d="M52 150 C52 84 96 50 140 50 C188 50 214 92 214 140 L214 186 C214 200 204 208 190 208 L92 208 C70 208 52 190 52 168 Z" fill="#17181B"/>
<path d="M70 120 C74 92 104 74 140 74 C176 74 200 96 204 128 L204 150 L86 150 C76 150 68 140 70 120 Z" fill="url(#v)"/>
<defs><linearGradient id="v" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#FFD84A"/><stop offset="0.5" stop-color="{OR2}"/><stop offset="1" stop-color="#C2185B"/></linearGradient></defs>
<path d="M92 92 C110 84 130 82 150 86" stroke="{WH}" stroke-width="6" opacity="0.7" fill="none" stroke-linecap="round"/>
<path d="M60 178 L200 178" stroke="{OR}" stroke-width="5"/>
<text x="98" y="202" font-family="DejaVu Sans, Arial" font-weight="bold" font-style="italic" font-size="26" fill="{OR}">51</text>
<path d="M140 196 l40 0 M146 188 l40 0" stroke="{OR}" stroke-width="3" opacity="0.7"/>''')

stickers["ok"] = svg(f'''
<g transform="translate(128 140)">
<rect x="-40" y="10" width="80" height="80" rx="26" fill="#17181B"/>
<rect x="-8" y="-82" width="22" height="96" rx="11" fill="#17181B" transform="rotate(-4)"/>
<rect x="18" y="-74" width="22" height="90" rx="11" fill="#17181B" transform="rotate(6)"/>
<rect x="40" y="-56" width="20" height="78" rx="10" fill="#17181B" transform="rotate(16)"/>
<circle cx="-34" cy="-8" r="26" fill="none" stroke="#17181B" stroke-width="20"/>
<path d="M-40 70 h80" stroke="{OR}" stroke-width="10"/>
<path d="M-6 -70 v18 M22 -62 v18 M48 -40 v14" stroke="{OR}" stroke-width="5" stroke-linecap="round"/>
</g>''', OR)

stickers["toeff"] = svg(f'''
<circle cx="66" cy="172" r="34" fill="#2B2D32" stroke="{WH}" stroke-width="6"/>
<circle cx="194" cy="172" r="34" fill="#2B2D32" stroke="{WH}" stroke-width="6"/>
<circle cx="66" cy="172" r="12" fill="{OR}"/><circle cx="194" cy="172" r="12" fill="{OR}"/>
<path d="M66 172 L100 140" stroke="{OR}" stroke-width="9" stroke-linecap="round"/>
<path d="M194 172 L176 112" stroke="#C9CCD2" stroke-width="9" stroke-linecap="round"/>
<rect x="100" y="132" width="44" height="34" rx="6" fill="#3A3D44"/>
<path d="M100 132 L120 100 L152 100 L144 132 Z M120 100 L106 132 M136 100 L126 132" stroke="{OR}" stroke-width="6" fill="none" stroke-linejoin="round"/>
<path d="M118 100 C120 82 150 76 170 90 L170 104 L118 104 Z" fill="{OR}"/>
<path d="M78 104 C90 96 108 96 120 100 L118 108 L82 112 Z" fill="{INK}" stroke="{WH}" stroke-width="3"/>
<path d="M168 78 C184 74 200 90 198 110 L176 112 Z" fill="{OR2}"/>
<circle cx="194" cy="100" r="6" fill="#FFF3C4"/>
<path d="M170 76 L182 60 L194 62" stroke="{WH}" stroke-width="6" fill="none" stroke-linecap="round"/>
<path d="M92 160 L60 150" stroke="#C9CCD2" stroke-width="7" stroke-linecap="round"/>''')

stickers["pass"] = svg(f'''
<path d="M0 256 L0 150 L70 90 L120 130 L180 60 L256 120 L256 256 Z" fill="#26282C"/>
<path d="M180 60 L200 76 L190 84 L172 70 Z" fill="{WH}"/>
<path d="M60 250 C200 230 200 206 90 196 C-10 186 40 162 150 156 C230 150 210 128 140 122" stroke="#5A5E66" stroke-width="22" fill="none" stroke-linecap="round"/>
<path d="M60 250 C200 230 200 206 90 196 C-10 186 40 162 150 156 C230 150 210 128 140 122" stroke="{OR}" stroke-width="3" stroke-dasharray="10 9" fill="none"/>''')

stickers["schuh"] = svg(f'''
<path d="M78 70 L128 70 L132 130 C150 136 186 146 204 160 C214 168 214 184 204 188 L60 188 C52 188 50 180 52 170 Z" fill="#3A3D44"/>
<path d="M52 176 L208 176 L206 196 L56 196 Z" fill="{OR}"/>
<path d="M56 196 L206 196 L204 204 L58 204 Z" fill="{INK}"/>
<path d="M60 204 v8 M84 204 v8 M108 204 v8 M132 204 v8 M156 204 v8 M180 204 v8" stroke="{INK}" stroke-width="6"/>
<path d="M98 86 l26 8 M98 102 l28 8 M98 118 l30 8" stroke="{OR2}" stroke-width="5" stroke-linecap="round"/>
<path d="M72 70 L132 70 L130 82 L74 82 Z" fill="{OR}"/>''')

stickers["kreuz"] = svg(f'''
<circle cx="182" cy="74" r="28" fill="{OR2}"/>
<path d="M0 256 L0 200 L80 130 L128 92 L180 150 L256 190 L256 256 Z" fill="{WH}"/>
<path d="M80 130 L128 92 L150 116 L120 128 L104 150 Z" fill="#D9DCE1"/>
<path d="M128 92 V36 M110 52 H146" stroke="{OR}" stroke-width="10" stroke-linecap="round"/>''')

stickers["bass"] = svg(f'''
<rect x="66" y="52" width="124" height="160" rx="16" fill="#17181B" stroke="{WH}" stroke-width="5"/>
<circle cx="128" cy="96" r="22" fill="#2B2D32" stroke="{OR}" stroke-width="6"/><circle cx="128" cy="96" r="7" fill="{OR}"/>
<circle cx="128" cy="164" r="34" fill="#2B2D32" stroke="{OR}" stroke-width="8"/><circle cx="128" cy="164" r="11" fill="{OR}"/>
<path d="M42 110 q-12 20 0 40 M30 98 q-20 32 0 64 M214 110 q12 20 0 40 M226 98 q20 32 0 64" stroke="{OR2}" stroke-width="6" fill="none" stroke-linecap="round"/>''')

stickers["sonne"] = svg(f'''
<g stroke="{INK}" stroke-width="10" stroke-linecap="round">
<path d="M128 26 v26 M128 204 v26 M26 128 h26 M204 128 h26 M56 56 l18 18 M182 182 l18 18 M200 56 l-18 18 M74 182 l-18 18"/></g>
<circle cx="128" cy="128" r="66" fill="#FFD84A" stroke="{INK}" stroke-width="6"/>
<path d="M80 112 h96 l-6 26 c-2 8 -28 10 -32 0 l-4 -12 h-12 l-4 12 c-4 10 -30 8 -32 0 Z" fill="{INK}"/>
<path d="M100 160 Q128 182 156 160" stroke="{INK}" stroke-width="7" fill="none" stroke-linecap="round"/>''', OR)

for name, s in stickers.items():
    open(f"{OUT}/{name}.svg", "w").write(s)
print(len(stickers), "Sticker")
