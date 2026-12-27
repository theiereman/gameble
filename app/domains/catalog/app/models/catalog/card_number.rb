module Catalog
  module CardNumber
    def self.label(number) = "##{ActiveSupport::NumberHelper.number_to_delimited(number, delimiter: "\u00A0")}"
  end
end
