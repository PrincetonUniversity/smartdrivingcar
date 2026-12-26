"""Primary menu styling: black labels, one orange underline, and a usable narrow-screen panel."""

import re
from pathlib import Path

import pytest

SITE_CSS = Path("assets/css/site.css")
STYLESHEETS = sorted(Path("assets/css").glob("*.css"))


def css():
    return SITE_CSS.read_text()


def rules(source, selector_pattern):
    """Bodies of every rule whose selector list matches the pattern."""
    return [
        body
        for sel, body in re.findall(r"([^{}]+)\{([^{}]*)\}", source)
        if re.search(selector_pattern, sel)
    ]


def narrow_block(source):
    start = source.index("@media (max-width:900px){\n\t.primary-nav{")
    depth = 0
    for i in range(start, len(source)):
        depth += source[i] == "{"
        depth -= source[i] == "}"
        if depth == 0 and source[i] == "}":
            return source[start : i + 1]
    raise AssertionError("Unclosed narrow-screen menu block")


@pytest.mark.parametrize("sheet", STYLESHEETS, ids=lambda p: p.name)
def test_stylesheet_braces_balance(sheet):
    # A stray "}" closes an enclosing block early; browsers then drop the following rule.
    # That happened once and silently brought back bullets on the newsletter issue list.
    source = re.sub(r"/\*.*?\*/", "", sheet.read_text(), flags=re.S)
    depth = 0
    for ch in source:
        depth += ch == "{"
        depth -= ch == "}"
        assert depth >= 0, f"Unmatched closing brace in {sheet}"
    assert depth == 0, f"Unclosed block in {sheet}"


def test_menu_labels_are_black():
    assert any("color:#000" in body for body in rules(css(), r"^\s*\.primary-nav a$"))


def test_orange_underline_marks_hover_and_current_page_but_not_podcasts():
    # The open dropdown draws an orange rule right under Podcasts; underlining the toggle too
    # showed two orange lines.
    underlined = [
        sel.strip()
        for sel, body in re.findall(r"([^{}]+)\{([^{}]*)\}", css())
        if "text-decoration: underline" in body and ".primary-nav" in sel
    ]
    assert underlined, "The menu lost its hover/current underline"
    selectors = [s.strip() for group in underlined for s in group.split(",")]
    assert ".primary-nav a[aria-current]" in selectors
    hover = [s for s in selectors if s.endswith(":hover")]
    assert hover and all(":not(.submenu-toggle)" in s for s in hover)
    drawn = [b for b in rules(css(), r"a\[aria-current\]") if "text-decoration: underline" in b]
    assert drawn and all("text-decoration-color: var(--route-orange)" in b for b in drawn)


def test_podcasts_toggle_keeps_a_keyboard_focus_ring():
    # Without an underline, the outline is the only focus cue on the toggle.
    assert any("outline:" in b for b in rules(css(), r"\.primary-nav a:focus-visible$"))


def test_narrow_menu_is_a_panel_with_inline_podcast_links():
    block = narrow_block(css())
    # Absolute positioning made Video and Audio float over Books and Papers.
    assert re.search(r"\.primary-nav li ul\.sub\{[^}]*position:static", block)
    # The column inherited the desktop row's centring; links must start at the left edge.
    assert re.search(r"\.primary-nav > ul\{[^}]*display:block", block)
    # A long menu on a short phone must scroll inside the panel, not off the page.
    assert re.search(r"\.primary-nav\{[^}]*overflow-y:auto", block)
