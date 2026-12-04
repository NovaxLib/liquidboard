#!/usr/bin/env python3
"""Adds the liquid-glass hooks to the baksmali output of gboard-patches.rve.

usage: hook2.py <smali_root>
"""
import os
import sys

PKG = "dev/jason/gboardpatches/extension/frostedglass"
LG = "L%s/GboardLiquidGlass;" % PKG
SHAPE = "L%s/GboardFrostedGlassShape;" % PKG


def patch_method(path, signature, start_call=None, end_call=None):
    with open(path, encoding="utf8") as f:
        lines = f.read().split("\n")
    if any("GboardLiquidGlass;->" in l and l.strip().startswith("invoke-static") and
           (start_call and start_call in l) for l in lines):
        sys.exit("ERROR: %s already patched" % path)

    # locate the method
    start = None
    for i, l in enumerate(lines):
        s = l.rstrip()
        if s.startswith(".method") and s.endswith(" " + signature):
            start = i
            break
    if start is None:
        sys.exit("ERROR: method %s not found in %s" % (signature, path))
    end = start
    while not lines[end].startswith(".end method"):
        end += 1

    inserted = 0
    # --- hook at method entry ---
    if start_call:
        i = start + 1
        seen_regs = False
        in_ann = False
        while i < end:
            s = lines[i].strip()
            if s.startswith(".locals") or s.startswith(".registers"):
                seen_regs = True
            elif s.startswith(".annotation"):
                in_ann = True
            elif s.startswith(".end annotation"):
                in_ann = False
            elif seen_regs and not in_ann and s and not s.startswith("."):
                break
            i += 1
        if i >= end:
            sys.exit("ERROR: no instruction found in %s of %s" % (signature, path))
        lines.insert(i, "    " + start_call)
        end += 1
        inserted += 1

    # --- hook before every return-void ---
    if end_call:
        j = start + 1
        while j < end:
            if lines[j].strip() == "return-void":
                lines.insert(j, "    " + end_call)
                j += 1
                end += 1
                inserted += 1
            j += 1
        if inserted == (1 if start_call else 0):
            sys.exit("ERROR: no return-void in %s of %s" % (signature, path))

    with open(path, "w", encoding="utf8") as f:
        f.write("\n".join(lines))
    print("patched %-60s %d insertion(s)" % (os.path.basename(path) + " " + signature.split("(")[0], inserted))


def main(root):
    base = os.path.join(root, PKG)
    patch_method(
        os.path.join(base, "GboardFrostedGlassLayerDrawable.smali"),
        "draw(Landroid/graphics/Canvas;)V",
        start_call="invoke-static/range {p0 .. p1}, %s->drawBackdrop(Landroid/graphics/drawable/Drawable;Landroid/graphics/Canvas;)V" % LG,
        end_call="invoke-static/range {p0 .. p1}, %s->draw(Landroid/graphics/drawable/Drawable;Landroid/graphics/Canvas;)V" % LG,
    )
    patch_method(
        os.path.join(base, "GboardFrostedGlassRuntime$ThemeBlurBackground.smali"),
        "updateBounds(%sIIZ)V" % SHAPE,
        start_call="invoke-static/range {p0 .. p4}, %s->onShape(Landroid/graphics/drawable/Drawable;%sIIZ)V" % (LG, SHAPE),
    )
    rt = os.path.join(base, "GboardFrostedGlassRuntime.smali")
    patch_method(rt, "onWindowShown(Ljava/lang/Object;)V",
                 start_call="invoke-static/range {p0 .. p0}, %s->onShown(Ljava/lang/Object;)V" % LG)
    patch_method(rt, "onWindowHidden(Ljava/lang/Object;)V",
                 start_call="invoke-static/range {p0 .. p0}, %s->onHidden(Ljava/lang/Object;)V" % LG)
    print("all hooks applied")


if __name__ == "__main__":
    main(sys.argv[1])
