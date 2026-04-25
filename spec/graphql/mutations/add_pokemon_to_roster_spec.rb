# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Mutations::AddPokemonToRoster" do
  def execute(query_str, variables: {})
    MyJobGlassesTestRailsBackendSchema.execute(query_str, variables: variables)
  end

  def create_instance
    PokemonInstance.create!(level: 1)
  end

  let!(:trainer) { Trainer.create!(name: "Ash") }
  let(:roster)   { trainer.roster }

  let(:mutation) do
    <<~GQL
      mutation AddPokemon($rosterId: ID!, $pokemonInstanceId: ID!) {
        addPokemonToRoster(input: { rosterId: $rosterId, pokemonInstanceId: $pokemonInstanceId }) {
          roster { id memberCount pokemonInstances { id } }
        }
      }
    GQL
  end

  it "adds a PokemonInstance to the roster" do
    instance = create_instance
    result = execute(mutation, variables: {
      rosterId: roster.to_gid_param,
      pokemonInstanceId: instance.to_gid_param
    })
    expect(result["errors"]).to be_nil
    data = result.dig("data", "addPokemonToRoster", "roster")
    expect(data["memberCount"]).to eq(1)
    expect(data["pokemonInstances"].length).to eq(1)
  end

  it "returns an error when the roster is full" do
    6.times { roster.add_pokemon(create_instance) }
    result = execute(mutation, variables: {
      rosterId: roster.to_gid_param,
      pokemonInstanceId: create_instance.to_gid_param
    })
    expect(result["errors"]).not_to be_nil
    expect(result["errors"].first["message"]).to include("full")
  end

  it "returns an error when the PokemonInstance already belongs to a Roster" do
    other_trainer = Trainer.create!(name: "Misty")
    instance = create_instance
    other_trainer.roster.add_pokemon(instance)

    result = execute(mutation, variables: {
      rosterId: roster.to_gid_param,
      pokemonInstanceId: instance.to_gid_param
    })
    expect(result["errors"]).not_to be_nil
    expect(result["errors"].first["message"]).to include("already belongs")
  end

  it "returns an error for an invalid rosterId" do
    result = execute(mutation, variables: {
      rosterId: "Z2lkOi8vaW52YWxpZC8xMjM=",
      pokemonInstanceId: create_instance.to_gid_param
    })
    expect(result["errors"]).not_to be_nil
  end
end
