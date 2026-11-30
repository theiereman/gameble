module ListPages
  extend ActiveSupport::Concern

  include Pagy::Method

  LIST_PAGE_SIZE = 30

  private
    def list_page(rows, page = params[:page])
      last = [ rows.size.ceildiv(LIST_PAGE_SIZE), 1 ].max
      pagy(:offset, rows, limit: LIST_PAGE_SIZE, page: page.to_s.to_i.clamp(1, last))
    end
end
