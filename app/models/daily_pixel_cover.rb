require "vips"

# A cover cut square at the card art's anchor and shrunk to each step's grid, the first the most pixelated.
class DailyPixelCover
  GRIDS = [ 6, 8, 10, 13, 17, 22, 30, 40, 56 ].freeze

  Step = Data.define(:png, :side)

  def initialize(cover)
    @cover = cover
  end

  def steps
    square = squared.copy_memory
    GRIDS.map { |side| Step.new(png: grid(square, side).pngsave_buffer, side:) }
  end

  private
    attr_reader :cover

    def squared
      side = [ cover.width, cover.height ].min
      left = ((cover.width - side) / 2.0).round
      top = ((cover.height - side) * CardShareImage::Art::ANCHOR).round
      cover.crop(left, top, side, side)
    end

    def grid(square, side)
      square.thumbnail_image(side, height: side, size: :force, no_rotate: true)
    end
end
