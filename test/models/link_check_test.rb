require "test_helper"

class LinkCheckTest < ActiveSupport::TestCase
  test "a live page about another document is reported as foreign" do
    assert_predicate check("ГОСТ 14771-76 Дуговая сварка", "<title>О порядке уплаты взносов</title>"), :foreign?
    assert_not_predicate check("ГОСТ 14771-76 Дуговая сварка", "<title>Скачать ГОСТ 14771-76 Дуговая сварка в газе</title>"), :foreign?
  end

  test "a file or a page without a title is neither dead nor foreign" do
    file = check("Руководство", "")

    assert_not_predicate file, :dead?
    assert_not_predicate file, :foreign?
  end

  test "an old Cyrillic page that names its charset only in the markup is read right" do
    html = %(<meta charset="windows-1251"><title>Дуговая сварка</title>).encode("windows-1251").force_encoding(LinkCheck.encoding(nil))

    assert_equal "Дуговая сварка", check("Дуговая сварка", html).page_title
    assert_equal Encoding::BINARY, LinkCheck.encoding("utf8mb4")
  end

  test "an address that never answers is dead, not an exception" do
    unreachable = LinkCheck.new(url: "http://127.0.0.1:1/", title: "Руководство").tap(&:fetch)

    assert_predicate unreachable, :dead?
  end

  private
    def check(title, html) = LinkCheck.new(url: "https://example.test/", title: title).tap { it.page = html }
end
