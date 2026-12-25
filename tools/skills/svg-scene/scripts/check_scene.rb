require "selenium-webdriver"
require "base64"
require "fileutils"

url, out, times = ARGV
abort "usage: check_scene.rb URL OUT_DIR [seconds,...]" unless url && out

FileUtils.mkdir_p(out)
SIZES = { "desktop" => [ 1366, 650 ], "phone" => [ 390, 800 ] }.freeze

PAUSE = <<~JS.freeze
  document.getAnimations().forEach(animation => {
    animation.pause()
    animation.currentTime = arguments[0] * 1000
  })
JS

INSPECT = <<~JS.freeze
  const found = new Set()
  const visible = node => node.checkVisibility({ opacityProperty: true, visibilityProperty: true })
  const name = node => "«" + node.textContent.trim().replace(/\\s+/g, " ").slice(0, 30) + "»"
  const overlap = (a, b) => Math.min(
    Math.min(a.right, b.right) - Math.max(a.left, b.left),
    Math.min(a.bottom, b.bottom) - Math.max(a.top, b.top))
  const glyphs = box => {
    const trim = box.height * 0.22
    return { left: box.left + 1, right: box.right - 1, top: box.top + trim, bottom: box.bottom - trim }
  }

  if (document.documentElement.scrollWidth > innerWidth) {
    found.add(`страница шире экрана: ${document.documentElement.scrollWidth} > ${innerWidth}`)
  }

  const drawings = [...document.querySelectorAll("svg")]
    .filter(svg => !svg.ownerSVGElement && visible(svg) && svg.getBoundingClientRect().width > 150)
  if (!drawings.length) found.add("на странице нет видимого SVG шире 150 px")

  drawings.forEach(svg => {
    const frame = svg.getBoundingClientRect()
    const texts = [...svg.querySelectorAll("text")].filter(text => text.textContent.trim() && visible(text))
    const boxes = texts.map(text => glyphs(text.getBoundingClientRect()))

    texts.forEach((text, index) => {
      const matrix = text.getScreenCTM()
      const size = parseFloat(getComputedStyle(text).fontSize) * Math.hypot(matrix.a, matrix.b)
      if (size < 11) found.add(`мелко ${size.toFixed(1)} px: ${name(text)}`)

      const box = boxes[index]
      if (box.left < frame.left - 1 || box.right > frame.right + 1 || box.top < frame.top - 1 || box.bottom > frame.bottom + 1) {
        found.add(`текст за краем рисунка: ${name(text)}`)
      }
      texts.slice(index + 1).forEach((other, offset) => {
        if (overlap(box, boxes[index + 1 + offset]) > 1) found.add(`текст на тексте: ${name(text)} и ${name(other)}`)
      })
    })

    svg.querySelectorAll("path, rect, circle, ellipse, polygon").forEach(shape => {
      const style = getComputedStyle(shape)
      const solid = parseFloat(style.opacity) * parseFloat(style.fillOpacity)
      if (shape.closest("defs, clipPath, mask") || style.fill === "none" || solid < 0.5 || !visible(shape)) return
      const inverse = shape.getScreenCTM().inverse()
      boxes.forEach((box, index) => {
        if (!(texts[index].compareDocumentPosition(shape) & Node.DOCUMENT_POSITION_FOLLOWING)) return
        const center = new DOMPoint((box.left + box.right) / 2, (box.top + box.bottom) / 2).matrixTransform(inverse)
        if (shape.isPointInFill(center)) found.add(`фигура закрывает текст: ${name(texts[index])} (${shape.getAttribute("class") || shape.tagName})`)
      })
    })

    svg.querySelectorAll("path, line, polyline").forEach(line => {
      const style = getComputedStyle(line)
      if (style.fill !== "none" || style.stroke === "none" || !visible(line)) return
      const length = line.getTotalLength()
      const matrix = line.getScreenCTM()
      const hit = new Set()
      for (let step = 0; step <= Math.min(400, length); step++) {
        const point = line.getPointAtLength(length * step / Math.min(400, Math.max(length, 1))).matrixTransform(matrix)
        boxes.forEach((box, index) => {
          if (point.x > box.left && point.x < box.right && point.y > box.top && point.y < box.bottom) hit.add(index)
        })
      }
      hit.forEach(index => found.add(`линия через текст: ${name(texts[index])} (${line.getAttribute("class") || "без класса"})`))
    })

    const parent = svg.parentElement
    parent.querySelectorAll("button, a").forEach(control => {
      if (svg.contains(control) || !visible(control)) return
      const box = control.getBoundingClientRect()
      if (overlap(box, frame) > 1 && Math.min(box.width, box.height) < 43.5) {
        found.add(`тесная кнопка ${Math.round(box.width)}×${Math.round(box.height)}: ${name(control)}`)
      }
    })
    const labels = [...parent.querySelectorAll("*")].filter(node =>
      !svg.contains(node) && node !== svg && !node.children.length && node.textContent.trim() && visible(node))
    labels.forEach(label => boxes.forEach((box, index) => {
      if (overlap(label.getBoundingClientRect(), box) > 1) found.add(`подпись ${name(label)} закрывает ${name(texts[index])}`)
    }))
  })
  return [...found]
JS

options = Selenium::WebDriver::Chrome::Options.new
options.binary = ENV["CHROME_BIN"] if ENV["CHROME_BIN"]
%w[--headless=new --no-sandbox --disable-dev-shm-usage --hide-scrollbars].each { options.add_argument(it) }
driver = Selenium::WebDriver.for(:chrome, options:)

begin
  report = Hash.new { |hash, key| hash[key] = [] }
  SIZES.each do |size, (width, height)|
    driver.execute_cdp("Emulation.setDeviceMetricsOverride", width:, height:, deviceScaleFactor: 2, mobile: size == "phone")
    driver.navigate.to(url)
    driver.execute_async_script("document.fonts.ready.then(() => arguments[0]())")
    %w[dark light].each do |theme|
      driver.execute_script("document.documentElement.dataset.theme = arguments[0]", theme)
      (times || "0").split(",").each do |time|
        driver.execute_script(PAUSE, Float(time))
        driver.execute_script(INSPECT).each { report[it] << "#{size} #{theme} #{time}с" }
        driver.execute_script(<<~JS)
          const drawing = [...document.querySelectorAll("svg")].find(svg => svg.getBoundingClientRect().width > 150)
          drawing?.scrollIntoView({ block: "center" })
        JS
        shot = File.join(out, "#{size}-#{theme}-#{time}.png")
        File.binwrite(shot, Base64.decode64(driver.execute_cdp("Page.captureScreenshot", format: "png")["data"]))
        puts shot
      end
    end
  end

  puts report.empty? ? "Замечаний нет" : "Замечания:"
  report.each { |issue, where| puts "- #{issue} — #{where.first}, кадров: #{where.size}" }
ensure
  driver.quit
end
