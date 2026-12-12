class PanelComponent < ViewComponent::Base
  def initialize(tag: :div, quiet: false, brackets: false, padding: nil, **html_options)
    @tag = tag
    @quiet = quiet
    @brackets = brackets
    @padding = padding
    @html_options = html_options
  end

  private
    def classes
      [ "panel", ("panel--quiet" if @quiet), ("panel--brackets" if @brackets), ("panel--compact" if @padding == :compact), @html_options[:class] ].compact.join(" ")
    end

    def html_options
      @html_options.except(:class)
    end
end
