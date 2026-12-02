namespace :catalog do
  desc "Numbers the cards of every published season that has no numbers yet (Catalog::PublishSeason#number_published); idempotent"
  task number_seasons: :environment do
    Catalog::Season.published.order(:number).pluck(:number).each do |number|
      result = Catalog::PublishSeason.new.number_published(number:)
      if result.success?
        puts "catalog:number_seasons: season #{number} numbered"
      elsif result.failure == :already_numbered
        puts "catalog:number_seasons: season #{number} already numbered"
      else
        abort "catalog:number_seasons: season #{number} failed: #{result.failure}"
      end
    end
  end

  desc "Writes the duel values of every published season (Catalog::DuelDeciles); idempotent"
  task duel_values: :environment do
    Catalog::Season.published.order(:number).each do |season|
      values = Catalog::DuelDeciles.call(Catalog::SeasonRows.call(season.id))
      unfilled = Catalog::CardSeason.where(id: values.keys, duel_attack: nil).ids
      Catalog::CardSeason.write_duel_values(values.slice(*unfilled), Time.current)
      puts "catalog:duel_values: season #{season.number} filled"
    end
  end
end
