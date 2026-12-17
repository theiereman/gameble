module AveragePriceHelper
  def sold_price(price) = (price unless price.nil? || price.no_sale?)

  def average_price_basis(price)
    t("average_price.basis", count: price.sales_used) unless price.nil? || price.no_sale?
  end

  def average_price_words(price, flag_few_sales: true)
    return if price.nil?
    return t("average_price.words.no_sale") if price.no_sale?

    amount = picoins_label(price.average)
    return t("average_price.words.few_sales", amount:) if flag_few_sales && price.few_sales?

    t("average_price.words.priced", amount:)
  end
end
