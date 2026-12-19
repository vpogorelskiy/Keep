"""Turn pdftocairo SVGs with raster knockout masks into plain vector SVGs.

Usage: python3 -I sanitize_svg.py <in.svg> <out.svg>

A masked fill is emitted by pdftocairo as <g clip-path><g mask><rect/></g></g>, where the
clip path carries the real symbol shape and the mask only cuts thin knockout gaps. The masked
group is replaced by a filled <path> using the innermost non-rectangular clip shape, and all
<image>, <mask>, <filter> definitions are dropped. Knockout gaps are lost; shapes stay vector.
"""
import re
import sys
import xml.etree.ElementTree as ET

SVG = "http://www.w3.org/2000/svg"
XLINK = "http://www.w3.org/1999/xlink"
ET.register_namespace("", SVG)
ET.register_namespace("xlink", XLINK)


def tag(el):
    return el.tag.split("}")[-1]


def is_rect_path(d):
    return len(re.findall(r"[A-Za-z]", d)) <= 6


def main(src, dst):
    tree = ET.parse(src)
    root = tree.getroot()
    clips = {}
    for cp in root.iter(f"{{{SVG}}}clipPath"):
        path = cp.find(f"{{{SVG}}}path")
        if path is not None:
            clips[cp.get("id")] = (path.get("d"), path.get("clip-rule", "nonzero"))

    def walk(parent, clip_stack):
        for i, child in enumerate(list(parent)):
            name = tag(child)
            if name == "defs":
                parent.remove(child)
                continue
            ref = child.get("clip-path")
            stack = clip_stack + ([ref[5:-1]] if ref else [])
            if name == "g" and child.get("mask"):
                shapes = [clips[c] for c in stack if c in clips and not is_rect_path(clips[c][0])]
                index = list(parent).index(child)
                parent.remove(child)
                if shapes:
                    d, rule = shapes[-1]
                    path = ET.Element(f"{{{SVG}}}path", {"fill-rule": rule, "fill": "rgb(0%, 0%, 0%)", "d": d})
                    parent.insert(index, path)
                continue
            if ref:
                del child.attrib["clip-path"]
            walk(child, stack)

    walk(root, [])
    tree.write(dst, xml_declaration=True, encoding="UTF-8")


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
