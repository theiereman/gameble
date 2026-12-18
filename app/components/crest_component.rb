class CrestComponent < ViewComponent::Base
  SIZES = [ 16, 24, 32, 48, 96, 128, 160 ].freeze
  VIEW_BOX = "0 0 32 36".freeze
  WRAPPER = /\A<svg[^>]*>|<\/svg>\s*\z/
  TALL_SHAPES = %w[shield banner].freeze
  TALL_SHAPE_ICON_RAISE = 2
  ICON_RAISE = "translate(0 -#{TALL_SHAPE_ICON_RAISE})".freeze

  def self.piece(file) = file ? ShellHelper.pixel_source(file).gsub(WRAPPER, "").html_safe : nil

  def self.shape_file(shape) = "crest-shape-#{shape}"

  def self.pattern_file(shape, pattern) = pattern == "plain" ? nil : "crest-pattern-#{shape}-#{pattern}"

  def self.icon_file(icon) = "crest-icon-#{icon}"

  def self.icon_raise(shape) = TALL_SHAPES.include?(shape) ? ICON_RAISE : nil

  def initialize(squad:, size: 32, label: nil, layer_data: nil)
    raise ArgumentError, "unknown crest size: #{size.inspect}" unless SIZES.include?(size)

    @squad = squad
    @size = size
    @label = label
    @layer_data = layer_data
  end

  def call
    tag.svg(safe_join([ shape, pattern, icon ]), class: "crest crest--size-#{@size}", viewBox: VIEW_BOX, **accessibility)
  end

  private
    def shape = layer(:shape, self.class.shape_file(@squad.crest_shape), @squad.crest_color_1)

    def pattern
      file = self.class.pattern_file(@squad.crest_shape, @squad.crest_pattern)
      file || @layer_data ? layer(:pattern, file, @squad.crest_color_2) : nil
    end

    def icon = layer(:icon, self.class.icon_file(@squad.crest_icon), @squad.crest_icon_color, transform: self.class.icon_raise(@squad.crest_shape))

    def layer(kind, file, swatch, **options)
      tag.g(self.class.piece(file), class: "crest-swatch--#{swatch}", data: @layer_data&.fetch(kind), **options)
    end

    def accessibility
      return { aria: { hidden: true }, focusable: false } unless @label

      { role: "img", aria: { label: @label } }
    end
end
