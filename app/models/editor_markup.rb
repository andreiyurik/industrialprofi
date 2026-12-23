# Turns what the editor stores into the markup Markdown gives, so an accepted edit looks like the article it changed.
class EditorMarkup
  # The editor labels every block with no language of its own this way.
  UNSET_LANGUAGE = "javascript"

  # `source` is the article's own Markdown HTML: the editor drops links in captions and the language of code.
  def initialize(html, source: nil)
    @fragment = Nokogiri::HTML5.fragment(html.to_s)
    @source = Nokogiri::HTML5.fragment(source.to_s)
  end

  def to_html
    unwrap_content
    restore_pictures
    restore_tables
    restore_code
    @fragment.to_html
  end

  private
    def unwrap_content
      @fragment.css("div.lexxy-content").each { |wrapper| wrapper.replace(wrapper.children) }
    end

    def restore_pictures
      @fragment.css("action-text-attachment[url]:not([sgid])").each do |attachment|
        picture = source_pictures[address(attachment["url"])]
        text = attachment["caption"].to_s.squish
        paragraph = @fragment.document.create_element("p")
        paragraph << @fragment.document.create_element("img", src: address(attachment["url"]), alt: attachment["alt"].presence || picture&.dig(:alt) || text)
        if (caption = caption(text, picture, attachment["url"]))
          paragraph << @fragment.document.create_element("br") << caption
        end
        attachment.replace(paragraph)
      end
    end

    def caption(text, picture, url)
      return if text.blank?
      return picture[:caption].dup if picture&.dig(:caption) && picture[:caption].text.squish == text
      return if picture ? picture[:alt] == text : Lesson.placeholder_src?(url)

      @fragment.document.create_element("em", text)
    end

    def source_pictures
      @source_pictures ||= @source.css("img[src]").reverse.to_h do |image|
        [ address(image["src"]), { alt: image["alt"].to_s.squish, caption: image.parent.at_css("em") || following_caption(image) } ]
      end
    end

    def following_caption(image)
      following = image.parent.next_element if image.parent.name == "p"
      following.at_css("em") if following&.name == "p" && following.elements.map(&:name) == [ "em" ] && following.text.strip == following.at_css("em").text.strip
    end

    def address(url) = Lesson.opaque_src?(url) ? Lesson.encode_placeholder(Lesson.decode_placeholder(url)) : url

    def restore_tables
      @fragment.css("figure.lexxy-content__table-wrapper").each { |wrapper| wrapper.replace(wrapper.children) }
      @fragment.css("th, td").each do |cell|
        cell.remove_attribute("class")
        cell.css("> p").each_with_index do |paragraph, index|
          paragraph.add_previous_sibling(@fragment.document.create_element("br")) if index.positive?
          paragraph.replace(paragraph.children)
        end
      end
      @fragment.css("table").each { |table| lift_header(table) unless table.at_css("thead") }
    end

    def lift_header(table)
      first = table.at_css("tr")
      return unless first && first.elements.any? && first.elements.all? { it.name == "th" }

      table.prepend_child(@fragment.document.create_element("thead")).add_child(first)
    end

    def restore_code
      @fragment.css("pre").each do |block|
        if (original = source_code[code_key(block)])
          block.replace(original.dup)
        elsif [ nil, UNSET_LANGUAGE ].include?(block["data-language"])
          block.css("br").each { it.replace(@fragment.document.create_text_node("\n")) }
          block.keys.each { block.remove_attribute(it) }
          block["class"] = "highlight"
        end
      end
    end

    def source_code
      @source_code ||= @source.css("pre").to_h { |block| [ code_key(block), block.ancestors("div.highlighter-rouge").last || block ] }
    end

    def code_key(block)
      text = block.dup
      text.css("br").each { it.replace("\n") }
      text.text.rstrip
    end
end
