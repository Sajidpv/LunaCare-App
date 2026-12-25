"""The bundled fonts, from their upstream files at github.com/google/fonts (SIL OFL 1.1).

Usage: python3 tool/gen_fonts.py FOLDER   (needs: pip install fonttools skia-pathops)
FOLDER holds AnekMalayalam.ttf (ofl/anekmalayalam/AnekMalayalam[wdth,wght].ttf) and
BalooChettan2.ttf (ofl/baloochettan2/BalooChettan2[wght].ttf): the faces of the web app.

Each face is made twice: "Latin" is small and there for the first frame; the full one, with
Malayalam and Latin together, is loaded by lib/core/fonts.dart. The full one must hold Latin
too: with Latin in another file, the comma and space between Malayalam words are drawn wrongly.
"""
import json, sys
from pathlib import Path
from fontTools import subset
from fontTools.ttLib import TTFont
from fontTools.varLib import instancer

src = Path(sys.argv[1])
root = Path(__file__).resolve().parent.parent
out = root / 'assets/fonts'
LATIN = [*range(0x20, 0x7F), *range(0xA0, 0x180), *range(0x2000, 0x2070), 0x20B9, 0x20AC, 0x2122, 0x2190, 0x2191, 0x2192, 0x2193, 0x2212, 0x00D7]
MALAYALAM = [*range(0x0D00, 0x0D80), 0x964, 0x965, 0x200C, 0x200D, 0x25CC]
# Only the weights (400 to 700) and widths (85% to 100%) the design uses.
LIMITS = {'wght': (400, 700), 'wdth': (85, 100)}
have = {}
for name, file, chars, weight in [
    ('AnekLatin', 'AnekMalayalam.ttf', LATIN, None), ('AnekFull', 'AnekMalayalam.ttf', LATIN + MALAYALAM, None),
    # Headings use two weights only. Fixed ones can have their overlapping outlines joined;
    # drawn large, the variable file shows small notches where they cross.
    ('BalooLatin-600', 'BalooChettan2.ttf', LATIN, 600), ('BalooLatin-700', 'BalooChettan2.ttf', LATIN, 700),
    ('BalooFull-600', 'BalooChettan2.ttf', LATIN + MALAYALAM, 600), ('BalooFull-700', 'BalooChettan2.ttf', LATIN + MALAYALAM, 700),
]:
    font = TTFont(src / file)
    options = subset.Options(layout_features=[*subset.Options().layout_features, 'tnum'], name_IDs=[0, 1, 2, 5, 13, 14], notdef_outline=True, hinting=False)
    s = subset.Subsetter(options)
    s.populate(unicodes=chars)
    s.subset(font)
    if weight:
        font = instancer.instantiateVariableFont(font, {'wght': weight}, overlap=instancer.OverlapMode.REMOVE)
    else:
        font = instancer.instantiateVariableFont(font, {a.axisTag: LIMITS[a.axisTag] for a in font['fvar'].axes})
        instancer.setMacOverlapFlags(font['glyf'])
    font.save(out / f'{name}.ttf')
    have[name] = set(font.getBestCmap())
    h = font['hhea']
    print(name, (out / f'{name}.ttf').stat().st_size, h.ascent, h.descent, h.lineGap, font['head'].unitsPerEm)
for lang in ('en', 'ml'):
    words = json.loads((root / f'assets/i18n/{lang}.json').read_text())
    used = {ord(c) for v in words.values() for c in v}
    print(lang, 'not in the full fonts (only the hidden star is expected):', [chr(c) for c in used - have['AnekFull']], [chr(c) for c in used - have['BalooFull-700']])
