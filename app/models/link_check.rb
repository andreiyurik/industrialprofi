require "net/http"

# An address that opens can still be somebody else's document, so the page's own title is compared with ours.
class LinkCheck
  THREADS = 8
  TIMEOUT = 8
  REDIRECTS = 3
  MAX_BYTES = 300_000
  WORD = /[[:alnum:]]{4,}/
  STEM = 5

  attr_reader :url, :title, :lesson_slug, :status, :page_title

  def self.run(resources)
    queue = Queue.new
    resources.group_by(&:url).each_value do |same|
      queue << new(url: same.first.url, title: same.first.title, lesson_slug: same.first.lesson&.slug)
    end
    queue.close
    checks = Queue.new
    THREADS.times.map { Thread.new { while (check = queue.pop) do checks << check.tap(&:fetch) end } }.each(&:join)
    Array.new(checks.size) { checks.pop }.sort_by(&:url)
  end

  # Left binary, Nokogiri reads the charset from the page's own <meta>.
  def self.decode(html, charset)
    text = html.dup.force_encoding("UTF-8").scrub("")
    return text if text.bytesize > html.bytesize - 4

    html.force_encoding(Encoding.find(charset.to_s))
  rescue ArgumentError
    html.force_encoding(Encoding::BINARY)
  end

  def initialize(url:, title:, lesson_slug: nil)
    @url, @title, @lesson_slug = url, title.to_s, lesson_slug
  end

  def fetch
    read(URI.parse(url))
  rescue StandardError => error
    @status = error.class.name
  end

  def page=(html)
    @status = "200"
    @page_title = Nokogiri::HTML5(html).at("title")&.text.to_s.squish.presence
  end

  def dead? = status != "200"

  def foreign? = !dead? && page_title.present? && (stems(title) & stems(page_title)).empty?

  private
    def read(uri, hops = REDIRECTS)
      Net::HTTP.start(uri.host, uri.port, use_ssl: uri.scheme == "https", open_timeout: TIMEOUT, read_timeout: TIMEOUT) do |http|
        http.request_get(uri.request_uri, "User-Agent" => "Mozilla/5.0 (IndustrialProfi link check)") do |response|
          if response.is_a?(Net::HTTPRedirection) && hops.positive?
            return read(URI.join(uri, response["location"]), hops - 1)
          elsif response.is_a?(Net::HTTPSuccess)
            return self.page = response["content-type"].to_s.include?("html") ? head(response) : ""
          else
            return @status = "HTTP #{response.code}"
          end
        end
      end
    end

    def head(response)
      html = +""
      response.read_body do |chunk|
        html << chunk
        break if html.bytesize > MAX_BYTES
      end
      LinkCheck.decode(html, response.type_params["charset"])
    end

    def stems(text) = text.downcase.scan(WORD).map { |word| word.first(STEM) }.to_set
end
