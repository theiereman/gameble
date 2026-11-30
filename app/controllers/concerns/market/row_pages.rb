module Market
  # A market list served a page of rows at a time; the next page's link carries only the query the screen gives it.
  module RowPages
    extend ActiveSupport::Concern

    include Pagy::Method

    PER_PAGE = 30

    private
      # A form posted through Turbo follows its redirect still preferring a stream; only a next page's link is answered with one.
      def next_rows? = request.format.turbo_stream? && params[:page].present?

      def row_page(rows, path:, query: {})
        last = [ rows.size.ceildiv(PER_PAGE), 1 ].max
        page = params[:page].to_s.to_i.clamp(1, last)
        pagy(:offset, rows, limit: PER_PAGE, page:, request: { base_url: request.base_url, path:, params: query.compact_blank.transform_keys(&:to_s) })
      end

      # `groups`: each group's rows in screen order. Sets `@pagy` and returns the part of each group the page holds.
      def row_sections(groups, path:, keep_empty: false)
        @pagy, = row_page(groups.values.sum([]), path:)
        MarketRowPage.sections(groups, offset: @pagy.offset, limit: @pagy.limit, last_page: @pagy.next.nil?, keep_empty:)
      end
  end
end
