"""Archive navigation survives cosmetic filters without duplicate controls."""

import sys
from pathlib import Path

import pytest
from bs4 import BeautifulSoup

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "scripts"))

ARCHIVE_LAYOUT = Path("_layouts/newsletter-archive.html")


def template_dom(path):
    source = path.read_text()
    include = "{% include archive-links.html %}"
    if include in source:
        source = source.replace(include, Path("_includes/archive-links.html").read_text())
    return BeautifulSoup(source, "html.parser")


def test_cosmetic_newsletter_filter_does_not_hide_archive_navigation():
    soup = template_dom(ARCHIVE_LAYOUT)
    # EasyList's newsletter annoyance filter targets these signup-widget selectors.
    # https://github.com/easylist/easylist/blob/master/fanboy-addon/fanboy_newsletter_general_hide.txt
    for hidden in soup.select(".newsletter-sidebar, #newsletter-sidebar"):
        hidden.decompose()
    nav = soup.find("nav", attrs={"aria-label": "Newsletter archive navigation"})
    assert nav is not None, "Archive browsing was mistaken for a newsletter signup widget"
    links = nav.select("a[href]")
    assert links, "Archive links must be ordinary HTML anchors"
    assert all("/newsletter/" in link["href"] for link in links)


def test_archive_navigation_has_no_duplicate_browse_disclosure():
    soup = template_dom(ARCHIVE_LAYOUT)
    assert not soup.select(".archive-browser"), "The disclosure duplicates the sidebar"
    assert soup.select_one(".archive-sidebar nav a[href]")


def test_archive_index_and_subpages_share_the_layout_with_native_issue_links():
    for path in (
        Path("newsletter/index.html"),
        Path("newsletter/2023/index.md"),
        Path("newsletter/2023/12/index.md"),
    ):
        assert "layout: newsletter-archive" in path.read_text()

    page = template_dom(ARCHIVE_LAYOUT)
    archive = page.select_one(".email-edition.archive-index")
    assert archive["aria-labelledby"] == archive.h1["id"]
    issues = archive.select_one(".archive-sidebar").find_next_sibling("section")
    row = issues.select_one(".archive-issue-list li a[href]")
    assert "issue.permalink | default: issue.url | relative_url" in row["href"]
    assert row.select_one(".archive-issue-title")
    assert row.select_one("time[datetime]")
    assert archive.select_one(".archive-subscription[href]")["href"] == (
        "https://kornhauser.princeton.edu/newsletter"
    )
    assert len(archive.select('nav[aria-label="Archive breadcrumbs"] a[href]')) == 2


def built_archive():
    links = '<h2>Browse by Year</h2><ul><li><a href="/newsletter/2026/">2026</a></li></ul>'
    return (
        '<link rel="stylesheet" href="/assets/css/email-edition.css">'
        '<body class="email-edition-page"><article class="email-edition archive-index">'
        '<h1 id="archive-title">2026 Newsletters</h1><div class="archive-layout">'
        '<section class="archive-issues">'
        '<ul class="archive-issue-list"><li>An issue</li></ul></section>'
        '<aside class="archive-sidebar"><nav aria-label="Newsletter archive navigation">'
        + links
        + "</nav></aside></div></article></body>"
    )


def test_compiled_archive_guard_validates_sidebar_navigation(tmp_path):
    from check_site import check_archive_navigation

    page = tmp_path / "newsletter" / "index.html"
    page.parent.mkdir()
    page.write_text(built_archive())
    assert check_archive_navigation(tmp_path) == 1


@pytest.mark.parametrize(
    "defect",
    [
        "missing_navigation",
        "signup_selector",
        "invalid_destination",
        "duplicate_disclosure",
        "missing_shared_style",
        "duplicate_primary_heading",
    ],
)
def test_compiled_archive_guard_rejects_lost_or_misclassified_navigation(tmp_path, defect):
    from check_site import check_archive_navigation

    page = tmp_path / "newsletter" / "index.html"
    page.parent.mkdir()
    soup = BeautifulSoup(built_archive(), "html.parser")
    if defect == "missing_navigation":
        soup.aside.nav.decompose()
    elif defect == "signup_selector":
        soup.aside.nav["class"] = "newsletter-sidebar"
    elif defect == "invalid_destination":
        soup.aside.nav.a["href"] = "https://example.org/"
    elif defect == "duplicate_disclosure":
        soup.section.append(soup.new_tag("details", attrs={"class": "archive-browser"}))
    elif defect == "missing_shared_style":
        soup.link.decompose()
    else:
        soup.section.insert(0, soup.new_tag("h1"))
    page.write_text(str(soup))
    with pytest.raises(ValueError, match="[Aa]rchive"):
        check_archive_navigation(tmp_path)


def test_road_signs_keep_native_newsletter_titles_and_controls():
    # Readers must be able to navigate and read titles when the illustration is hidden.
    archive = template_dom(ARCHIVE_LAYOUT)
    issue = template_dom(Path("_layouts/newsletter.html"))
    assert archive.select_one(".road-sign h1#archive-title")
    assert archive.select_one(".road-sign .archive-subscription[href]")
    assert issue.select_one(".road-sign h1#issue-title")
    assert issue.select_one(".road-sign time[datetime]")
    assert "/newsletter/" in issue.select_one(".road-sign a[href]")["href"]
    assert issue.select_one(".issue-body .newsletter-main")
