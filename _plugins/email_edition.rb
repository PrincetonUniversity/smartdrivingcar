require "liquid"
require "nokogiri"
require "set"

module EmailEdition
  ARTICLE = "newsletter-article-title"
  SOURCE_CLASS = "newsletter-image-alt"
  SOURCE = ".#{SOURCE_CLASS}"
  ACCENT = "newsletter-accent"
  DATE_LINE = /\A(?:Monday|Tuesday|Wednesday|Thursday|Friday|Saturday|Sunday),? \w+ \d{1,2}, \d{4}\z/i
  ISSUE_LINE = /\A\d+\.\d+[-_]\S+\z/
  EDITION_LINE = /\A\d+\s*[a-z]{1,2} edition of the \d+\s*[a-z]{1,2} year of SmartDrivingCars eLetter\z/i
  COMMENT_START = /\Ahm{3,}(?:[.…]|\s|\z)/i
  PODCAST_BRAND = /\ASmart\s*Driving\s*Cars\s*/i
  PODCAST_EPISODE = /#{PODCAST_BRAND}(?:zoom[ -]?cast|pod[ -]?cast)s?\s*(?:episode\s*)?#?\s*\d/i
  PODCAST_INDEX = /#{PODCAST_BRAND}zoom[ -]?casts\z/i
  PODCAST_DETAIL = /\A(?:F\.?\s+Fishkin\b|Fred Fishkin\b|Zoom[ -]?Cast\s+Episode\s+\d)/i
  TIMESTAMP = /\A\d{1,2}:\d{2}\b/
  PODCAST_BLOCK = /\A(?:p|h[2-6])\z/
  INLINE_CHAPTER = %w[a span br b strong em i u].freeze

  def render_email_edition(html)
    fragment = Nokogiri::HTML5.fragment(html)
    edition = fragment.at_css(".email-newsletter")
    return html unless edition

    archived = edition.classes.include?("newsletter-archive-edition")
    fragment.at_css("nav.newsletter-contents")&.remove if archived
    edition.add_class("email-edition-body")
    blocks = edition.css("p, h1, h2, h3, h4, h5, h6").select do |block|
      flow_block?(block, edition)
    end
    collapse_header(blocks) unless archived
    ids = Set.new(fragment.css("[id]").map { |node| node["id"] })
    headings = blocks.filter_map { |block| article_heading(block, archived: archived) }
    entries = headings.filter_map do |heading|
      trim_heading_start(heading)
      label = contents_label(heading)
      next if label.empty?

      heading.add_class(ARTICLE) if heading.name == "h2"
      heading["id"] ||= article_id(label, ids)
      heading["tabindex"] = "-1"
      [heading["id"], label]
    end
    group_podcasts(edition)
    add_contents(edition, entries) if entries.length >= 2
    fragment.to_html
  end

  private

  def normalized_text(text)
    text.gsub(/[[:space:]]+/, " ").strip
  end

  def flow_block?(block, edition)
    block.ancestors.take_while { |ancestor| ancestor != edition }.all? { |ancestor| ancestor.name == "div" }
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

  def article_heading(block, archived:)
    if block.name == "p"
      return if block.classes.include?("newsletter-intro")

      if archived
        block.add_class("email-editor-note") if block.classes.include?("newsletter-commentary")
        return unless podcast_episode?(block)
      end
      return format_paragraph(block)
    end
    if block.classes.include?(ARTICLE) || %w[h1 h2].include?(block.name)
      block.name = "h2"
      block
    elsif archived
      # Historical issues used H3 for the top article level.
      block.name = "h#{[2, block.name[1].to_i - 1].max}"
      block
    else
      trim_heading_start(block)
      nil
    end
  end

  def trim_heading_start(heading)
    leading = true
    heading.traverse do |node|
      # Source labels are block-level in the web edition. The article title
      # starts a new visual line after the label, even inside a linked title.
      if node.element? && (node.name == "br" || node.classes.include?(SOURCE_CLASS))
        leading = true
      elsif leading && node.text?
        node.content = node.content.sub(/\A[[:space:]]+/, "")
        leading = node.content.empty?
      end
    end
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
    return true if PODCAST_EPISODE.match?(text)
    return false if PODCAST_INDEX.match?(text)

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

  def podcast_episode?(node)
    text = normalized_text(node.text)
    return true if PODCAST_EPISODE.match?(text)
    return false unless PODCAST_BRAND.match?(text)

    copy = node.dup
    copy.css("a").select { |link| bare_link?(link) }.each(&:remove)
    PODCAST_EPISODE.match?(normalized_text(copy.text))
  end

  def group_podcasts(edition)
    flow = podcast_flow(edition)
    flow.each_with_index do |start, index|
      next unless PODCAST_BLOCK.match?(start.name) && podcast_episode?(start)
      next if start.parent.classes.include?("email-podcast-group")

      group = element(start, "div", "email-podcast-group")
      start.add_previous_sibling(group)
      group.add_child(start.unlink)
      following = flow.drop(index + 1)
      pending = []
      while (block = following.shift)
        text = normalized_text(block.text)
        if text.empty? && (block.text? || block.name == "br" ||
          (PODCAST_BLOCK.match?(block.name) && block.element_children.empty?))
          pending << block
          next
        elsif (block.text? && PODCAST_DETAIL.match?(text)) || chapter_link?(block, text)
          pending << wrap_podcast_text(block, following)
        elsif PODCAST_BLOCK.match?(block.name) && (podcast_episode?(block) || podcast_detail?(block, text))
          pending << block
        else
          break
        end
        pending.each { |member| group.add_child(member.unlink) }
        pending.clear
      end
    end
  end

  # Word wraps adjacent sections in anonymous divs. Treat those wrappers as
  # transparent when finding the next episode or its chapter links.
  def podcast_flow(container)
    container.children.flat_map do |node|
      node.name == "div" && node.attribute_nodes.empty? ? podcast_flow(node) : [node]
    end
  end

  def chapter_link?(block, text)
    TIMESTAMP.match?(text) && (block.name == "a" || (block.name == "span" && block.at_css("a")))
  end

  def wrap_podcast_text(first, following)
    parent = first.parent
    paragraph = element(first, "p")
    paragraph.add_child(first.unlink)
    while (node = following.first) && node.parent == parent &&
      (node.text? || INLINE_CHAPTER.include?(node.name))
      paragraph.add_child(following.shift.unlink)
    end
    paragraph
  end

  def podcast_detail?(block, text)
    return true if PODCAST_DETAIL.match?(text) || PODCAST_INDEX.match?(text) || TIMESTAMP.match?(text)

    link = block.at_css("a")
    link && text == normalized_text(link.text) &&
      text.match?(%r{\Ahttps?://(?:www\.)?youtube\.com/playlist\?}i)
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
