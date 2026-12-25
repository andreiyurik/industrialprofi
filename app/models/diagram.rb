# Lesson schemes and interactive figures: curated code in the repo, placed as `![alt](diagram:<slug>)`.
class Diagram
  SLUGS = %w[
    asu-hart
    asu-loop-sheet
    asu-terminal-diagram
    asu-hot-standby
    asu-fbd-rs
    asu-modbus-poll
    asu-opcua-architecture
    asu-opcua-browser
    asu-fsa-station
    current-loop
    switch-circuits
    plc-scan
    rcd-leak
    cabinet-signal
    ld-ton
    pid-response
    rs485-modbus
    fault-loop
    packet-route
    osi-layers
    ohms-law
    dial-indicator
    auto-automatic-gearboxes
    auto-diagnosis-loop
    auto-ecu
    auto-injector-waveform
    auto-obd-connector
    auto-power-steering
    auto-starter
    auto-wheel-alignment
    auto-four-stroke
    auto-brake-circuit
    auto-can-bus
    push-button
    cnc-g-moves
    cnc-lathe-zero
    cnc-g71
    dor-frost-heave
    dor-pavement-layers
    dor-roller-passes
    dor-cross-section
    dor-site-org
    dor-work-zone
    elk-acceptance-tests
    elk-panel-assembly
    elk-switch-phase
    el-bathtub
    el-breadboard
    el-buses
    el-decoupling
    el-device-block
    el-esd-bench
    el-first-led
    el-footprint
    el-full-schematic
    el-ground-return
    el-i2c-capture
    el-mosfet-motor
    el-multimeter
    el-ntc-divider
    el-opamp
    el-path-map
    el-polling-interrupt
    el-solder-joints
    el-symbols
    el-thermal-cycles
    el-trace-width
    el-transistor-switch
    asu-alarm-journal
    asu-gray-hmi
    asu-protection-layers
    foto-frame-anatomy
    foto-light-hardness
    foto-signal-path
    foto-depth-of-field
    foto-equal-exposure
    foto-rolling-shutter
    foto-shutter-angle
    sant-axonometry
    sant-drain-slopes
    sant-expansion-loop
    sant-pp-joint
    sant-radiator-bypass
    sant-radiator-connection
    sant-socket-joint
    sant-water-heater
    sant-water-manifold
    sant-water-meter
    sant-air-valve
    sant-ball-valve
    sant-pex-layers
    sant-heating-circuits
    sant-pressure-test
    sant-water-seal
    svar-arc-vah
    svar-arc-zones
    svar-boat-position
    svar-distortion
    svar-electrode-angle
    svar-electrode-structure
    svar-groove-shapes
    svar-joint-types
    svar-positions
    svar-tig-position
    svar-torch-direction
    svar-weld-symbol
    svar-wire-stickout
    svar-defects
    svar-gouging
    svar-polarity
    svar-tig-cycle
    svar-transfer
  ].freeze
  STATIC = %w[
    dor-cross-section
    dor-site-org
    dor-work-zone
    elk-acceptance-tests
    elk-switch-phase
    asu-hart
    asu-loop-sheet
    asu-terminal-diagram
    asu-hot-standby
    asu-fbd-rs
    asu-modbus-poll
    asu-opcua-architecture
    asu-opcua-browser
    asu-fsa-station
    auto-brake-circuit
    auto-can-bus
    auto-automatic-gearboxes
    auto-diagnosis-loop
    auto-ecu
    auto-injector-waveform
    auto-obd-connector
    auto-power-steering
    auto-starter
    auto-wheel-alignment
    auto-four-stroke
    cabinet-signal
    cnc-g-moves
    cnc-g71
    cnc-lathe-zero
    dor-frost-heave
    dor-pavement-layers
    dor-roller-passes
    el-bathtub
    el-breadboard
    el-buses
    el-decoupling
    el-device-block
    el-esd-bench
    el-first-led
    el-footprint
    el-ground-return
    el-i2c-capture
    el-mosfet-motor
    el-multimeter
    el-ntc-divider
    el-opamp
    el-path-map
    el-polling-interrupt
    el-solder-joints
    el-symbols
    el-thermal-cycles
    el-trace-width
    el-transistor-switch
    rs485-modbus
    asu-alarm-journal
    asu-gray-hmi
    asu-protection-layers
    foto-frame-anatomy
    foto-light-hardness
    foto-signal-path
    sant-air-valve
    sant-axonometry
    sant-ball-valve
    sant-drain-slopes
    sant-expansion-loop
    sant-pex-layers
    sant-pp-joint
    sant-radiator-bypass
    sant-radiator-connection
    sant-socket-joint
    sant-water-heater
    sant-water-manifold
    sant-water-meter
    svar-arc-vah
    svar-arc-zones
    svar-boat-position
    svar-defects
    svar-distortion
    svar-electrode-angle
    svar-electrode-structure
    svar-gouging
    svar-groove-shapes
    svar-joint-types
    svar-positions
    svar-tig-position
    svar-torch-direction
    svar-weld-symbol
    svar-wire-stickout
    svar-polarity
    svar-tig-cycle
    svar-transfer
  ].freeze
  FRAMED = %w[dial-indicator push-button].freeze
  SRC = /\Adiagram:(?<slug>[a-z0-9-]+)\z/
  SLOT = "diagram-slot"

  def self.slug(src)
    slug = Lesson.decode_placeholder(src)[SRC, :slug]
    slug if SLUGS.include?(slug)
  end

  def self.embed(html)
    return html unless html.include?(Lesson.encode_placeholder("diagram:"))

    fragment = Nokogiri::HTML5.fragment(html)
    figures = fragment.css("img[src]").filter_map do |image|
      if (name = slug(image["src"]))
        yield name, lift(image)
      end
    end
    # Spliced as text: reparsing the drawings would rewrite their markup.
    fragment.to_html.gsub("<#{SLOT}></#{SLOT}>") { figures.shift }
  end

  # Rendered lessons are cached, and template digests don't reach a helper cache.
  def self.version
    @version = nil if Rails.env.development?
    @version ||= Digest::MD5.hexdigest(
      Dir[Rails.root.join("{app/views/diagrams/*,config/locales/diagrams/*,public/figures/*}")].sort.map { File.read(it) }.join)
  end

  def self.frame_path(slug) = "/figures/#{slug}.#{I18n.locale}.html?v=#{version.first(8)}"

  def self.lift(image)
    # A figure can't live inside a paragraph or an attachment.
    block = image.ancestors.take_while { %w[p figure action-text-attachment].include?(it.name) }.last || image
    caption = take_caption(image, block)
    block.add_next_sibling(image.document.create_element(SLOT))
    (block == image || only_image?(block, image) ? block : image).remove
    caption
  end

  def self.only_image?(block, image)
    rest = block.dup
    rest.css("img, em, figcaption, br").each(&:remove)
    rest.text.strip.empty? && block.css("img").to_a == [ image ]
  end

  def self.take_caption(image, block)
    own = adjacent_caption(image) || block.at_css("figcaption") unless block == image
    following = block.next_element
    own ||= following if following&.name == "p" && following.elements.map(&:name) == [ "em" ] &&
      following.text.strip == following.at_css("em").text.strip
    return unless own

    caption = (own.at_css("em") || own).inner_html
    own.remove
    caption.html_safe
  end

  def self.adjacent_caption(image)
    node = image.next_sibling
    node = node.next_sibling while node&.text? && node.text.blank?
    if node&.name == "br"
      node = node.next_sibling
      node = node.next_sibling while node&.text? && node.text.blank?
    end
    node if node&.name == "em"
  end
  private_class_method :lift, :only_image?, :take_caption, :adjacent_caption
end
