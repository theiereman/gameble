module BottomSheetHelper
  def bottom_sheet_opener(id, page: nil)
    return { href: page, aria: { haspopup: "dialog" } } if page && hotwire_native_app?

    { href: "##{id}", aria: { haspopup: "dialog", controls: id }, data: { bottom_sheet_opens: id } }
  end

  def bottom_sheet_page_link(id, label: nil)
    sheet = id unless hotwire_native_app?
    { aria: { haspopup: ("dialog" if sheet), label: }.compact, data: { bottom_sheet_opens: sheet, turbo_prefetch: false } }
  end
end
