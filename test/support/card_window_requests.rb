# A card's window as a link loads it, in its frame of the screen's dialog.
module CardWindowRequests
  def get_card_window(path, headers: {})
    get path, headers: headers.merge("Turbo-Frame" => "card-window")
  end

  # The screen a visit to the address of the window just loaded lands on; the window is loaded again after.
  def screen_behind
    window = request.fullpath
    get window
    assert_response :redirect
    behind = URI(response.location).request_uri
    get_card_window window
    behind
  end
end
