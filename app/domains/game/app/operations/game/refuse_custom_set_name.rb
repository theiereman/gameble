module Game
  class RefuseCustomSetName < CustomSetNameDecision
    private

    def decide(custom_set) = custom_set.update!(shared_at: nil, refused_name: custom_set.name)

    def event = CustomSetNameRefused
  end
end
