require "application_system_test_case"

class PaletteTest < ApplicationSystemTestCase
  test "the keyboard alone finds and opens an article" do
    LessonSearch.rebuild
    visit paths_path
    find("body").send_keys([ :control, "k" ])
    find("#palette_q").set("заземление")
    assert_selector ".palette-result", text: lessons(:zazemlenie).title

    find("#palette_q").send_keys(:arrow_down)
    assert_equal "A", evaluate_script("document.activeElement.tagName")
    page.active_element.send_keys(:arrow_up)
    find("#palette_q").send_keys(:enter)

    assert_no_current_path paths_path
    assert_no_current_path(/search/)
  end

  test "Enter right after typing waits for the new answer instead of opening the old one" do
    LessonSearch.rebuild
    visit paths_path
    find("body").send_keys([ :control, "k" ])
    find("#palette_q").set("заземление")
    assert_selector ".palette-result", text: lessons(:zazemlenie).title

    find("#palette_q").set("закон ома").send_keys(:enter)
    assert_current_path calculator_path("ohms-law")
  end

  test "an abandoned Enter opens nothing later" do
    LessonSearch.rebuild
    visit paths_path
    find("body").send_keys([ :control, "k" ])
    find("#palette_q").set("закон ома").send_keys(:enter, " и заземление")
    find("#palette_q").set("закон ома")

    assert_selector ".palette-result", text: "Закон Ома"
    assert_current_path paths_path
  end

  test "on a phone Enter on the close button closes the search instead of running it" do
    page.driver.browser.manage.window.resize_to(390, 900)
    visit paths_path
    find(".header__search").click
    find("#palette_q").set("закон ома")
    find(".palette__close").send_keys(:enter)

    assert_no_selector "#palette[open]"
    assert_current_path paths_path
  ensure
    page.driver.browser.manage.window.resize_to(1400, 1400)
  end
end
