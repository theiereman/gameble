module Game
  module Squads
    module CrestPieces
      COLORS = Crest::COLORS
      CHOICES = { shape: Crest::SHAPES, pattern: Crest::PATTERNS, color_1: COLORS, color_2: COLORS, icon: Crest::ICONS, icon_color: Crest::ICON_COLORS }.freeze

      Choice = Data.define(:shape, :pattern, :color_1, :color_2, :icon, :icon_color) do
        def crest_shape = shape
        def crest_pattern = pattern
        def crest_color_1 = color_1
        def crest_color_2 = color_2
        def crest_icon = icon
        def crest_icon_color = icon_color
      end

      def self.of(squad) = Choice.new(shape: squad.crest_shape, pattern: squad.crest_pattern, color_1: squad.crest_color_1, color_2: squad.crest_color_2, icon: squad.crest_icon, icon_color: squad.crest_icon_color)

      def self.submitted(fields, over:)
        Choice.new(**CHOICES.to_h { |field, keys| [ field, keys.include?(fields[field]) ? fields[field] : over.public_send(field) ] })
      end
    end
  end
end
