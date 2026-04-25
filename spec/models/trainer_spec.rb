# frozen_string_literal: true

require "rails_helper"

RSpec.describe Trainer do
  def create_trainer(name: "Ash")
    Trainer.create!(name: name)
  end

  describe "associations" do
    it "auto-creates a Roster on creation" do
      trainer = create_trainer
      expect(trainer.roster).to be_a(Roster)
      expect(trainer.roster).to be_persisted
    end

    it "cascade-deletes the Roster when the Trainer is destroyed" do
      trainer = create_trainer
      roster_id = trainer.roster.id
      trainer.destroy!
      expect(Roster.exists?(roster_id)).to be false
    end
  end

  describe "validations" do
    it "requires a name" do
      expect { Trainer.create!(name: "") }.to raise_error(ActiveRecord::RecordInvalid)
    end
  end

  describe ".search_by_name" do
    before do
      create_trainer(name: "Ash Ketchum")
      create_trainer(name: "Misty")
    end

    it "returns all when blank" do
      expect(Trainer.search_by_name(nil).count).to eq(2)
    end

    it "filters by partial match" do
      expect(Trainer.search_by_name("Ketchum").map(&:name)).to eq([ "Ash Ketchum" ])
    end
  end

  describe ".apply_sort" do
    before do
      create_trainer(name: "Zebra")
      create_trainer(name: "Alpha")
    end

    it "sorts by name ASC" do
      expect(Trainer.apply_sort("name", "ASC").map(&:name)).to eq(%w[Alpha Zebra])
    end

    it "sorts by name DESC" do
      expect(Trainer.apply_sort("name", "DESC").map(&:name)).to eq(%w[Zebra Alpha])
    end

    it "falls back to id ASC for unknown fields" do
      result = Trainer.apply_sort("unknown", "ASC")
      expect(result.first.name).to eq("Zebra")
    end
  end
end
