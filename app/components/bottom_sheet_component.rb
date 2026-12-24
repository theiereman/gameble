class BottomSheetComponent < ViewComponent::Base
  ACTIONS = [
    "click@document->bottom-sheet#openFrom",
    "click->bottom-sheet#closeOnScrim",
    "keydown->bottom-sheet#keydown"
  ].join(" ").freeze

  renders_one :info

  def initialize(id:, title:, open: false, wide: false, page: false)
    @id = id
    @title = title
    @open = open
    @wide = wide
    @page = page
  end

  private
    attr_reader :id, :title

    def open? = @open

    def page? = @page

    def classes = helpers.class_names("modal bottom-sheet", "bottom-sheet--wide": @wide)

    def title_id = "#{id}-title"
end
