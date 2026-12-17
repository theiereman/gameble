class CrestComponent < ViewComponent::Base
  SIZES = [ 16, 24, 32, 48, 96, 128, 160 ].freeze
  WRAPPER = /\A<svg[^>]*>|<\/svg>\s*\z/
  TALL_SHAPES = %w[shield banner].freeze
  TALL_SHAPE_ICON_RAISE = 2

  def initialize(squad:, size: 32, label: nil)
    raise ArgumentError, "unknown crest size: #{size.inspect}" unless SIZES.include?(size)

    @squad = squad
    @size = size
    @label = label
  end

  def call
    tag.svg(safe_join([ shape, pattern, icon ]), class: "crest crest--size-#{@size}", viewBox: "0 0 32 36", **accessibility)
  end

  private
    def shape = layer("crest-shape-#{@squad.crest_shape}", @squad.crest_color_1)

    def pattern = @squad.crest_pattern == "plain" ? nil : layer("crest-pattern-#{@squad.crest_shape}-#{@squad.crest_pattern}", @squad.crest_color_2)

    def icon = layer("crest-icon-#{@squad.crest_icon}", "icon", transform: icon_raise)

    def icon_raise = TALL_SHAPES.include?(@squad.crest_shape) ? "translate(0 -#{TALL_SHAPE_ICON_RAISE})" : nil

    def layer(file, swatch, **options) = tag.g(ShellHelper.pixel_source(file).gsub(WRAPPER, "").html_safe, class: "crest-swatch--#{swatch}", **options)

    def accessibility
      return { aria: { hidden: true }, focusable: false } unless @label

      { role: "img", aria: { label: @label } }
    end
end
