import sys
import pathops
from fontTools.ttLib import TTFont
from fontTools.pens.ttGlyphPen import TTGlyphPen
from fontTools.pens.cu2quPen import Cu2QuPen
from fontTools.ttLib.tables import ttProgram

KEYS = (9.0, 36.0)
VALUES = (1 / 24, 1 / 32)


def skia_ratio(text_size):
    if text_size <= KEYS[0]:
        return VALUES[0]
    if text_size >= KEYS[1]:
        return VALUES[1]
    t = (text_size - KEYS[0]) / (KEYS[1] - KEYS[0])
    return VALUES[0] + t * (VALUES[1] - VALUES[0])


def embolden(src, dst, family, style, ps_name, ref_size):
    font = TTFont(src)
    upm = font["head"].unitsPerEm
    width = skia_ratio(ref_size) * upm
    glyf = font["glyf"]
    glyph_set = font.getGlyphSet()
    for name in font.getGlyphOrder():
        g = glyf[name]
        if g.isComposite() or g.numberOfContours == 0:
            continue
        path = pathops.Path()
        glyph_set[name].draw(path.getPen())
        stroked = pathops.Path()
        glyph_set[name].draw(stroked.getPen())
        stroked.stroke(width, pathops.LineCap.BUTT_CAP, pathops.LineJoin.MITER_JOIN, 4)
        result = pathops.op(path, stroked, pathops.PathOp.UNION, fix_winding=True)
        pen = TTGlyphPen(None)
        result.draw(Cu2QuPen(pen, max_err=1.0, reverse_direction=False))
        new_glyph = pen.glyph()
        new_glyph.recalcBounds(glyf)
        glyf[name] = new_glyph
    for tag in ("fpgm", "prep", "cvt ", "gasp", "hdmx", "LTSH", "VDMX"):
        if tag in font:
            del font[tag]
    for name in font.getGlyphOrder():
        g = glyf[name]
        if g.numberOfContours != 0 or g.isComposite():
            program = ttProgram.Program()
            program.fromBytecode(b"")
            g.program = program
    names = font["name"]
    for rec in list(names.names):
        if rec.nameID in (1, 4, 6, 16, 17, 3):
            names.removeNames(nameID=rec.nameID)
    names.setName(family, 1, 3, 1, 0x409)
    names.setName(style, 2, 3, 1, 0x409)
    names.setName(f"{family} {style}", 4, 3, 1, 0x409)
    names.setName(ps_name, 6, 3, 1, 0x409)
    names.setName(ps_name, 3, 3, 1, 0x409)
    font.save(dst)


if __name__ == "__main__":
    base, out = sys.argv[1], sys.argv[2]
    buckets = {"S": 11.0, "M": 14.5, "L": 19.0, "XL": 28.0}
    for weight in ("Regular", "Medium"):
        for key, size in buckets.items():
            ps = f"InterFB-{weight}{key}"
            embolden(f"{base}/Inter-{weight}.ttf", f"{out}/{ps}.ttf", f"Inter FB {weight} {key}", "Regular", ps, size)
            print("written", ps)
