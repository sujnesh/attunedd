module WorkoutParser
  Result = Data.define(:exercise, :sets, :unit, :confidence, :layer, :raw_input) do
    def valid?
      confidence >= 0.75 && sets.any? && sets.all? { |s| s.reps&.positive? }
    end
  end
end
