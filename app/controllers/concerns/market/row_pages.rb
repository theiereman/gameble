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
        asked = params[:page].to_s.to_i
        pagy, shown = pagy(:offset, rows, limit: PER_PAGE, page: asked.clamp(1, last), request: { base_url: request.base_url, path:, params: query.compact_blank.transform_keys(&:to_s) })
        [ pagy, next_rows? && asked > last ? [] : shown ]
      end

      # `groups`: each group's rows in screen order. Sets `@pagy` and returns the part of each group the page holds.
      def row_sections(groups, path:)
        @pagy, shown = row_page(groups.values.sum([]), path:)
        MarketRowPage.sections(groups, offset: @pagy.offset, limit: shown.size)
      end
  end
end
