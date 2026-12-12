# The draw pool is held per process and outlives the transaction each test rolls back.
module DrawPoolIsolation
  def reset_draw_pool! = Game::DrawPool.reset!
end
