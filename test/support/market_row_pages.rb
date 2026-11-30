# A smaller page for the market lists, so a test pages through a handful of rows.
#
#   with_row_page_size(2) { get market_my_orders_path(locale: :en) }
#   get market_my_orders_path(locale: :en, page: 2), headers: ROW_PAGE_STREAM
module MarketRowPages
  ROW_PAGE_STREAM = { "Accept" => "text/vnd.turbo-stream.html" }.freeze

  def with_row_page_size(size)
    original = Market::RowPages::PER_PAGE
    silence_warnings { Market::RowPages.const_set(:PER_PAGE, size) }
    yield
  ensure
    silence_warnings { Market::RowPages.const_set(:PER_PAGE, original) }
  end
end
