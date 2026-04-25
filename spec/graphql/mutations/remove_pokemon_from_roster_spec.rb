# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Mutations::RemovePokemonFromRoster" do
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
      mutation RemovePokemon($rosterId: ID!, $pokemonInstanceId: ID!) {
        removePokemonFromRoster(input: { rosterId: $rosterId, pokemonInstanceId: $pokemonInstanceId }) {
          roster { id memberCount }
        }
      }
    GQL
  end

  it "removes a PokemonInstance from the roster" do
    instance = create_instance
    roster.add_pokemon(instance)

    result = execute(mutation, variables: {
      rosterId: roster.to_gid_param,
      pokemonInstanceId: instance.to_gid_param
    })
    expect(result["errors"]).to be_nil
    expect(result.dig("data", "removePokemonFromRoster", "roster", "memberCount")).to eq(0)
    expect(instance.reload.roster_id).to be_nil
  end

  it "returns an error when the instance is not in the roster" do
    instance = create_instance

    result = execute(mutation, variables: {
      rosterId: roster.to_gid_param,
      pokemonInstanceId: instance.to_gid_param
    })
    expect(result["errors"]).not_to be_nil
    expect(result["errors"].first["message"]).to include("not a member")
  end
end
