# frozen_string_literal: true

require "rails_helper"

RSpec.describe Roster do
  def create_trainer(name: "Ash")
    Trainer.create!(name: name)
  end

  def create_instance
    PokemonInstance.create!(level: 1)
  end

  describe "#add_pokemon" do
    it "adds a PokemonInstance to the roster" do
      roster = create_trainer.roster
      instance = create_instance
      roster.add_pokemon(instance)
      expect(instance.reload.roster_id).to eq(roster.id)
    end

    it "allows exactly 6 members" do
      roster = create_trainer.roster
      6.times { roster.add_pokemon(create_instance) }
      expect(roster.reload.pokemon_instances.count).to eq(6)
    end

    it "raises when the roster is already full" do
      roster = create_trainer.roster
      6.times { roster.add_pokemon(create_instance) }
      expect { roster.add_pokemon(create_instance) }.to raise_error(ActiveRecord::RecordInvalid, /full/)
    end
  end

  describe "#remove_pokemon" do
    it "removes a PokemonInstance from the roster and returns true" do
      roster = create_trainer.roster
      instance = create_instance
      roster.add_pokemon(instance)
      result = roster.remove_pokemon(instance)
      expect(result).to be true
      expect(instance.reload.roster_id).to be_nil
    end

    it "returns false when the instance is not in the roster" do
      roster = create_trainer.roster
      instance = create_instance
      expect(roster.remove_pokemon(instance)).to be false
    end
  end

  describe "dependent: :nullify on pokemon_instances" do
    it "sets roster_id to nil on member instances when roster is destroyed" do
      roster = create_trainer.roster
      instance = create_instance
      roster.add_pokemon(instance)
      roster.destroy!
      expect(instance.reload.roster_id).to be_nil
    end
  end
end
