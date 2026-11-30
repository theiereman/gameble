# Reads the trade picker's index of a side from the page: each card a hash named by TradesHelper::PICK_ROW.
module TradePickerIndex
  def picker_index(side)
    script = css_select("script[type='application/json'][data-trade-board-target=index][data-side=#{side}]").sole
    JSON.parse(script.text).map { TradesHelper::PICK_ROW.zip(it).to_h }
  end

  def picker_card(side, key)
    picker_index(side).find { it[:key] == key } || flunk("#{key} is not in the #{side} side's index")
  end
end
