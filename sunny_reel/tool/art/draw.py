"""Vẽ máy quay và hai bàn tay thành ảnh trong suốt cho app.
Chạy: python tool/art/draw.py  (cần Google Chrome)
Khung vẽ 1688x780, chừa thêm 200 mỗi bên để tay không bị cụt trên màn hình dài.
Tọa độ các nút phải khớp với lib/camcorder.dart."""
import os, subprocess, sys, tempfile
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, '..', '..', 'assets', 'images')
CHROME = r'C:\Program Files\Google\Chrome\Application\chrome.exe'
INK = '#2b1d26'

DEFS = f'''
<defs>
 <linearGradient id="cream" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#fff8e6"/><stop offset=".6" stop-color="#f0e2c4"/><stop offset="1" stop-color="#cdb692"/></linearGradient>
 <linearGradient id="creamside" x1="0" y1="0" x2="1" y2="0"><stop offset="0" stop-color="#b79f7e"/><stop offset="1" stop-color="#e5d3b0"/></linearGradient>
 <linearGradient id="teal" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#2f8f83"/><stop offset=".55" stop-color="#1c6b67"/><stop offset="1" stop-color="#134a51"/></linearGradient>
 <linearGradient id="dark" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#4b4e5c"/><stop offset="1" stop-color="#20222e"/></linearGradient>
 <linearGradient id="tube" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#fffaf0"/><stop offset=".45" stop-color="#ecdcba"/><stop offset="1" stop-color="#a98f70"/></linearGradient>
 <radialGradient id="glass" cx=".4" cy=".35" r=".7"><stop offset="0" stop-color="#8fe0dc"/><stop offset=".4" stop-color="#2b7c88"/><stop offset="1" stop-color="#0e2230"/></radialGradient>
 <linearGradient id="far" gradientUnits="userSpaceOnUse" x1="1440" y1="430" x2="1590" y2="600"><stop stop-color="#8c2f3a" stop-opacity=".24"/><stop offset="1" stop-color="#8c2f3a" stop-opacity="0"/></linearGradient>
<linearGradient id="skin" gradientUnits="userSpaceOnUse" x1="1330" y1="420" x2="1560" y2="820"><stop offset="0" stop-color="#ffcf9f"/><stop offset=".55" stop-color="#eda873"/><stop offset="1" stop-color="#c9764d"/></linearGradient>
 <linearGradient id="skinL" gradientUnits="userSpaceOnUse" x1="120" y1="440" x2="60" y2="840"><stop offset="0" stop-color="#ffcf9f"/><stop offset=".55" stop-color="#eda873"/><stop offset="1" stop-color="#c9764d"/></linearGradient>
 <linearGradient id="skinR" gradientUnits="userSpaceOnUse" x1="1230" y1="330" x2="1330" y2="690"><stop offset="0" stop-color="#ffcf9f"/><stop offset="1" stop-color="#e39a68"/></linearGradient>
 <linearGradient id="sleeve" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#ffd257"/><stop offset="1" stop-color="#e58b23"/></linearGradient>
 <radialGradient id="red" cx=".38" cy=".3" r=".8"><stop offset="0" stop-color="#ff8a6b"/><stop offset=".45" stop-color="#e63a2e"/><stop offset="1" stop-color="#9c1622"/></radialGradient>
 <filter id="soft" x="-30%" y="-30%" width="160%" height="160%"><feGaussianBlur stdDeviation="9"/></filter>
 <filter id="soft2" x="-30%" y="-30%" width="160%" height="160%"><feGaussianBlur stdDeviation="4"/></filter>
 <pattern id="mesh" width="12" height="12" patternUnits="userSpaceOnUse" patternTransform="rotate(8)"><rect width="12" height="12" fill="#2b2d3a"/><circle cx="6" cy="6" r="3.2" fill="#11121a"/><path d="M3 4a3.4 3.4 0 0 1 5-1" stroke="#5a5e70" stroke-width="1.2" fill="none"/></pattern>
</defs>'''

def p(d, fill='none', sw=6, extra=''):
    return f'<path d="{d}" fill="{fill}" stroke="{INK}" stroke-width="{sw}" stroke-linejoin="round" stroke-linecap="round" {extra}/>'
def finger(d, fill, sw=7):
    """Ngón tay liền với bàn tay: không viền ở gốc ngón."""
    return f'<path d="{d}Z" fill="{fill}"/>' + p(d, 'none', sw)
def shade(d, color='#5a2340', o=.28, extra=''):
    return f'<path d="{d}" fill="{color}" opacity="{o}" {extra}/>'
def hi(d, sw=5, o=.85, c='#fff'):
    return f'<path d="{d}" fill="none" stroke="{c}" stroke-width="{sw}" stroke-linecap="round" stroke-linejoin="round" opacity="{o}"/>'
def screw(x, y):
    return f'<circle cx="{x}" cy="{y}" r="8" fill="#e9dcbc" stroke="{INK}" stroke-width="3.5"/><path d="M{x-4} {y+3}L{x+4} {y-3}" stroke="{INK}" stroke-width="2.5"/>'

