module Accounts
  module PlayerDirectory
    MARKS = "[\u0300-\u036f]".freeze

    def self.call = ReadOnlyRelation.of(Player.all)

    def self.named(text)
      folded = text.unicode_normalize(:nfd).gsub(Regexp.new(MARKS), "").downcase
      call.where("lower(regexp_replace(normalize(accounts_players.persona_name, NFD), :marks, '', 'g')) LIKE :pattern",
        marks: MARKS, pattern: "%#{Player.sanitize_sql_like(folded)}%")
    end
  end
end
