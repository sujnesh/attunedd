require "rails_helper"

RSpec.describe WorkoutParser::ExerciseMatcher do
  subject(:matcher) { described_class.new }

  describe "#match" do
    it "returns nil for blank input" do
      name, confidence = matcher.match("")
      expect(name).to be_nil
      expect(confidence).to eq(0.0)
    end

    it "matches exact catalog name" do
      name, confidence = matcher.match("Barbell Bench Press")
      expect(name).to eq("Barbell Bench Press")
      expect(confidence).to eq(1.0)
    end

    it "matches case-insensitive catalog name" do
      name, confidence = matcher.match("barbell bench press")
      expect(name).to eq("Barbell Bench Press")
      expect(confidence).to eq(1.0)
    end

    it "resolves common alias 'bench'" do
      name, confidence = matcher.match("bench")
      expect(name).to eq("Barbell Bench Press")
      expect(confidence).to eq(0.95)
    end

    it "resolves alias 'squat'" do
      name, confidence = matcher.match("squat")
      expect(name).to eq("Barbell Back Squat")
      expect(confidence).to eq(0.95)
    end

    it "resolves alias 'dl'" do
      name, confidence = matcher.match("dl")
      expect(name).to eq("Deadlift")
      expect(confidence).to eq(0.95)
    end

    it "resolves alias 'rdl'" do
      name, confidence = matcher.match("rdl")
      expect(name).to eq("Romanian Deadlift")
      expect(confidence).to eq(0.95)
    end

    it "resolves alias 'pullups'" do
      name, confidence = matcher.match("pullups")
      expect(name).to eq("Pull-ups")
      expect(confidence).to eq(0.95)
    end

    it "resolves alias 'bss'" do
      name, confidence = matcher.match("bss")
      expect(name).to eq("Bulgarian Split Squat")
      expect(confidence).to eq(0.95)
    end

    it "returns nil for unknown exercise" do
      name, confidence = matcher.match("zumba twist")
      expect(name).to be_nil
      expect(confidence).to eq(0.0)
    end

    context "with user custom exercises" do
      let(:user) { create(:user) }
      subject(:matcher) { described_class.new(user: user) }

      it "matches user's custom exercise" do
        create(:custom_exercise, user: user, name: "My Special Press")
        name, confidence = matcher.match("my special press")
        expect(name).to eq("My Special Press")
        expect(confidence).to eq(1.0)
      end
    end
  end
end