# ---- Thân máy
SHELL = 'M838 142 L1168 160 Q1202 162 1202 196 L1196 646 Q1194 682 1158 680 L856 660 Q836 658 836 636 Z'
# Tay cầm đứng, tách khỏi thân máy một khe để các ngón luồn qua.
GRIP = 'M1290 200 Q1290 178 1310 179 L1406 184 Q1426 185 1426 206 L1418 712 Q1417 734 1396 733 L1308 728 Q1288 727 1288 706 Z'
def scope(band=0):
    """Ống ngắm. [band] dời hai vòng màu ra chỗ nhìn thấy."""
    s = p('M1178 170 L1178 86 Q1180 66 1200 62 L1392 36 L1392 182 L1230 176 Z', 'url(#tube)')
    s += shade('M1178 140 L1392 140 L1392 182 L1178 172Z')
    s += f'<g transform="translate({band} {-band*.13:.1f})">' + p('M1206 63 L1240 58 L1240 176 L1206 173 Z', '#1f726d', 4) + p('M1240 58 L1256 56 L1256 177 L1240 176 Z', '#f28a35', 4) + '</g>'
    s += hi('M1270 66 L1376 51', 6, .8)
    s += f'<ellipse cx="1412" cy="110" rx="50" ry="84" fill="#2a2c39" stroke="{INK}" stroke-width="7"/>'
    s += f'<ellipse cx="1428" cy="110" rx="46" ry="78" fill="url(#dark)" stroke="{INK}" stroke-width="6"/>'
    s += f'<ellipse cx="1434" cy="110" rx="31" ry="56" fill="url(#glass)" stroke="{INK}" stroke-width="5"/>'
    s += '<ellipse cx="1424" cy="86" rx="9" ry="18" fill="#fff" opacity=".75" transform="rotate(14 1424 86)"/><path d="M1448 132 Q1446 148 1436 154" stroke="#ffcf7a" stroke-width="5" fill="none" stroke-linecap="round"/>'
    s += hi('M1382 66 Q1390 40 1408 34', 5, .55)
    return s

def body():
    s = ''
    # hộp mic và tay xách phía trên
    s += p('M880 150 L884 86 Q886 70 904 70 L1064 76 Q1080 77 1080 92 L1080 158 Z', 'url(#dark)')
    s += p('M900 124 L903 92 Q904 86 912 86 L1050 91 Q1060 92 1060 100 L1060 132 Z', 'url(#mesh)', 4)
    s += hi('M906 78 L1050 83', 4, .5)
    # núm zoom
    s += p('M1088 158 L1088 112 Q1088 102 1098 102 L1160 105 Q1170 106 1170 116 L1170 162 Z', 'url(#dark)', 5)
    for i in range(6): s += f'<path d="M{1100+i*12} 112 V150" stroke="#14151d" stroke-width="4"/><path d="M{1104+i*12} 112 V150" stroke="#6d7184" stroke-width="2"/>'
    s += scope()
    # vỏ
    s += p('M836 640 Q836 660 856 662 L1158 682 Q1194 684 1196 648 L1196 682 Q1192 714 1158 712 L864 692 Q838 690 838 668Z', 'url(#creamside)')
    s += p('M1180 162 L1320 170 L1320 236 L1256 233 Q1222 234 1196 262 L1180 262 Z', 'url(#creamside)', 6)  # cầu nối sang tay cầm
    s += p(SHELL, 'url(#cream)', 7)
    s += hi('M850 154 L1164 171 Q1186 173 1189 192', 6, .95)
    # tấm xanh
    s += p('M864 184 L1164 200 Q1178 201 1178 216 L1172 620 Q1171 638 1154 637 L878 620 Q862 618 862 602 Z', 'url(#teal)', 6)
    s += '<clipPath id="tp"><path d="M864 184 L1164 200 Q1178 201 1178 216 L1172 620 Q1171 638 1154 637 L878 620 Q862 618 862 602 Z"/></clipPath><g clip-path="url(#tp)">'
    for i, c in enumerate(['#ffe7b0', '#ffc13d', '#f28a35', '#d8452e']):
        s += f'<path d="M850 {506+i*17} L1010 {516+i*17} Q1080 {520+i*17} 1190 {452+i*17} L1190 {470+i*17} Q1080 {538+i*17} 1010 {533+i*17} L850 {523+i*17}Z" fill="{c}"/>'
    s += '<path d="M850 180 L1010 180 L900 640 L850 640Z" fill="#fff" opacity=".09"/></g>'
    s += hi('M876 198 L1156 213', 3.5, .45, '#b9fff0')
    for x, y in ((882, 206), (1156, 221), (880, 600), (1152, 616)): s += screw(x, y)
    # hốc phím
    s += p('M892 262 L1146 276 Q1154 277 1154 286 L1152 384 Q1152 393 1143 392 L894 378 Q886 377 886 368 L886 270 Q886 262 892 262Z', '#0f373d', 4)
    # loa
    for i in range(4):
        for a, b in ((930, 1010), (1024, 1104)):
            y = 416 + i*15 + (a-930)*.055
            s += f'<path d="M{a} {y} L{b} {y+4.4}" stroke="#0b2c33" stroke-width="6.5" stroke-linecap="round"/><path d="M{a} {y+5} L{b} {y+9.4}" stroke="#58b3a5" stroke-width="1.8" stroke-linecap="round" opacity=".7"/>'
    s += '<text x="900" y="604" font-family="Georgia" font-style="italic" font-weight="bold" font-size="34" fill="#ffe7b0" transform="rotate(3 900 604)">Sunny Reel</text>'
    return s

