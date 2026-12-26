"""Citations stay visible, subtle, consistent, and credit the right authors."""

import re
from pathlib import Path

import yaml
from bs4 import BeautifulSoup

ARCHIVE_LAYOUT = Path("_layouts/newsletter-archive.html")
CITATION_INCLUDE = Path("_includes/newsletter-citation.html")
README = Path("README.md")
CITATION_CFF = Path("CITATION.cff")
BOTH_AUTHORS = "author       = {Kornhauser, Alain and Bino, Michael},"
NEWSLETTER_AUTHOR = "author       = {Kornhauser, Alain},"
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


def test_rendered_bibtex_is_balanced_and_credits_only_the_newsletter_author():
    # Liquid treats "{{" as output, so careless escaping drops or doubles braces.
    # The site cites the newsletter's content, which Prof. Kornhauser writes.
    details = render_citation("2031").select_one("details.archive-citation")
    bibtex = details.select_one("pre code").get_text()
    assert bibtex.count("{") == bibtex.count("}")
    assert NEWSLETTER_AUTHOR in bibtex
    assert "Bino" not in details.get_text()
    assert "title        = {{SmartDrivingCars} Newsletter}," in bibtex
    assert "year         = {2031}," in bibtex
    assert NEWSLETTER_URL in bibtex


def readme_bibtex(key_pattern):
    match = re.search(
        r"```bibtex\n(@misc\{" + key_pattern + r",.*?\n\})\n```", README.read_text(), re.S
    )
    assert match, f"README is missing the {key_pattern} BibTeX entry"
    return match.group(1)


def test_readme_site_citation_credits_both_and_matches_site_fields():
    # The repository citation covers the whole site, so it names both authors;
    # every other field must match the archive note so the two cannot drift.
    assert "## Citing the SmartDrivingCars Newsletter" in README.read_text()
    entry = readme_bibtex("smartdrivingcars")
    assert BOTH_AUTHORS in entry
    year = re.search(r"year\s+= \{(\d{4})\}", entry).group(1)
    site_entry = render_citation(year).select_one("pre code").get_text()
    assert entry.replace(BOTH_AUTHORS, NEWSLETTER_AUTHOR) == site_entry


def test_single_issue_citations_credit_only_the_newsletter_author():
    # Prof. Kornhauser writes each issue; Michael Bino is credited only for
    # the site as a whole, so issue citations must not list both authors.
    entry = readme_bibtex(r"smartdrivingcars-[^,]+")
    assert NEWSLETTER_AUTHOR in entry
    assert "Bino" not in entry


def test_citation_cff_credits_both_authors_for_the_site():
    # GitHub builds "Cite this repository" from this file; a missing or
    # malformed field silently drops the button or an author.
    cff = yaml.safe_load(CITATION_CFF.read_text())
    assert cff["cff-version"] == "1.2.0"
    assert cff["title"] == "SmartDrivingCars Newsletter"
    assert [(a["given-names"], a["family-names"]) for a in cff["authors"]] == [
        ("Alain", "Kornhauser"),
        ("Michael", "Bino"),
    ]
    assert all(a["affiliation"] == "Princeton University" for a in cff["authors"])
    assert cff["url"] == NEWSLETTER_URL
