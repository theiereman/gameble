namespace :game do
  desc "Creates the first, closed market settings version if there is none; idempotent"
  task create_first_market_settings: :environment do
    Game::Market::CreateFirstSettings.new.call.value!

    puts "game:create_first_market_settings: the market has its settings"
  end
end
