class CrestComponent < ViewComponent::Base
  SIZES = [ 16, 24, 32, 48, 96, 128, 160 ].freeze
  WRAPPER = /\A<svg[^>]*>|<\/svg>\s*\z/

  def initialize(squad:, size: 32, label: nil)
    raise ArgumentError, "unknown crest size: #{size.inspect}" unless SIZES.include?(size)

    @squad = squad
    @size = size
    @label = label
  end

  def call
    tag.svg(safe_join([ shape, pattern, icon ]), class: "crest crest--size-#{@size}", viewBox: "0 0 16 18", **accessibility)
  end

  private
    def shape = layer("crest-shape-#{@squad.crest_shape}", @squad.crest_color_1)

    def pattern = @squad.crest_pattern == "plain" ? nil : layer("crest-pattern-#{@squad.crest_shape}-#{@squad.crest_pattern}", @squad.crest_color_2)

    def icon = layer("crest-icon-#{@squad.crest_icon}", "icon")

    def layer(file, swatch) = tag.g(ShellHelper.pixel_source(file).gsub(WRAPPER, "").html_safe, class: "crest-swatch--#{swatch}")

    def accessibility
      return { aria: { hidden: true }, focusable: false } unless @label

      { role: "img", aria: { label: @label } }
    end
end