def grip():
    s = p('M1288 700 Q1288 727 1308 728 L1396 733 Q1417 734 1418 712 L1420 736 Q1418 758 1396 758 L1310 753 Q1288 752 1287 730Z', '#14151d', 6)
    s += p(GRIP, 'url(#cream)', 7)
    # đèn và ổ nút đỏ
    s += '<g transform="translate(104 5)">' + p('M1196 214 L1308 220 Q1313 220 1313 228 L1311 356 Q1311 364 1304 364 L1196 358 Z', '#d9c39c', 4)
    s += f'<circle cx="1254" cy="298" r="52" fill="#3a2a30" stroke="{INK}" stroke-width="5"/><circle cx="1254" cy="298" r="46" fill="#8a7a68"/>'
    s += f'<text x="1222" y="240" font-family="Arial" font-weight="900" font-size="16" fill="{INK}" transform="rotate(3 1222 243)">REC</text>'
    s += f'<circle cx="1208" cy="235" r="7.5" fill="#6b2a22" stroke="{INK}" stroke-width="3"/></g>'
    # cao su chống trượt
    s += p('M1290 392 L1423 399 L1418 712 Q1417 734 1396 733 L1308 728 Q1288 727 1288 706 Z', 'url(#dark)', 6)
    for i in range(12): s += f'<path d="M1306 {416+i*15} L1406 {421+i*15}" stroke="#171923" stroke-width="6" stroke-linecap="round"/><path d="M1306 {420+i*15} L1406 {425+i*15}" stroke="#666b7e" stroke-width="1.6"/>'
    s += hi('M1302 192 L1408 197', 5, .95)
    return s

# ---- Màn hình lật. Lỗ trong suốt ở giữa là chỗ hình camera hiện ra.
OUTER = 'M150 146 L776 108 Q804 106 804 134 L808 602 Q808 630 780 631 L172 648 Q144 649 142 622 L122 178 Q121 148 150 146 Z'
HOLE = 'M172 186 L754 151 Q764 150 764 160 L768 580 Q768 589 759 589 L188 604 Q179 604 178 595 L162 197 Q162 187 172 186 Z'
def lcd():
    s = p('M800 176 L846 180 L846 560 L802 556 Z', 'url(#creamside)', 6)
    for y in (196, 330, 486): s += p(f'M806 {y} L842 {y+2} L842 {y+52} L806 {y+50} Z', 'url(#dark)', 4.5) + hi(f'M812 {y+8} L836 {y+9.5}', 3, .45)
    # bề dày phía dưới và bên trái
    s += p('M122 178 L142 622 Q144 649 172 648 L780 631 Q808 630 808 602 L808 626 Q806 654 780 655 L166 674 Q128 674 126 640 L106 200 Q106 176 122 178Z', 'url(#creamside)', 6)
    s += f'<path fill-rule="evenodd" d="{OUTER} {HOLE}" fill="url(#cream)" stroke="{INK}" stroke-width="7" stroke-linejoin="round"/>'
    s += f'<path fill-rule="evenodd" d="M160 172 L760 137 Q778 136 778 156 L782 586 Q782 602 766 603 L184 618 Q166 618 165 600 L148 192 Q148 173 160 172 Z {HOLE}" fill="#23303a" stroke="{INK}" stroke-width="4"/>'
    s += hi('M136 172 Q138 160 152 158 L774 121 Q788 120 791 130', 5.5, .95)
    s += hi('M154 196 L170 590', 2.5, .4, '#9fe6e0')
    return s
def label():
    """Mẩu băng giấy dán ở mép dưới màn hình, chữ do app viết."""
    return p('M392 604 L408 596 L396 588 L590 582 L580 592 L594 600 L584 622 L404 628 L410 616Z', '#bfe8cf', 3.5) + shade('M392 604 L404 628 L584 622 L588 612Z', '#2f8f83', .2)

