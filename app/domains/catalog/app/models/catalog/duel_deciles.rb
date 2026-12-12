module Catalog
  module DuelDeciles
    def self.call(rows)
      rated = rows.reject { |row| row.review_count.nil? }
      attack = deciles(rated.to_h { |row| [ row.id, row.review_count ] })
      defence = deciles(rated.to_h { |row| [ row.id, row.rating ] })
      rated.to_h { |row| [ row.id, [ attack.fetch(row.id), (defence.fetch(row.id) / 2.0).ceil ] ] }
    end

    def self.deciles(values)
      total = values.size
      sorted = values.values.sort
      middle = sorted.each_with_index.group_by(&:first).transform_values { |pairs| pairs.sum(&:last) / pairs.size.to_f }
      values.transform_values { |value| [ (middle.fetch(value) * 10 / total).floor + 1, 10 ].min }
    end
    private_class_method :deciles
  end
end
