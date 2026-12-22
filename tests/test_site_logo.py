"""The site header shows the vector logo, so it stays sharp on high-density screens."""

import xml.etree.ElementTree as ET
from pathlib import Path

from bs4 import BeautifulSoup

HEADER = Path("_includes/header.html")
SVG_NS = "{http://www.w3.org/2000/svg}"


def header_logo_path():
    img = BeautifulSoup(HEADER.read_text(), "html.parser").select_one("#site-header .logo img")
    assert img is not None, "The header lost its logo image"
    assert img.get("alt"), "The logo needs alt text for screen readers"
    src = img["src"]
    return Path(src.split("'")[1].lstrip("/"))


def test_header_uses_existing_vector_logo():
    # The old 384x230 PNG blurred when scaled on Retina displays.
    path = header_logo_path()
    assert path.suffix == ".svg"
    assert path.is_file(), f"{path} is referenced by the header but missing"


def test_logo_svg_scales_and_is_labelled():
    root = ET.parse(header_logo_path()).getroot()
    # Without a viewBox the browser cannot scale the drawing to the CSS height.
    assert len(root.get("viewBox", "").split()) == 4
    assert root.get("role") == "img"
    assert root.findtext(f"{SVG_NS}title") == "Smart Driving Cars"
