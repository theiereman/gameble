class DailyPixelJob < ApplicationJob
  queue_as :default

  def perform(now: Time.current)
    today = now.utc.to_date
    [ today, today + 1 ].select { Game::DailyPixel::Launch.open?(it) }.each { draw(it) }
    Game::DailyPixel::Pending.call(now:).each { DailyPixelStepsJob.perform_later(it) }
  end

  private

  def draw(date)
    result = Game::DailyPixel::Draw.new.call(date:)
    Rails.error.report(RuntimeError.new("the daily puzzle of #{date} was not drawn: #{result.failure}"), handled: true) if result.failure?
  end
end