# ---- Dáng cầm dọc, khung 780x1480: màn hình lật lên trên, thân máy ở giữa, tay cầm ở dưới.
# Tay phải, phím và nút đỏ dùng lại hình của dáng ngang; phép dời phải khớp Pose.upright trong lib/camcorder.dart.
V_SHELL = 'M92 612 L528 608 Q560 608 561 640 L564 842 Q564 876 532 876 L90 880 Q58 880 58 848 L60 644 Q60 612 92 612Z'
V_OUTER = 'M78 24 L702 14 Q732 14 733 42 L742 540 Q742 569 714 570 L66 577 Q38 577 38 549 L48 52 Q50 24 78 24Z'
V_HOLE = 'M102 66 L680 58 Q690 58 690 68 L698 502 Q698 512 688 512 L94 518 Q84 518 84 508 L92 76 Q92 66 102 66Z'
V_PANEL = 'M98 632 L522 628 Q540 628 541 646 L543 838 Q543 855 526 855 L96 859 Q79 859 79 842 L81 649 Q81 632 98 632Z'
def upright():
    s = '<g transform="translate(-704 602)">' + scope(74) + '</g>'
    s += '<g transform="translate(-1095 661) scale(1.05)">' + grip() + '</g>'
    # bản lề nằm ngang nối màn hình với thân máy
    s += p('M116 560 L540 556 L540 622 L116 626Z', 'url(#creamside)', 6)
    for x in (150, 290, 430): s += p(f'M{x} 572 H{x+92} V618 H{x}Z', 'url(#dark)', 4.5) + hi(f'M{x+8} 580 H{x+84}', 3, .45)
    # thân máy
    s += p('M58 840 L58 866 Q58 906 94 906 L530 902 Q565 902 564 866 L564 838Z', 'url(#creamside)', 6)
    s += p(V_SHELL, 'url(#cream)', 7) + hi('M78 630 Q80 622 96 621 L526 617', 6, .95)
    s += p(V_PANEL, 'url(#teal)', 6) + f'<clipPath id="vp"><path d="{V_PANEL}"/></clipPath><g clip-path="url(#vp)">'
    for i, c in enumerate(['#ffe7b0', '#ffc13d', '#f28a35', '#d8452e']):
        s += f'<path d="M322 {824+i*11} Q440 {820+i*11} 550 {756+i*11} L550 {768+i*11} Q440 {832+i*11} 316 {834+i*11}Z" fill="{c}"/>'
    s += '<path d="M60 620 L190 620 L110 870 L60 870Z" fill="#fff" opacity=".09"/></g>' + hi('M100 641 L518 637', 3.5, .45, '#b9fff0')
    for x, y in ((526, 645), (528, 841)): s += screw(x, y)
    s += '<g transform="translate(-965.2 331.6) scale(1.2)">' + p('M892 262 L1146 276 Q1154 277 1154 286 L1152 384 Q1152 393 1143 392 L894 378 Q886 377 886 368 L886 270 Q886 262 892 262Z', '#0f373d', 4) + '</g>'
    for i in range(6):
        y = 668 + i*14
        s += f'<path d="M440 {y} H506" stroke="#0b2c33" stroke-width="6.5" stroke-linecap="round"/><path d="M440 {y+5} H506" stroke="#58b3a5" stroke-width="1.8" stroke-linecap="round" opacity=".7"/>'
    s += '<text x="98" y="843" font-family="Georgia" font-style="italic" font-weight="bold" font-size="33" fill="#ffe7b0">Sunny Reel</text>'
    # màn hình lật
    s += p('M38 540 L38 572 Q38 606 70 606 L712 598 Q743 598 742 566 L742 536Z', 'url(#creamside)', 6)
    s += f'<path fill-rule="evenodd" d="{V_OUTER} {V_HOLE}" fill="url(#cream)" stroke="{INK}" stroke-width="7" stroke-linejoin="round"/>'
    s += f'<path fill-rule="evenodd" d="M92 50 L688 42 Q706 42 706 60 L714 510 Q714 527 698 527 L84 534 Q68 534 68 517 L76 67 Q76 50 92 50Z {V_HOLE}" fill="#23303a" stroke="{INK}" stroke-width="4"/>'
    s += hi('M62 46 Q64 34 80 34 L700 25 Q716 25 720 34', 5.5, .95) + hi('M83 76 L76 500', 2.5, .4, '#9fe6e0')
    return s + '<g transform="translate(-103 -46)">' + label() + '</g>'

# ---- Tay
# Dáng cầm: ngón cái đặt ở mặt trước, gò ngón cái ôm cạnh máy, bốn ngón kia vòng ra sau nên khuất.
# Vẽ cho tay phải; tay trái là hình lật gương.
def hand_back():
    """Phần nằm sau máy: mu bàn tay."""
    s = p('M1290 400 Q1350 352 1424 362 Q1462 362 1486 392 Q1524 398 1544 432 Q1580 446 1598 484 Q1660 548 1740 600 L1600 880 L1420 760 L1300 640Z', 'url(#skin)', 7)
    s += '<path d="M1290 400 Q1350 352 1424 362 Q1462 362 1486 392 Q1524 398 1544 432 Q1580 446 1598 484 Q1660 548 1740 600 L1600 880 L1420 760 L1300 640Z" fill="url(#far)"/>'
    for d in ('M1486 392 Q1478 412 1484 434', 'M1544 432 Q1534 450 1538 470'):
        s += f'<path d="{d}" fill="none" stroke="{INK}" stroke-width="4.5" stroke-linecap="round"/>'
    return s

def hand_front(extra=''):
    """Phần nằm trước máy: ngón cái, gò ngón cái, cổ tay, tay áo."""
    s = p('M1888 540 L1888 1100 L1480 1100 L1545 885 L1735 600 Q1800 556 1888 540Z', 'url(#sleeve)', 7)
    s += finger('M1548 566 Q1476 520 1436 456 Q1398 386 1358 340 Q1330 312 1302 326 Q1280 342 1294 376 Q1318 420 1330 470 Q1338 520 1318 578 Q1296 652 1332 722 Q1390 806 1500 870 L1640 700', 'url(#skin)')
    # bóng mềm ở cạnh dưới ngón cái và gò
    s += shade('M1294 376 Q1318 420 1330 470 Q1338 520 1318 578 Q1296 652 1332 722 Q1390 806 1500 870 L1540 820 Q1420 772 1372 690 Q1344 630 1360 566 Q1372 500 1346 446 Q1322 404 1294 376Z', '#8c2f3a', .3)
    s += hi('M1370 372 Q1408 420 1440 486 Q1462 524 1494 548', 8, .55, '#fff1cf')
    # móng nhìn thẳng, nếp khớp ngón
    s += p('M1306 340 Q1322 328 1342 346 Q1358 364 1360 382 Q1346 394 1330 390 Q1308 366 1306 340Z', '#ffe3c6', 4)
    s += hi('M1352 452 Q1370 440 1388 436', 4, .6, INK) + hi('M1358 466 Q1374 455 1388 452', 3, .4, INK)
    # đường chỉ tay quanh gò
    s += hi('M1402 760 Q1450 720 1462 650', 4, .35, INK)
    s += extra
    s += p('M1700 566 Q1600 670 1510 872 L1568 906 Q1650 716 1762 612Z', '#fff2cf', 6)
    return s

