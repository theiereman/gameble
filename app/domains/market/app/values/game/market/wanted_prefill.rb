module Game
  module Market
    # The choice each wanted line starts with: an auction at the lowest order's price, which converts every order,
    # and an entrustment only when the stamps cannot be paid or no sale slot is left and the copies fit the cap.
    module WantedPrefill
      Pick = Data.define(:choice, :start)

      def self.call(lines, picked: {}, cap_left:, available:, sale_room:)
        cap = { left: cap_left }
        funds = available
        room = sale_room
        lines.to_h do |line|
          pick = picked[line.ref]
          pick = rule(line, cap, funds, room, pick) unless pick&.choice.present?
          if pick.choice == "auction"
            funds -= line.stamp * line.copies
            room -= line.copies
          else
            funds += fitting(cap, line) * line.value
          end
          [ line.ref, pick ]
        end
      end

      def self.rule(line, cap, funds, room, current)
        refused = line.stamp * line.copies > funds || line.copies > room
        return Pick.new("entrust", "") if refused && line.copies * line.value <= cap[:left]

        start = current&.start.presence || [ opening_price(line), line.minimum ].max.to_s
        Pick.new("auction", start)
      end
      private_class_method :rule

      def self.opening_price(line) = line.backing.min || line.price.average || line.minimum
      private_class_method :opening_price

      def self.fitting(cap, line)
        fits = CapFit.copies([ [ line.ref, line.copies ] ], { line.ref => line.value }, cap[:left]).first
        cap[:left] -= fits * line.value
        fits
      end
      private_class_method :fitting
    end
  end
end
