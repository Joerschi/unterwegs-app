GL="#16171A"; OR="#FF6138"; WH="#FFFFFF"; LN="#3A3D44"

def finger(bx, by, ang, length, w=14, tip=True):
    # Finger ab Basis (bx,by), nach oben, um ang Grad gedreht
    r = w/2
    s = f'<g transform="translate({bx} {by}) rotate({ang})"><rect x="{-r}" y="{-length}" width="{w}" height="{length+r}" rx="{r}" fill="{GL}"/>'
    if tip:
        s += f'<path d="M{-r+3} {-length+8} h{w-6}" stroke="{OR}" stroke-width="3" stroke-linecap="round"/>'
    s += f'<path d="M{-r+3} {-length*0.45} h{w-6}" stroke="{LN}" stroke-width="2" stroke-linecap="round"/></g>'
    return s

def cuff():
    return f'<rect x="-27" y="30" width="54" height="18" rx="5" fill="{OR}"/><rect x="-27" y="44" width="54" height="10" rx="3" fill="{WH}"/>'

def hand(kind, x, y, rot, scale=1.0):
    o = f'<g transform="translate({x} {y}) rotate({rot}) scale({scale})" stroke="{WH}" stroke-width="3" paint-order="stroke">'
    palm = f'<rect x="-25" y="-14" width="50" height="50" rx="16" fill="{GL}"/>'
    if kind == "ok":
        # drei gespreizte Finger + Kreis aus Daumen und Zeigefinger
        o += finger(3, -8, 2, 56) + finger(14, -6, 16, 52, w=13) + finger(22, 0, 30, 44, w=12)
        o += palm
        o += f'<circle cx="-20" cy="-26" r="16" fill="none" stroke="{WH}" stroke-width="16"/><rect x="-25" y="-14" width="50" height="40" rx="16" fill="{GL}" stroke="none"/><circle cx="-20" cy="-26" r="16" fill="none" stroke="{GL}" stroke-width="10"/>'
        o += f'<circle cx="-31" cy="-38" r="4" fill="{OR}" stroke="none"/>'
        o += cuff()
    elif kind == "peace":
        o += finger(-9, -8, -16, 54) + finger(9, -8, 16, 54)
        o += palm
        o += f'<path d="M-2 -6 q10 -10 20 0" stroke="{LN}" stroke-width="2.5" fill="none"/>'
        o += f'<rect x="-30" y="2" width="40" height="15" rx="7.5" fill="{GL}" transform="rotate(-12 -10 9)"/>'
        o += cuff()
    elif kind == "thumb":
        o += f'<rect x="-30" y="-58" width="22" height="40" rx="11" fill="{GL}" transform="rotate(-18 -19 -20)"/><path d="M-26 -50 h14" stroke="{OR}" stroke-width="3" stroke-linecap="round" transform="rotate(-18 -19 -20)"/>'
        o += f'<rect x="-32" y="-22" width="64" height="50" rx="16" fill="{GL}"/>'
        o += ''.join(f'<path d="M{-14+i*14} -14 v34" stroke="{LN}" stroke-width="2.5" stroke-linecap="round"/>' for i in range(4))
        o += f'<path d="M-30 -6 q14 -6 22 4" stroke="{LN}" stroke-width="2.5" fill="none"/>'
        o += cuff()
    elif kind == "wave":
        o += finger(-15, -8, -14, 44, w=12) + finger(-4, -10, -4, 52, w=12) + finger(8, -10, 6, 50, w=12) + finger(19, -6, 18, 42, w=11)
        o += f'<rect x="-44" y="-12" width="15" height="40" rx="7.5" fill="{GL}" transform="rotate(-40 -36 14)"/>' + palm
        o += cuff()
    elif kind == "fist":
        o += f'<rect x="-26" y="-18" width="52" height="54" rx="16" fill="{GL}"/>' + ''.join(f'<path d="M-20 {-8+i*11} h40" stroke="{LN}" stroke-width="2.5" stroke-linecap="round"/>' for i in range(4)) + cuff()
    return o + '</g>'

if __name__ == "__main__":
    import cairosvg
    body = ''.join(hand(k, 70+i*130, 120, 0, 1.3) for i,k in enumerate(["ok","peace","thumb","wave","fist"]))
    svg = f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 680 200"><rect width="680" height="200" fill="{OR}"/>{body}</svg>'
    cairosvg.svg2png(bytestring=svg.encode(), write_to='hands.png', output_width=680)
