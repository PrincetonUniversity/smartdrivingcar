"""The header logo is an inline vector drawing whose car intro never disturbs the resting logo."""

import re
import xml.etree.ElementTree as ET
from pathlib import Path

HEADER = Path("_includes/header.html")
LOGO = Path("_includes/logo.svg")
LOGO_ASSET = Path("assets/img/smart-driving-cars.svg")
SITE_CSS = Path("assets/css/site.css")
SVG_NS = "{http://www.w3.org/2000/svg}"


def logo_root():
    return ET.parse(LOGO).getroot()


def test_header_inlines_the_vector_logo():
    # The old 384x230 PNG blurred on Retina screens, and an <img> cannot be animated from the page.
    header = HEADER.read_text()
    assert "{% include logo.svg %}" in header
    assert "<img" not in header.split('class="logo"')[1].split("</a>")[0]


def test_standalone_logo_file_renders_the_same_drawing():
    # External links to the SVG file must keep working, from the same single source.
    assert LOGO_ASSET.read_text().rstrip().endswith("{% include logo.svg %}")


def test_logo_svg_scales_and_is_labelled():
    root = logo_root()
    # Without a viewBox the browser cannot scale the drawing to the CSS height.
    assert len(root.get("viewBox", "").split()) == 4
    assert root.get("role") == "img"
    assert root.findtext(f"{SVG_NS}title") == "Smart Driving Cars"


def test_inline_logo_ids_cannot_collide_with_page_ids():
    # The logo is inlined into every page, so generic ids like "title" would clash with content.
    ids = [el.get("id") for el in logo_root().iter() if el.get("id")]
    assert ids and all(i.startswith("sdc-") for i in ids)
    assert len(ids) == len(set(ids))


def test_intro_effects_are_hidden_at_rest():
    # Smoke and skid marks must not show when the intro is skipped or the SVG file is opened alone.
    effects = [
        el for el in logo_root().iter() if re.search(r"\bsdc-(puff|skid)\b", el.get("class", ""))
    ]
    assert len(effects) >= 4
    assert all(el.get("opacity") == "0" for el in effects)


def test_car_road_clip_exists():
    # Without the clip, the moving car's outline shows through the gaps in "CARS".
    root = logo_root()
    clip_ids = {el.get("id") for el in root.iter(f"{SVG_NS}clipPath")}
    used = {
        m.group(1)
        for el in root.iter()
        if (m := re.fullmatch(r"url\(#([\w-]+)\)", el.get("clip-path", "")))
    }
    assert used and used <= clip_ids


def test_intro_plays_once_and_respects_reduced_motion():
    header = HEADER.read_text()
    script_at = header.index("logo-intro")
    # The class must be set before the logo is parsed, or the car flashes at rest first.
    assert script_at < header.index("{% include logo.svg %}")
    assert "prefers-reduced-motion: reduce" in header
    assert "sessionStorage" in header
    css = SITE_CSS.read_text()
    animated = re.findall(r"^([^{\n]*)\{[^}]*animation:sdc-(?:drive|pitch|skid|puff)\b", css, re.M)
    assert animated and all(sel.lstrip().startswith(".logo-intro") for sel in animated)
    assert re.search(r"prefers-reduced-motion:\s*reduce\)\{\.logo-intro[^}]*animation:none", css)


def test_bigger_logo_keeps_the_header_height():
    # Content below the sticky header must not move down: logo plus padding stays at 102px,
    # the 70px logo plus 16px padding it replaced.
    css = SITE_CSS.read_text()
    logo = re.search(r"#site-header \.logo \.sdc-logo\{height:(\d+)px", css)
    pad = re.search(r"\.header-bar\{[^}]*padding:(\d+)px 0", css)
    assert logo and pad
    assert int(logo.group(1)) + 2 * int(pad.group(1)) == 70 + 2 * 16


def test_compact_header_is_scroll_driven_and_gated():
    # Shrinking via a class toggle would change the header's height in the page flow and make
    # content jump. The compact header must use a negative sticky top inside a feature check,
    # so browsers without scroll-driven animations keep the full, uncropped header.
    css = SITE_CSS.read_text()
    block = css.split("@supports (animation-timeline: scroll())", 1)[1]
    offset = int(re.search(r"header#site-header\{top:-(\d+)px\}", block).group(1))
    assert f"animation-range:0px {offset}px" in block
    assert not re.search(
        r"\{[^}]*\btop:-", css.split("@supports (animation-timeline: scroll())", 1)[0]
    )


def test_logo_click_rearms_the_intro_for_the_page_it_opens():
    # Clicking the logo should replay the car on the home page it opens. The intro gate skips
    # it once the session key is set, so a plain click must clear that same key. Modified clicks
    # open another tab and must leave this tab alone. A browser walk-through of this flow ran
    # once by hand; CI has no browser.
    header = HEADER.read_text()
    gate_key = re.search(r"sessionStorage\.setItem\('([\w-]+)'", header).group(1)
    handler = header.split("querySelector('#site-header .logo')", 1)[1].split("});", 1)[0]
    assert "addEventListener('click'" in handler
    assert f"sessionStorage.removeItem('{gate_key}')" in handler
    for modifier in ("metaKey", "ctrlKey", "shiftKey", "altKey", "e.button !== 0"):
        assert modifier in handler


def test_wide_navigation_stays_anchored_above_the_header_edge():
    # The old translation moved desktop links 20px below a bottom-aligned logo on scroll.
    css = SITE_CSS.read_text()
    desktop = css.split("@media (min-width:901px)", 1)[1]
    assert re.search(r"\.header-bar\s*\{\s*align-items:\s*flex-end", desktop)
    assert "padding: 18px 0 8px;" in desktop
    assert "text-underline-offset: .42em;" in css
    assert not re.search(r"\.primary-nav\s*\{[^}]*animation:\s*sdc-header-nav", css)
    assert "#site-header .nav-toggle{animation-name:sdc-header-nav}" in css


def test_podcasts_hover_controls_the_whole_submenu():
    # CSS hover alone left the list hidden and the disclosure announced as collapsed.
    header = HEADER.read_text()
    assert "group.addEventListener('pointerenter'" in header
    assert "group.addEventListener('pointerleave'" in header
    assert "e.pointerType === 'mouse'" in header
    assert "submenu.hidden = !open" in header
    assert "subToggle.setAttribute('aria-expanded', String(open))" in header
