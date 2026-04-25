# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Mutations::DeleteTrainer" do
  def execute(query_str, variables: {})
    MyJobGlassesTestRailsBackendSchema.execute(query_str, variables: variables)
  end

  let!(:trainer)   { Trainer.create!(name: "Ash") }
  let(:roster_id)  { trainer.roster.id }

  let(:mutation) do
    <<~GQL
      mutation DeleteTrainer($id: ID!) {
        deleteTrainer(input: { id: $id }) { success }
      }
    GQL
  end

  it "deletes the Trainer and cascades to the Roster" do
    result = execute(mutation, variables: { id: trainer.to_gid_param })
    expect(result.dig("data", "deleteTrainer", "success")).to be true
    expect(Trainer.exists?(trainer.id)).to be false
    expect(Roster.exists?(roster_id)).to be false
  end

  it "nullifies roster_id on member PokemonInstances when Trainer is deleted" do
    instance = PokemonInstance.create!(level: 1)
    trainer.roster.add_pokemon(instance)
    execute(mutation, variables: { id: trainer.to_gid_param })
    expect(instance.reload.roster_id).to be_nil
  end

  it "returns an error for an invalid ID" do
    result = execute(mutation, variables: { id: "Z2lkOi8vaW52YWxpZC8xMjM=" })
    expect(result["errors"]).not_to be_nil
  end
end