LEFT = '<g transform="translate(1458 128) scale(-1 1)">'

# Tay phải ôm tay cầm: lòng bàn tay ở sau, ngón cái dựng dọc mép phải, bốn ngón vòng ra mép trái.
def tube(d, w, sw=7):
    """Ngón tay là một nét rất dày, viền mực bên ngoài."""
    a = 'fill="none" stroke-linecap="round" stroke-linejoin="round"'
    return f'<path d="{d}" {a} stroke="{INK}" stroke-width="{w+2*sw}"/><path d="{d}" {a} stroke="url(#skinR)" stroke-width="{w}"/>'

INDEX = 'M1340 356 Q1286 350 1266 364'

def right_back():
    s = p('M1400 300 L1420 262 Q1420 238 1436 231 Q1453 226 1461 249 Q1467 275 1488 302 Q1504 320 1510 348 Q1522 394 1547 432 Q1574 480 1584 540 Q1596 588 1642 620 L1800 712 L1690 930 Q1600 850 1512 788 Q1440 776 1396 730Z', 'url(#skin)', 7)
    # lòng bàn tay khuất nắng giữa tay cầm và ngón cái
    s += shade('M1400 322 L1426 318 Q1446 372 1450 436 Q1446 480 1410 520Z', '#8c2f3a', .5)
    s += p('M1427 318 Q1446 372 1450 438', 'none', 4.5)
    s += shade('M1400 600 Q1440 690 1530 742 Q1620 790 1716 878 L1690 930 Q1600 850 1512 788 Q1440 776 1396 730Z', '#8c2f3a', .32)
    s += hi('M1498 338 Q1514 396 1540 440 Q1562 484 1571 536', 8, .55, '#fff1cf')
    # móng nhìn nghiêng, nếp khớp, nếp cổ tay
    s += p('M1445 236 Q1457 238 1462 260 Q1466 276 1476 289 Q1458 284 1450 266 Q1444 250 1445 236Z', '#ffe3c6', 3.5)
    s += hi('M1462 326 Q1476 318 1488 322', 4, .55, INK) + hi('M1465 340 Q1478 333 1490 336', 3, .4, INK)
    s += hi('M1516 752 Q1540 690 1588 640', 4, .4, INK) + hi('M1534 762 Q1560 704 1606 658', 3, .3, INK)
    s += '<g transform="translate(1512 560) rotate(52)">' + p('M-38 -15 H38 Q52 -15 52 0 Q52 15 38 15 H-38 Q-52 15 -52 0 Q-52 -15 -38 -15Z', '#f7d9a8', 4)
    s += '<rect x="-16" y="-15" width="32" height="30" fill="#e7b983" opacity=".9"/>' + ''.join(f'<circle cx="{x}" cy="{y}" r="2" fill="#a8683d"/>' for x in (-8, 0, 8) for y in (-7, 0, 7)) + '</g>'
    s += p('M1750 650 Q1830 640 1888 680 L1888 1100 L1560 1100 L1640 880Z', 'url(#sleeve)', 7)
    s += p('M1716 640 Q1690 760 1610 868 L1660 906 Q1748 790 1778 662Z', '#fff2cf', 6)
    return s + tube(INDEX, 50)

def right_hand():
    """Bốn đầu ngón ôm mép trái tay cầm, ngón trên đè ngón dưới."""
    fs = [('M1262 602 Q1258 632 1290 652', 42, (1296, 654)), ('M1256 524 Q1252 572 1302 598', 50, (1309, 600)),
          ('M1256 442 Q1252 492 1294 522', 50, (1301, 525)), ('M1266 364 Q1244 396 1290 428', 48, (1296, 431))]
    s = f'<clipPath id="gr"><path d="{GRIP}"/></clipPath>'
    for d, w, (x, y) in fs:
        s += f'<g clip-path="url(#gr)"><path d="{d}" transform="translate(9 12)" fill="none" stroke="#000" stroke-width="{w+14}" stroke-linecap="round" opacity=".28"/></g>'
        s += tube(d, w)
        s += f'<path d="{d}" transform="translate(-3 {w*.36:.0f})" fill="none" stroke="#8c2f3a" stroke-width="{w*.2:.0f}" stroke-linecap="round" opacity=".28"/>'
        s += f'<g transform="translate({x} {y}) rotate(32)">' + p('M-13 -11 Q2 -15 9 -8 Q14 0 9 8 Q2 15 -13 11 Q-17 0 -13 -11Z', '#ffe3c6', 3.5) + '</g>'
    # nối đốt trên của ngón trỏ, bỏ nét ngang ở khớp
    s += f'<clipPath id="ot"><path d="M1200 300 H1287 V396 H1200Z"/></clipPath><path d="{INDEX}" clip-path="url(#ot)" fill="none" stroke="url(#skinR)" stroke-width="50" stroke-linecap="round"/>'
    s += hi('M1248 352 Q1258 346 1274 345', 6, .55, '#fff1cf') + hi('M1240 440 Q1238 462 1244 478', 6, .45, '#fff1cf') + hi('M1240 526 Q1238 546 1246 560', 6, .4, '#fff1cf')
    return s

def left_back():
    return LEFT + hand_back() + '</g>'

def left_hand():
    return LEFT + hand_front() + '</g>'

