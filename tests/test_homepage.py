"""Homepage players and destinations must remain available without a rotating slide."""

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


def test_phone_layout_keeps_players_aligned_without_posts():
    # A separate 370px override shrank the audio sign by 34px on a 1px viewport change.
    css = Path("assets/css/home.css").read_text()
    phone = css.split("@media (max-width: 600px)", 1)[1]
    assert ".road-sign {" in phone and "width: 100%" in phone
    assert ".road-sign::before, .road-sign::after { content: none; }" in phone
    assert "max-width: 370px" not in css
