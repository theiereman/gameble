module Catalog
  class RefreshCardImage < ApplicationOperation
    def call(card_id:, image_url:)
      step validate(image_url)

      transaction do
        card = step lock_card(card_id)
        if card.image_url == image_url
          :unchanged
        else
          card.update!(image_url:)
          step publish(CardImageRefreshed.new(data: { card_id: card.id }), stream_name: "Catalog::Card$#{card.id}")
          :refreshed
        end
      end
    end

    private

    def validate(image_url)
      uri = URI.parse(image_url) if image_url.is_a?(String)
      uri.is_a?(URI::HTTPS) && uri.host.present? ? Success() : Failure(:invalid_image_url)
    rescue URI::InvalidURIError
      Failure(:invalid_image_url)
    end

    def lock_card(card_id)
      card = Card.lock.find_by(id: card_id)
      card ? Success(card) : Failure(:card_not_found)
    end
  end
end
