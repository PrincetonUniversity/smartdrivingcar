"""Homepage players and destinations must remain available without a rotating slide."""

import xml.etree.ElementTree as ET
from pathlib import Path

from bs4 import BeautifulSoup

HOME = BeautifulSoup(Path("index.md").read_text(), "html.parser")


def test_homepage_keeps_both_live_feeds_on_labelled_signs():
    # A single episode URL would freeze the homepage when a new episode is published.
    players = HOME.select("#media iframe")
    assert len(players) == 2
    audio, video = players
    assert "open.spotify.com/embed/show/673vWwoAqCaXOaelF8QwYr" in audio["src"]
    assert "youtube.com/embed/videoseries?list=PLFwuZ9jMeu5uwfTZP00zHjP7eSpG34Hsm" in video["src"]
    for player, medium in zip(players, ("audio", "video"), strict=True):
        assert medium in player["title"].lower()
        # Readers who block embedded media still need a route to the player.
        assert player.parent.select_one("h2 a[href]")


def test_map_destinations_follow_the_players_without_a_slider():
    # The archive link also needs to work under the preview site's base path.
    assert not HOME.select("#hero-slider, .slider-controls")
    destinations = HOME.select("#media + .road-map h2 a")
    assert [link["href"] for link in destinations] == [
        "https://summit.princeton.edu",
        "{{ '/newsletter/' | relative_url }}",
    ]


def test_desktop_signs_and_road_crop_together_until_the_signs_no_longer_fit():
    # Scaling the picture, post heights or margins independently moves signs into the road.
    for sheet, span in (("home", 1120), ("email-edition", 1080)):
        css = Path(f"assets/css/{sheet}.css").read_text()
        desktop, mobile = css.split(f"@container (width < {span}px)", 1)
        assert "container-type: inline-size;" in desktop
        assert f"padding-inline: calc((100% - {span}px) / 2);" in desktop
        background = next(line for line in desktop.splitlines() if "road.svg" in line)
        assert "center" in background and "/ 1920px " in background
        for rule in desktop.split("}"):
            if any(name in rule for name in (".road-sign", ".audio-sign", ".video-sign")):
                assert "vw" not in rule
        assert "background: none;" in mobile


def test_stacked_players_share_a_plain_background_without_posts():
    # A separate 370px override shrank the audio sign by 34px on a 1px viewport change.
    css = Path("assets/css/home.css").read_text()
    phone = css.split("@container (width < 1120px)", 1)[1]
    assert "background: none" in phone and "road.svg" not in phone
    assert ".road-sign {" in phone and "width: 100%" in phone
    assert ".road-sign::before, .road-sign::after { content: none; }" in phone
    assert "max-width: 370px" not in css


def test_assistant_prompt_needs_neither_an_image_nor_a_specific_device():
    # Keep the spoken request available when graphics or scripts are disabled.
    callout = HOME.select_one("#assistant")
    assert callout and not callout.find("img")
    assert " ".join(callout.p.stripped_strings) == (
        'Say, "Play the SmartDrivingCars podcast!" to your favorite assistant.'
    )
    assert callout.select_one('svg[aria-hidden="true"]')


def test_assistant_animation_is_independent_of_the_replayable_logo():
    # Replaying the logo or returning in a new session must not replay the shapes.
    script = HOME.find("script").get_text()
    assert "IntersectionObserver" in script
    assert "localStorage.getItem" in script and "localStorage.setItem" in script
    assert "prefers-reduced-motion: reduce" in script
    assert "sdc-logo-intro" not in script


def test_footer_uses_the_site_build_year():
    # A literal copyright year went stale across every page in the new year.
    footer = Path("_includes/footer.html").read_text()
    assert "Copyright &copy; {{ site.time | date: '%Y' }}" in footer


def test_books_are_reachable_sitewide_and_keep_the_supplied_editions():
    # Link to the supplied product IDs without copying tracking parameters or search URLs.
    header = BeautifulSoup(Path("_includes/header.html").read_text(), "html.parser")
    assert header.select_one("nav a[href$='#books']")["href"] == "{{ '/' | relative_url }}#books"
    assert HOME.select_one("#books h2#books-title").get_text(strip=True) == "Books"
    links = HOME.select("#books a")
    assert [link["href"] for link in links] == [
        "https://www.amazon.com/dp/B0CT8HZL4K",
        "https://www.amazon.com/dp/9819826802",
    ]
    assert "2024" in links[0].get_text()
    assert "Coming in 2027" in links[1].get_text()


def test_road_edges_converge_at_the_same_horizon():
    # Independent curves used to pinch one lane and flare the other around bends.
    scene = ET.parse("assets/img/road.svg")
    road = scene.find(".//*[@id='asphalt']")
    assert road is not None
    points = road.attrib["d"].translate(str.maketrans("MCLZ", "    ")).split()
    coords = [tuple(map(float, point.split(","))) for point in points]
    half = len(coords) // 2
    left, right = coords[:half], coords[half:][::-1]
    assert left[0] == right[0]
    horizon = left[0][1]
    scale = (right[-1][0] - left[-1][0]) / (left[-1][1] - horizon)
    for (x1, y1), (x2, y2) in zip(left, right, strict=True):
        assert y1 == y2
        assert abs((x2 - x1) - scale * (y1 - horizon)) < 0.1
