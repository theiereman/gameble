module Catalog
  # The form a title and what a player types are compared in. The stored column catalog_card_texts.title_key is built
  # by the same rule: changing it here needs a migration that rebuilds the column.
  module SearchKey
    ACCENTED = "àáâãäåçèéêëìíîïñòóôõöùúûüýÿ"
    PLAIN = "aaaaaaceeeeiiiinooooouuuuyy"
    DROPPED = "'’‘ʼ´`™®©."
    BREAKS = "[^[:alnum:]]+"

    def self.sql(expression)
      from = ActiveRecord::Base.connection.quote(ACCENTED + DROPPED)
      "btrim(regexp_replace(translate(lower(#{expression}), #{from}, '#{PLAIN}'), '#{BREAKS}', ' ', 'g'))"
    end

    def self.of(text)
      text.to_s.downcase.tr(ACCENTED, PLAIN).delete(DROPPED).gsub(Regexp.new(BREAKS), " ").strip
    end
  end
end
