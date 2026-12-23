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

  test "a page is read right whether its charset is in the markup, the header or nowhere" do
    title = "<title>Дуговая сварка</title>"
    cp1251 = %(<meta charset="windows-1251">#{title}).encode("windows-1251").b

    [ [ cp1251, nil ], [ title.encode("windows-1251").b, "windows-1251" ], [ title.b, nil ], [ title.b, "utf8mb4" ],
      [ "#{title}<p>Шов".b.chop, nil ] ].each do |bytes, charset|
      assert_equal "Дуговая сварка", check("Дуговая сварка", LinkCheck.decode(bytes, charset)).page_title
    end
  end

  test "an address that never answers is dead, not an exception" do
    unreachable = LinkCheck.new(url: "http://127.0.0.1:1/", title: "Руководство").tap(&:fetch)

    assert_predicate unreachable, :dead?
  end

  private
    def check(title, html) = LinkCheck.new(url: "https://example.test/", title: title).tap { it.page = html }
end
