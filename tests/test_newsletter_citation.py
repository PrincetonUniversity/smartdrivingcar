"""The newsletter citation stays visible, subtle, and in step with the README."""

import re
from pathlib import Path

from bs4 import BeautifulSoup

ARCHIVE_LAYOUT = Path("_layouts/newsletter-archive.html")
CITATION_INCLUDE = Path("_includes/newsletter-citation.html")
README = Path("README.md")
NEWSLETTER_URL = "https://smartdrivingcar.com/newsletter/"


def render_citation(year="2026"):
    """Apply the include's few Liquid constructs so the output can be checked."""
    source = CITATION_INCLUDE.read_text()
    source = re.sub(r"{% comment %}.*?{% endcomment %}", "", source, flags=re.S)
    source = re.sub(r"{% assign .*? %}\n?", "", source)
    source = source.replace("{{ brace_open }}", "{").replace("{{ brace_close }}", "}")
    source = source.replace("{{ citation_year }}", year)
    source = source.replace("{% raw %}", "").replace("{% endraw %}", "")
    assert not re.search(r"{%|{{ ", source), "Unhandled Liquid in the citation"
    return BeautifulSoup(source, "html.parser")


def test_archive_sidebar_offers_collapsed_citation_outside_navigation():
    # The archive guard requires every link inside the sidebar nav to stay on
    # /newsletter/, so the citation must sit beside the nav, not inside it.
    layout = ARCHIVE_LAYOUT.read_text()
    sidebar = layout[layout.index('<aside class="archive-sidebar">') : layout.index("</aside>")]
    assert "{% include newsletter-citation.html %}" in sidebar
    assert sidebar.index("</nav>") < sidebar.index("newsletter-citation.html")

    details = render_citation().select_one("details.archive-citation")
    assert details is not None and details.get("open") is None, "Keep the citation collapsed"
    assert details.summary.get_text(strip=True) == "Cite this newsletter"


def test_rendered_bibtex_is_balanced_and_names_both_authors():
    # Liquid treats "{{" as output, so careless escaping drops or doubles braces.
    bibtex = render_citation("2031").select_one("pre code").get_text()
    assert bibtex.count("{") == bibtex.count("}")
    assert "author       = {Kornhauser, Alain and Bino, Michael}," in bibtex
    assert "title        = {{SmartDrivingCars} Newsletter}," in bibtex
    assert "year         = {2031}," in bibtex
    assert NEWSLETTER_URL in bibtex


def test_readme_citation_matches_site_citation():
    readme = README.read_text()
    assert "## Citing the SmartDrivingCars Newsletter" in readme
    entry = re.search(r"```bibtex\n(@misc\{smartdrivingcars,.*?\n\})\n```", readme, re.S)
    assert entry, "README must carry the series BibTeX entry"
    year = re.search(r"year\s+= \{(\d{4})\}", entry.group(1)).group(1)
    site_entry = render_citation(year).select_one("pre code").get_text()
    assert entry.group(1) == site_entry


def test_single_issue_citations_credit_only_the_newsletter_author():
    # Prof. Kornhauser writes each issue; Michael Bino is credited only for
    # the site as a whole, so issue citations must not list both authors.
    readme = README.read_text()
    issue_entry = re.search(r"```bibtex\n(@misc\{smartdrivingcars-[^,]+,.*?\n\})\n```", readme, re.S)
    assert issue_entry, "README must carry a single-issue BibTeX example"
    assert "author       = {Kornhauser, Alain}," in issue_entry.group(1)
    assert "Bino" not in issue_entry.group(1)

    note = render_citation().select("details.archive-citation p")[-1].get_text()
    assert "Alain Kornhauser" in note and "Bino" not in note
