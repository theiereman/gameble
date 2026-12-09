module Game
  module Market
    # The daily cap's rule over entrusted copies in order: a copy that does not fit is skipped and a cheaper one may still pass.
    module CapFit
      def self.copies(lines, values, cap_left)
        lines.map do |key, copies|
          fits = [ copies, cap_left / values.fetch(key) ].min
          cap_left -= fits * values.fetch(key)
          fits
        end
      end
    end
  end
end
