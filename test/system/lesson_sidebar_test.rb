require "application_system_test_case"

class LessonSidebarTest < ApplicationSystemTestCase
  TOGGLE = "Содержание главы"

  test "a wide screen hides the chapter contents without moving the text, and remembers it" do
    resize(1400)
    visit lesson_path(lessons(:pteep))
    left = title_left
    click_button TOGGLE
    assert_no_selector ".lesson-sidebar"
    assert_equal left, title_left

    visit lesson_path(lessons(:pteep))
    assert_no_selector ".lesson-sidebar"

    click_button TOGGLE
    assert_selector ".lesson-sidebar"
  end

  test "a phone opens the drawer even when the contents were hidden on a wide screen" do
    resize(1400)
    visit lesson_path(lessons(:pteep))
    click_button TOGGLE

    resize(390)
    click_button TOGGLE
    assert_selector(".lesson-layout--sidebar-open .lesson-sidebar") { |panel| slid_in?(panel) }
    find(".lesson-sidebar__close").click
    assert_no_selector ".lesson-sidebar"
  end

  test "below the docked width the lesson bar leaves on the way down and returns on the way up" do
    lessons(:pteep).update!(body: "Текст урока.\n\n" * 120)
    resize(800)
    visit lesson_path(lessons(:pteep))

    scroll_to_y(1500)
    assert_selector(".lesson__topbar") { |bar| bar_top(bar) <= -48 }

    scroll_to_y(1300)
    assert_selector(".lesson__topbar") { |bar| bar_top(bar) == 64 }
  end

  private
    def scroll_to_y(y)
      execute_script("window.scrollTo({ top: arguments[0], behavior: 'instant' })", y)
    end

    def bar_top(bar)
      bar.evaluate_script("Math.round(this.getBoundingClientRect().top)")
    end

    def title_left
      evaluate_script("document.querySelector('.lesson__title').getBoundingClientRect().left")
    end

    def slid_in?(panel)
      panel.evaluate_script("this.getBoundingClientRect().left === 0")
    end

    def resize(width)
      page.driver.browser.manage.window.resize_to(width, 900)
    end
end
