require "rails_helper"

RSpec.describe "Mutations::DeletePokemonInstance" do
  def execute(query_str, variables: {})
    MyJobGlassesTestRailsBackendSchema.execute(query_str, variables: variables)
  end

  let(:base) do
    PokemonBase.create!(
      poke_id: 1, name: "bulbasaur", slug: "bulbasaur",
      weight: 69, height: 7, image_url: "https://example.com/b.png",
      stats: [], types: [], type_names: "grass"
    )
  end
  let!(:instance) { PokemonInstance.create!(pokemon_base: base, level: 5) }
  let(:instance_gid) { instance.to_gid_param }

  let(:mutation) do
    <<~GQL
      mutation DeleteInstance($id: ID!) {
        deletePokemonInstance(input: { id: $id }) {
          success
        }
      }
    GQL
  end

  it "deletes the instance and returns success: true" do
    result = execute(mutation, variables: { id: instance_gid })
    expect(result.dig("data", "deletePokemonInstance", "success")).to be true
    expect(PokemonInstance.exists?(instance.id)).to be false
  end

  it "returns an error for an invalid id" do
    result = execute(mutation, variables: { id: "Z2lkOi8vaW52YWxpZC8xMjM=" })
    expect(result["errors"]).not_to be_nil
  end
end
