module ExactViewport
  # A window is larger than the page it shows, by a margin the browser settles on after the resize.
  def viewport(width, height)
    resize_to(width, height)
    eventually("the page should be #{width} by #{height}") do
      inner_width, inner_height = evaluate_script("[window.innerWidth, window.innerHeight]")
      next true if [ inner_width, inner_height ] == [ width, height ]

      window = page.driver.browser.manage.window.size
      resize_to(window.width + width - inner_width, window.height + height - inner_height)
      false
    end
  end

  def assert_no_scroll
    assert_equal [ true, true ], evaluate_script(<<~JS)
      [document.documentElement.scrollHeight <= window.innerHeight, document.documentElement.scrollWidth <= window.innerWidth]
    JS
  end
end
