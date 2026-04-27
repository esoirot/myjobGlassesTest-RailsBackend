require "rails_helper"
require "tempfile"

RSpec.describe "Mutations::UpdatePokemonInstance" do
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
  let!(:instance) { PokemonInstance.create!(pokemon_base: base, level: 5, exp: 100, nickname: "Old") }
  let(:instance_gid) { instance.to_gid_param }

  let(:mutation) do
    <<~GQL
      mutation UpdateInstance($id: ID!, $nickname: String, $level: Int, $exp: Int) {
        updatePokemonInstance(input: { id: $id, nickname: $nickname, level: $level, exp: $exp }) {
          pokemonInstance { level exp nickname }
        }
      }
    GQL
  end

  let(:full_mutation) do
    <<~GQL
      mutation UpdateFull(
        $id: ID!
        $name: String
        $slug: String
        $pokeId: Int
        $height: Int
        $weight: Int
        $imageUrl: String
        $typeNames: String
        $stats: [StatInput!]
        $types: [TypeInput!]
      ) {
        updatePokemonInstance(input: {
          id: $id
          name: $name
          slug: $slug
          pokeId: $pokeId
          height: $height
          weight: $weight
          imageUrl: $imageUrl
          typeNames: $typeNames
          stats: $stats
          types: $types
        }) {
          pokemonInstance {
            name slug pokeId height weight artworkUrl typeNames
            stats { name baseStat }
            rawStats { name baseStat }
          }
        }
      }
    GQL
  end

  it "updates only the provided fields" do
    result = execute(mutation, variables: { id: instance_gid, nickname: "New" })
    data = result.dig("data", "updatePokemonInstance", "pokemonInstance")
    expect(data["nickname"]).to eq("New")
    expect(data["level"]).to eq(5)
    expect(data["exp"]).to eq(100)
  end

  it "updates level and exp independently" do
    result = execute(mutation, variables: { id: instance_gid, level: 99, exp: 9999 })
    data = result.dig("data", "updatePokemonInstance", "pokemonInstance")
    expect(data["level"]).to eq(99)
    expect(data["exp"]).to eq(9999)
    expect(data["nickname"]).to eq("Old")
  end

  it "clears nickname display when set to blank" do
    result = execute(mutation, variables: { id: instance_gid, nickname: "" })
    expect(result.dig("data", "updatePokemonInstance", "pokemonInstance", "nickname")).to eq("bulbasaur")
  end

  it "returns an error for an invalid id" do
    result = execute(mutation, variables: { id: "Z2lkOi8vaW52YWxpZC8xMjM=" })
    expect(result["errors"]).not_to be_nil
  end

  it "returns an error when the instance no longer exists" do
    ghost = PokemonInstance.create!(level: 1)
    gid   = ghost.to_gid_param
    ghost.delete

    result = execute(mutation, variables: { id: gid, nickname: "Ghost" })
    expect(result["errors"]).not_to be_nil
    expect(result["errors"].first["message"]).to include("not found")
  end

  context "updating own base fields" do
    it "sets own name, slug, pokeId, height, weight" do
      result = execute(full_mutation, variables: {
        id:     instance_gid,
        name:   "Renamed",
        slug:   "renamed",
        pokeId: 99,
        height: 20,
        weight: 200
      })
      data = result.dig("data", "updatePokemonInstance", "pokemonInstance")
      expect(data["name"]).to   eq("Renamed")
      expect(data["slug"]).to   eq("renamed")
      expect(data["pokeId"]).to eq(99)
      expect(data["height"]).to eq(20)
      expect(data["weight"]).to eq(200)
    end

    it "own name takes priority over base name" do
      result = execute(full_mutation, variables: { id: instance_gid, name: "Override" })
      expect(result.dig("data", "updatePokemonInstance", "pokemonInstance", "name")).to eq("Override")
    end

    it "sets own imageUrl and returns it as artworkUrl" do
      result = execute(full_mutation, variables: {
        id:       instance_gid,
        imageUrl: "https://example.com/new.png"
      })
      expect(result.dig("data", "updatePokemonInstance", "pokemonInstance", "artworkUrl"))
        .to eq("https://example.com/new.png")
    end

    it "own imageUrl takes priority over base image_url" do
      result = execute(full_mutation, variables: {
        id:       instance_gid,
        imageUrl: "https://example.com/override.png"
      })
      data = result.dig("data", "updatePokemonInstance", "pokemonInstance")
      expect(data["artworkUrl"]).to eq("https://example.com/override.png")
    end

    it "sets own type_names and returns them as an array" do
      result = execute(full_mutation, variables: { id: instance_gid, typeNames: "fire,flying" })
      expect(result.dig("data", "updatePokemonInstance", "pokemonInstance", "typeNames"))
        .to eq(%w[fire flying])
    end

    it "sets own stats and returns computed values" do
      result = execute(full_mutation, variables: {
        id:    instance_gid,
        stats: [ { statName: "hp", baseStat: 80 } ]
      })
      stats = result.dig("data", "updatePokemonInstance", "pokemonInstance", "stats")
      expect(stats.first["baseStat"]).to be >= 80
    end

    it "rawStats returns the raw base values as stored (not computed)" do
      result = execute(full_mutation, variables: {
        id:    instance_gid,
        stats: [ { statName: "hp", baseStat: 80 } ]
      })
      raw_stats = result.dig("data", "updatePokemonInstance", "pokemonInstance", "rawStats")
      expect(raw_stats.first["baseStat"]).to eq(80)
    end
  end

  context "clearCustomArtwork" do
    let(:clear_mutation) do
      <<~GQL
        mutation ClearArtwork($id: ID!, $clearCustomArtwork: Boolean) {
          updatePokemonInstance(input: { id: $id, clearCustomArtwork: $clearCustomArtwork }) {
            pokemonInstance { artworkUrl }
          }
        }
      GQL
    end

    def attach_png(inst)
      tempfile = Tempfile.new([ "art", ".png" ])
      tempfile.write("\x89PNG\r\n")
      tempfile.rewind
      inst.custom_artwork.attach(
        io:           tempfile,
        filename:     "art.png",
        content_type: "image/png"
      )
    end

    it "purges attached artwork and clears image_url, falling back to base image_url" do
      attach_png(instance)
      instance.update!(image_url: "https://example.com/own.png")
      expect(instance.custom_artwork.attached?).to be true

      result = execute(clear_mutation, variables: { id: instance_gid, clearCustomArtwork: true })
      data = result.dig("data", "updatePokemonInstance", "pokemonInstance")

      # artworkUrl must now fall back to base image_url (step 3), not own image_url (step 2)
      expect(data["artworkUrl"]).to eq("https://example.com/b.png")
      expect(instance.reload.custom_artwork.attached?).to be false
      expect(instance.reload.image_url).to be_nil
    end

    it "falls back to default.jpg when no base is linked after clearing" do
      custom = PokemonInstance.create!(level: 1, image_url: "https://example.com/own.png")
      attach_png(custom)

      result = execute(clear_mutation, variables: { id: custom.to_gid_param, clearCustomArtwork: true })
      data = result.dig("data", "updatePokemonInstance", "pokemonInstance")

      expect(data["artworkUrl"]).to include("/images/default.jpg")
    end

    it "is a no-op when no artwork is attached (does not raise)" do
      expect(instance.custom_artwork.attached?).to be false
      result = execute(clear_mutation, variables: { id: instance_gid, clearCustomArtwork: true })
      expect(result["errors"]).to be_nil
    end

    it "does not clear artwork when clearCustomArtwork is false (default)" do
      attach_png(instance)
      result = execute(clear_mutation, variables: { id: instance_gid, clearCustomArtwork: false })
      expect(result["errors"]).to be_nil
      expect(instance.reload.custom_artwork.attached?).to be true
    end

    it "can be combined with other field updates in the same call" do
      attach_png(instance)
      result = execute(
        <<~GQL,
          mutation($id: ID!, $level: Int, $clearCustomArtwork: Boolean) {
            updatePokemonInstance(input: { id: $id, level: $level, clearCustomArtwork: $clearCustomArtwork }) {
              pokemonInstance { level artworkUrl }
            }
          }
        GQL
        variables: { id: instance_gid, level: 99, clearCustomArtwork: true }
      )
      data = result.dig("data", "updatePokemonInstance", "pokemonInstance")
      expect(data["level"]).to eq(99)
      expect(instance.reload.custom_artwork.attached?).to be false
    end
  end
end
