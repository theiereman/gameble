module Game
  module Squads
    module CrestPieces
      SHAPES = Crest::SHAPES
      PATTERNS = Crest::PATTERNS
      COLORS = Crest::COLORS
      ICONS = Crest::ICONS
      CHOICES = { shape: SHAPES, pattern: PATTERNS, color_1: COLORS, color_2: COLORS, icon: ICONS }.freeze

      Choice = Data.define(:shape, :pattern, :color_1, :color_2, :icon) do
        def crest_shape = shape
        def crest_pattern = pattern
        def crest_color_1 = color_1
        def crest_color_2 = color_2
        def crest_icon = icon
      end

      def self.of(squad) = Choice.new(shape: squad.crest_shape, pattern: squad.crest_pattern, color_1: squad.crest_color_1, color_2: squad.crest_color_2, icon: squad.crest_icon)

      def self.submitted(fields, over:)
        Choice.new(**CHOICES.to_h { |field, keys| [ field, keys.include?(fields[field]) ? fields[field] : over.public_send(field) ] })
      end
    end
  end
end
