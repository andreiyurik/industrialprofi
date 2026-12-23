require "application_system_test_case"

class LessonSidebarTest < ApplicationSystemTestCase
  test "a wide screen collapses the chapter contents, remembers it and brings it back" do
    resize(1400)
    visit lesson_path(lessons(:pteep))
    click_button "Свернуть"
    assert_no_selector ".lesson-sidebar"

    visit lesson_path(lessons(:pteep))
    assert_no_selector ".lesson-sidebar"

    click_button "Содержание"
    assert_selector ".lesson-sidebar"
    assert_no_button "Содержание"
  end

  test "a phone opens the drawer even when the contents were collapsed on a wide screen" do
    resize(1400)
    visit lesson_path(lessons(:pteep))
    click_button "Свернуть"

    resize(390)
    click_button "Содержание"
    assert_selector ".lesson-layout--sidebar-open .lesson-sidebar"
    assert_no_button "Свернуть"
  end

  private
    def resize(width)
      page.driver.browser.manage.window.resize_to(width, 900)
    end
end