def bracelet(colors):
    """Vòng hạt ở cổ tay phải, chỗ luôn nhìn thấy trên mọi cỡ màn hình."""
    s = ''
    for i in range(11):
        t = i / 10
        x, y = 1606 - 152*t + 26*(4*t*(1-t)), 568 + 202*t + 18*(4*t*(1-t))
        s += f'<ellipse cx="{x:.0f}" cy="{y:.0f}" rx="13" ry="17" fill="{colors[i % len(colors)]}" stroke="{INK}" stroke-width="4" transform="rotate({-52 + 24*t:.0f} {x:.0f} {y:.0f})"/>'
    return s

# ---- Bóng lá loang nắng, nét đặc trưng của kiểu vẽ này
def dapples():
    import random
    r = random.Random(7); s = ''
    for _ in range(46):
        x, y = r.uniform(840, 1330), r.uniform(150, 700)
        a = r.uniform(12, 40)
        s += f'<ellipse cx="{x:.0f}" cy="{y:.0f}" rx="{a:.0f}" ry="{a*.55:.0f}" transform="rotate({r.uniform(-50,20):.0f} {x:.0f} {y:.0f})"/>'
    return (f'<clipPath id="sh"><path d="{SHELL}"/></clipPath><g clip-path="url(#sh)">'
            f'<path d="M836 420 Q1000 380 1120 500 Q1240 600 1340 520 L1340 700 L836 700Z" fill="#3a1d4a" opacity=".22" filter="url(#soft)"/>'
            f'<g fill="#fff0b8" opacity=".12" filter="url(#soft2)">{s}</g></g>')

# ---- Phím bấm rời, để app nhấn xuống được
KEYS = [(898, 'back', '#fff4d6', '#c8b28a'), (961, 'play', '#ffc93f', '#c98516'), (1024, 'next', '#fff4d6', '#c8b28a'), (1087, 'flip', '#fff4d6', '#c8b28a')]
def key(x, kind, top, side):
    y = 274 + (x-898)*.055
    s = p(f'M{x} {y+8} Q{x} {y} {x+8} {y} L{x+50} {y+2.6} Q{x+58} {y+3} {x+58} {y+11} L{x+57} {y+94} Q{x+57} {y+101} {x+49} {y+101} L{x+8} {y+98} Q{x} {y+98} {x} {y+90}Z', side, 4.5)
    s += p(f'M{x+5} {y+9} Q{x+5} {y+4} {x+11} {y+4} L{x+47} {y+6} Q{x+53} {y+6} {x+53} {y+12} L{x+52} {y+74} Q{x+52} {y+80} {x+46} {y+80} L{x+11} {y+78} Q{x+5} {y+78} {x+5} {y+72}Z', top, 3)
    s += hi(f'M{x+11} {y+11} L{x+45} {y+13}', 3.5, .9)
    cx, cy = x+29, y+43
    t = {'play': f'M{cx-9} {cy-14} L{cx+14} {cy} L{cx-9} {cy+14}Z',
         'back': f'M{cx} {cy-11} L{cx-15} {cy} L{cx} {cy+11}Z M{cx+14} {cy-11} L{cx-1} {cy} L{cx+14} {cy+11}Z',
         'next': f'M{cx} {cy-11} L{cx+15} {cy} L{cx} {cy+11}Z M{cx-14} {cy-11} L{cx+1} {cy} L{cx-14} {cy+11}Z'}.get(kind)
    if t: s += f'<path d="{t}" fill="{INK}"/>'
    else:  # đổi camera trước, sau
        s += f'<g fill="none" stroke="{INK}" stroke-width="5" stroke-linecap="round"><path d="M{cx-12} {cy-3} A13 13 0 0 1 {cx+10} {cy-8}"/><path d="M{cx+12} {cy+3} A13 13 0 0 1 {cx-10} {cy+8}"/></g><path d="M{cx+15} {cy-15} L{cx+14} {cy-1} L{cx+3} {cy-7}Z M{cx-15} {cy+15} L{cx-14} {cy+1} L{cx-3} {cy+7}Z" fill="{INK}"/>'
    return s
def rec():
    return (f'<circle cx="1254" cy="302" r="40" fill="#7c1420" stroke="{INK}" stroke-width="5"/>'
            f'<circle cx="1254" cy="295" r="39" fill="url(#red)" stroke="{INK}" stroke-width="4.5"/>'
            '<ellipse cx="1240" cy="277" rx="14" ry="8" fill="#fff" opacity=".7" transform="rotate(-25 1240 277)"/>')

def render(name, inner, scale=1.25, swap={}, box=(-200, 2088, 780)):
    x, w, h = box
    svg = f'<svg xmlns="http://www.w3.org/2000/svg" width="{w}" height="{h}" viewBox="{x} 0 {w} {h}">{DEFS}{inner}</svg>'
    for old, new in swap.items(): svg = svg.replace(old, new)
    with tempfile.TemporaryDirectory() as d:
        f = os.path.join(d, 'a.html'); png = os.path.join(d, 'a.png')
        open(f, 'w', encoding='utf-8').write(f'<body style="margin:0;background:transparent">{svg}')
        subprocess.run([CHROME, '--headless=new', '--disable-gpu', '--hide-scrollbars', f'--force-device-scale-factor={scale}',
                        '--default-background-color=00000000', f'--window-size={w},{h}', f'--screenshot={png}',
                        f'--user-data-dir={d}/u', 'file:///' + f.replace('\\', '/')], check=True, capture_output=True, timeout=60)
        im = Image.open(png).convert('RGBA'); im.load()
    return im

