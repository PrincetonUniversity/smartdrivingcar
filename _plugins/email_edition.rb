require "liquid"
require "nokogiri"
require "set"

module EmailEdition
  ARTICLE = "newsletter-article-title"
  SOURCE = ".newsletter-image-alt"
  ACCENT = "newsletter-accent"
  DATE_LINE = /\A(?:Monday|Tuesday|Wednesday|Thursday|Friday|Saturday|Sunday),? \w+ \d{1,2}, \d{4}\z/i
  ISSUE_LINE = /\A\d+\.\d+[-_]\S+\z/
  EDITION_LINE = /\A\d+\s*[a-z]{1,2} edition of the \d+\s*[a-z]{1,2} year of SmartDrivingCars eLetter\z/i
  COMMENT_START = /\Ahm{3,}(?:[.…]|\s|\z)/i

  def render_email_edition(html)
    fragment = Nokogiri::HTML5.fragment(html)
    edition = fragment.at_css(".email-newsletter")
    return html unless edition

    edition.add_class("email-edition-body")
    blocks = edition.css("p, h1, h2, h3, h4, h5, h6").select do |block|
      block.ancestors.take_while { |ancestor| ancestor != edition }.all? { |ancestor| ancestor.name == "div" }
    end
    collapse_header(blocks)
    ids = Set.new(fragment.css("[id]").map { |node| node["id"] })
    headings = blocks.filter_map { |block| article_heading(block) }
    entries = headings.filter_map do |heading|
      label = contents_label(heading)
      next if label.empty?

      heading.add_class(ARTICLE)
      heading["id"] ||= article_id(label, ids)
      heading["tabindex"] = "-1"
      [heading["id"], label]
    end
    add_contents(edition, entries) if entries.length >= 2
    fragment.to_html
  end

  private

  def normalized_text(text)
    text.gsub(/[[:space:]]+/, " ").strip
  end

  def element(context, name, klass = nil, text = nil)
    node = Nokogiri::XML::Node.new(name, context.document)
    node["class"] = klass if klass
    node.content = text if text
    node
  end

  def collapse_header(blocks)
    first = blocks.first
    return unless first

    header = blocks.take_while do |block|
      text = normalized_text(block.text)
      block.parent == first.parent && block.name == "p" &&
        ((text == "SmartDrivingCars.com" && block.at_css(SOURCE)) ||
          (block.classes.include?("newsletter-intro") &&
            [DATE_LINE, ISSUE_LINE, EDITION_LINE].any? { |pattern| pattern.match?(text) }))
    end
    return if header.empty?

    details = element(first, "details", "email-original-header")
    details.add_child(element(first, "summary", nil, "Original email header"))
    first.add_previous_sibling(details)
    header.each { |block| details.add_child(block.unlink) }
    blocks.shift(header.length)
  end

  def article_heading(block)
    if block.name == "p"
      return if block.classes.include?("newsletter-intro")

      return format_paragraph(block)
    end
    return unless block.classes.include?(ARTICLE) || %w[h1 h2].include?(block.name)

    block.name = "h2"
    block
  end

  def format_paragraph(paragraph)
    if normalized_text(paragraph.text).match?(/\A\*{5,}\z/)
      paragraph.add_class("email-divider")
      paragraph["aria-hidden"] = "true"
      return
    end

    heading = nil
    line_break = paragraph.at_css("br")
    if line_break
      lead, rest = split_paragraph(paragraph, line_break, keep_boundary: false)
      links_preserved = lead && lead.css("a").length + (rest&.css("a")&.length || 0) == paragraph.css("a").length
      if links_preserved && headline?(lead, embedded: true)
        heading = lead
        paragraph.add_previous_sibling(heading)
        if rest && !normalized_text(rest.text).empty?
          paragraph.replace(rest)
          paragraph = rest
        else
          paragraph.remove
          paragraph = nil
        end
      end
    elsif headline?(paragraph, embedded: false)
      heading = paragraph
      paragraph = nil
    end
    heading.name = "h2" if heading
    format_commentary(paragraph) if paragraph
    heading
  end

  def headline?(paragraph, embedded:)
    copy = paragraph.dup
    source = copy.css(SOURCE)
    has_source = source.any?
    source.remove
    bare_links = copy.css("a").select { |link| bare_link?(link) }
    bare_links.each(&:remove)
    text = normalized_text(copy.text)
    return false if text.empty? || text.length > 240 || text.match?(/\Aread more\b/i)
    return true if !embedded && text.match?(/\ASmartDrivingCars\b.*\bZoomCast\s*\d+\s*\//i)
    return false if text == "SmartDrivingCars ZoomCasts"

    links = copy.css("a")
    has_bold = !!copy.at_css("b, strong")
    if links.length == 1 && normalized_text(links.first.text) == text
      # Short links such as event controls need an explicit source to qualify.
      return has_source || (has_bold && text.length >= 20)
    end

    fully_emphasized = (embedded && has_source && links.empty?) ||
      (!embedded && bare_links.any? && links.any?)
    return false unless has_bold && fully_emphasized

    copy.css("b, strong").remove
    normalized_text(copy.text).match?(/\A[[:punct:]]*\z/)
  end

  def format_commentary(paragraph)
    marker = paragraph.css(".#{ACCENT}").find { |node| COMMENT_START.match?(normalized_text(node.text)) }
    if marker && !marker.ancestors("a").any?
      excerpt, note = split_paragraph(paragraph, marker, keep_boundary: true)
      if excerpt && !normalized_text(excerpt.text).empty?
        paragraph.add_previous_sibling(excerpt)
        paragraph.replace(note)
        paragraph = note
      end
    elsif !paragraph.xpath(".//text()").all? { |text|
      normalized_text(text.content).empty? || text.ancestors(".#{ACCENT}").any?
    }
      return
    end
    paragraph.add_class("email-editor-note") unless normalized_text(paragraph.text).empty?
  end

  # Copy the inline wrappers on both sides of the boundary, along with their
  # attributes, so links and emphasis survive a change in paragraph structure.
  def split_paragraph(paragraph, boundary, keep_boundary:)
    before = []
    after = keep_boundary ? [boundary] : []
    cursor = boundary
    until cursor == paragraph
      parent = cursor.parent
      siblings = parent.children.to_a
      index = siblings.index(cursor)
      before = copy_branch(parent, siblings.take(index) + before)
      after = copy_branch(parent, after + siblings.drop(index + 1))
      cursor = parent
    end
    [before.first, after.first]
  end

  def copy_branch(parent, children)
    return [] if children.empty?

    copy = parent.dup(2)
    children.each { |child| copy.add_child(child.dup) }
    [copy]
  end

  def contents_label(heading)
    heading.css("a").each do |link|
      link.add_class("email-bare-link") if bare_link?(link)
    end
    copy = heading.dup
    copy.css(".email-bare-link").remove
    copy.css(SOURCE).each { |source| source.add_next_sibling(element(source, "span", nil, " ")) }
    normalized_text(copy.text)
  end

  def bare_link?(link)
    normalized_text(link.text).match?(%r{\Ahttps?://\S+\z}i)
  end

  def article_id(label, ids)
    slug = label.downcase.gsub(/[^a-z0-9]+/, "-").slice(0, 72).gsub(/\A-|-\z/, "")
    base = slug.empty? ? "article-section" : "article-#{slug}"
    candidate = base
    suffix = 1
    until ids.add?(candidate)
      suffix += 1
      candidate = "#{base}-#{suffix}"
    end
    candidate
  end

  def add_contents(edition, entries)
    details = element(edition, "details", "email-edition-contents")
    summary = element(edition, "summary", nil, "In this issue")
    summary.add_child(element(edition, "span", "email-contents-count", "#{entries.length} entries"))
    details.add_child(summary)
    navigation = element(edition, "nav")
    navigation["aria-label"] = "In this issue"
    list = element(edition, "ol")
    entries.each do |id, label|
      item = element(edition, "li")
      link = element(edition, "a", nil, label)
      link["href"] = "##{id}"
      item.add_child(link)
      list.add_child(item)
    end
    navigation.add_child(list)
    details.add_child(navigation)
    edition.add_previous_sibling(details)
  end
end

Liquid::Template.register_filter(EmailEdition)
