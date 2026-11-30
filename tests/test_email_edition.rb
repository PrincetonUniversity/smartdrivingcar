require "minitest/autorun"
require_relative "../_plugins/email_edition"

class EmailEditionTest < Minitest::Test
  def render(source, archived: false, contents: "")
    classes = archived ? "email-newsletter newsletter-archive-edition" : "email-newsletter"
    input = contents + %(<div class="#{classes}"><div>) + source + "</div></div>"
    output = Object.new.extend(EmailEdition).render_email_edition(input)
    page = Nokogiri::HTML5.fragment(output)
    body = page.at_css(".email-newsletter").dup
    body.css(".email-original-header > summary").remove
    original = Nokogiri::HTML5.fragment(source)
    assert_equal original.text.gsub(/[[:space:]]+/, ""), body.text.gsub(/[[:space:]]+/, "")
    assert_equal original.css("a").map { |link| link["href"] }, body.css("a").map { |link| link["href"] }
    page
  end

  def test_article_titles_and_unique_contents_links
    page = render(<<~HTML)
      <h3 class="newsletter-article-title"><em>News &amp; analysis</em></h3>
      <p><span class="newsletter-image-alt">Source</span><a href="https://example.org/"><b>New service runs on weekdays.<br></b></a>Excerpt starts here.</p>
      <p><span class="newsletter-image-alt">Source</span><b>New service runs on weekdays</b>.<br>Another excerpt.</p>
      <p><a href="https://example.org/">Read more</a></p>
    HTML
    headings = page.css("h2.newsletter-article-title")
    assert_equal 3, headings.length
    assert_equal "News & analysis", headings.first.at_css("em").text
    assert_equal "https://example.org/", headings[1].at_css("a")["href"]
    assert_equal "Excerpt starts here.", headings[1].next_element.text
    assert_equal "Another excerpt.", headings[2].next_element.text
    links = page.css(".email-edition-contents a")
    assert_equal headings.map { |heading| "#" + heading["id"] }, links.map { |link| link["href"] }
    assert_equal "article-source-new-service-runs-on-weekdays-2", headings.last["id"]
  end

  def test_only_original_email_boilerplate_is_collapsed
    page = render(<<~HTML)
      <p><b><span class="newsletter-image-alt">SmartDrivingCars.com</span></b></p>
      <p class="newsletter-intro"><a href="https://example.org/">Thursday, October 22, 2026</a></p>
      <p class="newsletter-intro">14.17-M&amp;E-11.8.26</p>
      <p class="newsletter-intro">A quick note from the editor.</p>
    HTML
    header = page.at_css(".email-original-header")
    assert_nil header["open"]
    assert_equal 3, header.css("p").length
    assert_equal "A quick note from the editor.", header.next_element.text
    assert_nil page.at_css(".email-edition-contents")
  end

  def test_commentary_is_separated_only_when_supported_by_the_email_markup
    page = render(<<~HTML)
      <p>A quoted excerpt. <b><a href="https://example.org/">Read more</a><i><span class="newsletter-accent">Hmmmm…</span></i></b><i> An editor's thought.</i></p>
      <p><i><span class="newsletter-accent">A follow-up.</span></i></p>
      <p>A section with <span class="newsletter-accent">some red emphasis</span> in the text.</p>
      <p>***********************</p>
    HTML
    assert_equal ["Hmmmm… An editor's thought.", "A follow-up."], page.css(".email-editor-note").map(&:text)
    assert_equal "A quoted excerpt. Read more", page.at_css(".email-editor-note").previous_element.text
    assert_equal "true", page.at_css(".email-divider")["aria-hidden"]
  end

  def test_headline_and_excerpt_inside_the_same_link_keep_their_original_markup
    page = render('<p><a href="https://example.org/"><b>A headline inside a link<br>The link continues.</b></a></p>')
    assert_nil page.at_css("h2")
    assert_equal 1, page.css("a").length
  end

  def test_podcast_headings_keep_raw_links_out_of_the_contents_label
    page = render(<<~HTML)
      <p><b>SmartDrivingCars <a href="https://example.org/video">https://example.org/video</a></b><b>ZoomCast 420 / PodCasts 420: Waymo &amp; Toyota</b></p>
      <p><a href="https://example.org/shows"><b>SmartDrivingCars ZoomCasts</b></a></p>
      <h3 class="newsletter-article-title">Another article</h3>
    HTML
    assert_equal ["SmartDrivingCars ZoomCast 420 / PodCasts 420: Waymo & Toyota", "Another article"],
      page.css(".email-edition-contents a").map(&:text)
    assert_equal "https://example.org/video", page.at_css("h2 .email-bare-link")["href"]
  end

  def test_heading_trims_whitespace_before_title_and_after_source_label
    page = render(<<~HTML)
      <h3 class="newsletter-article-title"><b>&nbsp;<span class="newsletter-image-alt">Electrek</span>&nbsp;</b><a href="https://example.org/"><em>&nbsp; Tesla FSD v15</em></a></h3>
      <h3 class="newsletter-article-title"><a href="https://example.org/"><b>&nbsp; Another&nbsp;article</b></a></h3>
    HTML
    first, second = page.css("h2")
    assert_equal "ElectrekTesla FSD v15", first.text
    assert_equal "Tesla FSD v15", first.at_css("a em").text
    assert_equal "Another\u00a0article", second.text
  end

  def test_related_zoomcasts_share_one_group_without_absorbing_other_content
    page = render(<<~HTML)
      <p><b>SmartDrivingCars ZoomCast 422 / PodCasts 422: with guest Michael Sena</b></p>
      <p>F. Fishkin, Nov. 24, "An episode about mobility."</p>
      <p><a href="https://example.org/chapters">0:00</a> Intro</p>
      <p><b>SmartDrivingCars ZoomCast 421 / PodCasts 421: with guest Eliot Daley</b></p>
      <div>F. Fishkin, Nov. 24, "A second episode."</div>
      <div><span><a href="https://example.org/last-chapter">1:35</a></span> Interview <br> Q&amp;A</div>
      <br>
      <p><a href="https://www.youtube.com/playlist?list=example">SmartDrivingCars ZoomCasts</a></p>
      <p><a href="https://example.org/event">Book Now</a></p>
      <h3 class="newsletter-article-title">An unrelated article</h3>
      <p>The editor mentioned SmartDrivingCars ZoomCast 421 in this unrelated article.</p>
    HTML
    group = page.at_css(".email-podcast-group")
    refute_nil group
    assert_equal 2, group.css("h2").length
    assert_match(/An episode about mobility/, group.text)
    assert_match(/A second episode/, group.text)
    assert_equal ["0:00", "1:35", "SmartDrivingCars ZoomCasts", "Book Now"], group.css("a").map(&:text)
    assert_match(/1:35 Interview.*Q&A/m, group.text)
    assert_equal "An unrelated article", group.xpath("following-sibling::*[normalize-space() != ''][1]").first.text
    assert_equal 1, page.css(".email-podcast-group").length
  end

  def test_automated_trucks_zoomcast_contains_the_episode_summary_and_chapters
    path = File.expand_path("../_newsletters/14.8-AutomatedTrucks-4.17.26/index.md", __dir__)
    source = File.read(path).split("---", 3).last
    page = Nokogiri::HTML5.fragment(Object.new.extend(EmailEdition).render_email_edition(source))
    group = page.at_css(".email-podcast-group")
    assert_includes group.text, "In this edition, Aurora"
    assert_equal 11, group.css("ul li").length
    assert_equal ["SmartDrivingCars ZoomCasts", "Book Now"], group.css("a").map { |link|
      link.text.gsub(/[[:space:]]+/, " ").strip
    }.last(2)
    assert_match(/2026\s+Automated transportation Symposium/, group.next_element.text)
  end

  def test_an_unrelated_list_and_booking_link_stay_outside_the_podcast_group
    page = render(<<~HTML)
      <p><b>SmartDrivingCars ZoomCast 411 / Podcasts 411</b></p>
      <p>F. Fishkin, April 17, "Listen to this episode."</p>
      <p>Upcoming events and workshops.</p>
      <ul><li><a href="https://example.org/event">Upcoming conference</a></li></ul>
      <p><a href="https://example.org/event">Book Now</a></p>
    HTML
    group = page.at_css(".email-podcast-group")
    assert_nil group.at_css("ul")
    assert_equal "Upcoming events and workshops.", group.next_element.text
    refute_includes group.text, "Book Now"
  end

  def test_only_the_current_episodes_chapters_are_grouped_from_a_combined_list
    page = render(<<~HTML)
      <p><b>SmartDrivingCars ZoomCast 406</b></p>
      <p>A recap of the current episode.</p>
      <ul>
        <li><a href="https://example.org/current">0:00</a> Intro</li>
        <li><a href="https://example.org/current?t=45">0:45</a> Current discussion</li>
        <li><a href="https://example.org/older">0:00</a> Previous episode</li>
      </ul>
      <p><a href="https://example.org/archive">SmartDrivingCars ZoomCasts</a></p>
    HTML
    group = page.at_css(".email-podcast-group")
    assert_includes group.text, "A recap of the current episode."
    assert_equal 2, group.css("ul li").length
    outside = group.next_element
    assert_equal ["0:00 Previous episode"], outside.css("li").map(&:text)
    assert_equal "SmartDrivingCars ZoomCasts", outside.next_element.text
  end

  def test_splitting_numbered_chapters_preserves_the_remaining_list_numbering
    page = render(<<~HTML)
      <p><b>SmartDrivingCars ZoomCast 406</b></p>
      <ol start="4">
        <li>0:00 Intro</li>
        <li value="8">0:45 Current discussion</li>
        <li>0:00 Previous episode</li>
      </ol>
    HTML
    group = page.at_css(".email-podcast-group")
    assert_equal "4", group.at_css("ol")["start"]
    assert_equal "9", group.next_element["start"]
  end

  def test_archive_uses_shared_contents_and_preserves_legacy_anchors
    contents = '<nav class="newsletter-contents"><a href="#old">Old headline</a></nav>'
    page = render(<<~HTML, archived: true, contents: contents)
      <h3 id="old" class="newsletter-article-title">Old headline</h3>
      <h4 id="subheading">&nbsp;A source subheading</h4>
      <p class="newsletter-commentary">Author commentary.</p>
      <p><a href="https://example.org/">SmartDrivingCars ZoomCast Episode 256</a></p>
      <p>Fred Fishkin, Feb. 18, "A podcast episode."</p>
    HTML
    assert_nil page.at_css(".newsletter-contents")
    assert_equal "h2", page.at_css("#old").name
    assert_equal "h3", page.at_css("#subheading").name
    assert_equal ["#old", "#subheading", "#article-smartdrivingcars-zoomcast-episode-256"],
      page.css(".email-edition-contents a").map { |link| link["href"] }
    assert_equal "Author commentary.", page.at_css(".email-editor-note").text
    assert_match(/A podcast episode/, page.at_css(".email-podcast-group").text)
  end
end