# ---- Bộ sưu tập. Mã phải trùng với lib/outfit.dart
def paint(t, dark, light, band, stripes=None, cream=None):
    m = dict(zip(('#2f8f83', '#1c6b67', '#134a51'), t)) | {'#0f373d': dark, '#0b2c33': dark, '#58b3a5': light, '#1f726d': band}
    if stripes: m |= dict(zip(('"#ffe7b0"/>', '"#ffc13d"/>', '"#f28a35"/>', '"#d8452e"/>'), (f'"{c}"/>' for c in stripes)))
    if cream: m |= {f'stop-color="{o}"': f'stop-color="{n}"' for o, n in zip(('#fff8e6', '#f0e2c4', '#cdb692', '#b79f7e', '#e5d3b0', '#fffaf0', '#ecdcba', '#a98f70'), cream)}
    return m
MACHINES = {
    'sunny': {},
    'cherry': paint(('#e8685a', '#c23a38', '#7f1f30'), '#4a1220', '#ff9d8c', '#a92f34', ('#fff2cf', '#ffd257', '#4fb3a5', '#1f726d')),
    'lemon': paint(('#ffdc62', '#f5b431', '#cc7f1e'), '#5c3410', '#fff0a8', '#e09a22', ('#fff8e6', '#f28a35', '#d8452e', '#1f726d')),
    'mint': paint(('#a6e6cd', '#6cc9ab', '#3a947f'), '#1b4f48', '#e2fff2', '#58b598', ('#fff8e6', '#ff9ec4', '#ee6fa4', '#7a5cc2')),
    'bubblegum': paint(('#ffb3cf', '#f07dab', '#b94d86'), '#5a1c44', '#ffe2ee', '#e06a9c', ('#fff8e6', '#ffd257', '#5cc4d8', '#7a5cc2')),
    'midnight': paint(('#4a4f8c', '#2b2f62', '#171937'), '#0c0e22', '#8f96e0', '#5b4fa8', ('#ffd9f0', '#ff8fc0', '#a06be0', '#4f7fe0'),
                      ('#6d7090', '#4a4d6b', '#2e3049', '#26283c', '#52556f', '#7b7ea0', '#53567a', '#2a2c44')),
}
SKIN = ('#ffcf9f', '#eda873', '#c9764d', '#e39a68', '#ffe3c6', '#fff1cf')
TONES = [('#ffe3cb', '#f6c6a4', '#dc9a7a', '#efb592', '#fff1e6', '#ffffff'), SKIN, ('#efbd8b', '#d2945f', '#a4663f', '#c4854f', '#fbdcb8', '#ffe6bf'),
         ('#c78c5f', '#a2683f', '#70412a', '#925a36', '#e6b78f', '#f0c79a'), ('#8d5c3f', '#6b432d', '#43281d', '#5e3a27', '#c1906c', '#c58f66')]
BEADS = [('#e63a2e', '#ffc13d', '#2f8f83'), ('#5cc4d8', '#fff8e6', '#3f7fd0'), ('#ff9ec4', '#fff8e6', '#a06be0'), ('#ffc13d', '#2b1d26', '#fff8e6')]

def die(shape, x=0):
    """Nhãn dán: hình có viền giấy trắng bao quanh."""
    return (f'<g transform="translate({x} 100)"><g stroke="{INK}" stroke-width="20" stroke-linejoin="round" stroke-linecap="round">{shape}</g>'
            f'<g stroke="#fffaf0" stroke-width="14" stroke-linejoin="round" stroke-linecap="round">{shape}</g>'
            f'<g stroke="{INK}" stroke-width="3" stroke-linejoin="round" stroke-linecap="round">{shape}</g></g>')
def f(d, c): return f'<path d="{d}" fill="{c}"/>'
STICKERS = {
    'sun': ''.join(f'<path d="M-7 -20 L0 -34 L7 -20Z" fill="#f28a35" transform="rotate({i*36})"/>' for i in range(10)) + '<circle r="19" fill="#ffc13d"/><path d="M-8 3 Q0 11 8 3" fill="none"/><circle cx="-6" cy="-4" r="1.2"/><circle cx="6" cy="-4" r="1.2"/>',
    'wave': f('M-34 22 Q-34 -26 4 -28 Q30 -28 30 -8 Q20 -18 8 -10 Q-2 0 8 10 Q18 18 34 14 L34 24Z', '#3fa7c9') + f('M-20 20 Q-22 -6 -4 -14', 'none'),
    'popsicle': f('M-5 12 H5 V34 Q0 38 -5 34Z', '#e7c58a') + f('M-17 14 V-16 Q-17 -34 0 -34 Q17 -34 17 -16 V14Z', '#ff7d9c') + f('M-17 -6 H17 V14 H-17Z', '#ffd257') + f('M-7 -22 V-12', 'none'),
    'melon': f('M-34 -10 H34 Q30 26 0 28 Q-30 26 -34 -10Z', '#3f9a58') + f('M-27 -10 H27 Q23 18 0 20 Q-23 18 -27 -10Z', '#ff5f57') + ''.join(f'<path d="M{x} {y} v4"/>' for x, y in ((-12, -2), (0, 4), (12, -2))),
    'cassette': '<rect x="-34" y="-22" width="68" height="44" rx="5" fill="#f28a35"/><rect x="-26" y="-15" width="52" height="24" rx="3" fill="#fff2cf"/><circle cx="-12" cy="-3" r="6" fill="#1f726d"/><circle cx="12" cy="-3" r="6" fill="#1f726d"/>' + f('M-16 22 L-12 13 H12 L16 22Z', '#c9601c'),
    'star': f('M0 -34 L10 -12 L34 -9 L16 8 L21 32 L0 20 L-21 32 L-16 8 L-34 -9 L-10 -12Z', '#ffc13d'),
    'umbrella': f('M0 -6 V30 Q0 36 7 34', 'none') + f('M-34 2 Q-30 -32 0 -32 Q30 -32 34 2 Q22 -6 11 2 Q0 -6 -11 2 Q-22 -6 -34 2Z', '#e63a2e') + f('M-11 2 Q-10 -24 0 -32 Q10 -24 11 2 Q0 -6 -11 2Z', '#fff2cf'),
    'cloud': f('M-26 18 Q-38 16 -34 2 Q-30 -8 -20 -6 Q-16 -26 4 -24 Q20 -22 21 -6 Q36 -6 35 8 Q34 18 24 18Z', '#bfe6f2') + f('M-8 6 Q0 13 8 6', 'none') + '<circle cx="-9" cy="-2" r="1.2"/><circle cx="9" cy="-2" r="1.2"/>',
    'flower': ''.join(f'<ellipse cx="0" cy="-20" rx="10" ry="14" fill="#ff9ec4" transform="rotate({i*60})"/>' for i in range(6)) + '<circle r="10" fill="#ffc13d"/>',
}

