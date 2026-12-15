# Stored pixel steps, counted and cleared straight.
module PixelStepRecords
  def pixel_step_count = Catalog::PixelStep.count
  def delete_pixel_steps! = Catalog::PixelStep.destroy_all
end
