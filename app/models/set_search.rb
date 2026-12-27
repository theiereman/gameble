module SetSearch
  MAX_QUERY = 100
  KIND_LIMIT = 12

  Result = Data.define(:sets, :count)
  NONE = Result.new(sets: [], count: 0)

  def self.in_kind(season:, kind:, query:, locale:, except: [], limit: KIND_LIMIT)
    return NONE if season.nil?

    among(Catalog::SeasonSets.every_kind(season:).where(kind: kind.to_s), query:, locale:, except:, limit:)
  end

  def self.by_name(season:, query:, locale:, except: [], limit: KIND_LIMIT)
    return NONE if season.nil? || clean(query).empty?

    among(Catalog::SeasonSets.every_kind(season:), query:, locale:, except:, limit:)
  end

  def self.among(sets, query:, locale:, except:, limit:)
    needle = normalize(clean(query))
    I18n.with_locale(locale) do
      found = ranked(named(sets).select { |_set, name| name.include?(needle) }, needle)
      Result.new(sets: found.reject { [ it.kind, it.key ].in?(except) }.first(limit), count: found.size)
    end
  end

  private_class_method :among

  def self.clean(query)
    query.to_s.strip.first(MAX_QUERY)
  end

  def self.named(sets)
    sets.sort_by(&:id).map { [ it, normalize(SetLabel.for(it)) ] }
  end

  def self.ranked(named_sets, needle)
    named_sets.each_with_index
      .sort_by { |(_set, name), index| [ name.start_with?(needle) ? 0 : 1, name, index ] }
      .map { |(set, _name), _index| set }
  end

  def self.normalize(text)
    text.unicode_normalize(:nfkd).gsub(/\p{Mn}/, "").downcase
  end

  def self.kind_name(kind)
    normalize(I18n.t("library.set_kinds.#{kind}"))
  end
end