def main():
    from concurrent.futures import ThreadPoolExecutor
    os.makedirs(OUT, exist_ok=True)
    def save(im, name, q=92): im.save(os.path.join(OUT, name + '.webp'), quality=q, method=6)
    def crop(im, x, y, w, h):
        k = 1.25
        return im.crop((round((x+200)*k), round(y*k), round((x+w+200)*k), round((y+h)*k)))
    machine = body() + dapples() + grip() + lcd() + label()
    jobs = {f'machine_{n}': (machine, m) for n, m in MACHINES.items()}
    jobs |= {f'upright_{n}': (upright(), m) for n, m in MACHINES.items()}
    for i, t in enumerate(TONES):
        sw = dict(zip(SKIN, t))
        jobs[f'hands_back_{i}'] = (left_back() + right_back(), sw)
        jobs[f'hands_front_{i}'] = (right_hand() + left_hand(), sw)
    for i, c in enumerate(BEADS): jobs[f'bracelet_{i}'] = (bracelet(c), {})
    jobs['keys'] = (''.join(key(*k) for k in KEYS) + '<g transform="translate(104 5)">' + rec() + '</g>', {})
    jobs['stickers'] = (''.join(die(d, i*200) for i, d in enumerate(STICKERS.values())), {})
    only = os.environ.get('ONLY')  # ví dụ ONLY=bracelet để vẽ lại riêng vòng tay
    if only: jobs = {n: j for n, j in jobs.items() if n.startswith(only)}
    with ThreadPoolExecutor(4) as pool:
        done = dict(zip(jobs, pool.map(lambda j: render(j[0], j[1][0], swap=j[1][1], **({'box': (0, 780, 1480)} if j[0].startswith('upright') else {})), jobs.items())))
    for n, im in done.items():
        if n.startswith(('machine', 'upright', 'hands')): save(im, n)
        elif n.startswith('bracelet'): save(crop(im, 1420, 530, 230, 250), n)
    if only: return
    for x, kind, *_ in KEYS: save(crop(done['keys'], x-4, 268, 68, 116), 'key_' + kind, 94)
    save(crop(done['keys'], 1312, 255, 92, 100), 'rec', 94)
    for i, n in enumerate(STICKERS): save(crop(done['stickers'], i*200-50, 50, 100, 100), 'sticker_' + n, 94)
    # icon: mặt trời trên sọc nắng
    ic = '<rect x="0" y="0" width="780" height="780" fill="url(#teal)"/>'
    for i, c in enumerate(['#ffe7b0', '#ffc13d', '#f28a35', '#d8452e']):
        ic += f'<path d="M-10 {590+i*52} L330 {590+i*52} Q560 {590+i*52} 790 {400+i*52} L790 {454+i*52} Q560 {644+i*52} 330 {644+i*52} L-10 {644+i*52}Z" fill="{c}"/>'
    ic += '<g transform="translate(390 350) scale(6.4)">' + f'<circle r="38" fill="#fff8e6" stroke="{INK}" stroke-width="3"/>'
    ic += ''.join(f'<path d="M-6 -20 L0 -33 L6 -20Z" fill="#f28a35" transform="rotate({i*36})"/>' for i in range(10))
    ic += f'<circle r="18" fill="url(#red)" stroke="{INK}" stroke-width="3"/><ellipse cx="-6" cy="-8" rx="5" ry="3" fill="#fff" opacity=".7" transform="rotate(-25 -6 -8)"/></g>'
    im = render('icon', ic).crop((250, 0, 1225, 975)).convert('RGB').resize((1024, 1024), Image.LANCZOS)
    im.save(os.path.join(os.path.dirname(OUT), 'icon.png'))
    if len(sys.argv) > 1:  # xem thử trên nền giả
        back = done['hands_back_1'].copy()
        for n in ('machine_sunny', 'hands_front_1', 'bracelet_0'): back.alpha_composite(done[n])
        sprites = done['keys']
        bg = Image.new('RGBA', back.size, '#7fae6a'); bg.alpha_composite(back); bg.alpha_composite(sprites)
        bg.convert('RGB').save(sys.argv[1])
main()
