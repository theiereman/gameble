require "vips"

module PixelStepRecords
  def pixel_step_count = Catalog::PixelStep.count
  def delete_pixel_steps! = Catalog::PixelStep.destroy_all

  def store_pixel_steps!(card_season_id)
    sides = Catalog::PixelSteps::STEPS.to_a
    pngs = sides.map { Vips::Image.black(it, it).new_from_image([ 10, 20, 30 ]).cast(:uchar).copy(interpretation: :srgb).pngsave_buffer }
    Catalog::StorePixelSteps.new.call(card_season_id:, pngs:, sides:).value!
  end
end
