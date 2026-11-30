require "minitest/autorun"
require_relative "../_plugins/email_edition"

class EmailEditionTest < Minitest::Test
  def render(source)
    input = '<div class="email-newsletter"><div>' + source + "</div></div>"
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
end
