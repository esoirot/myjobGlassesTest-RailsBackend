require "rails_helper"

RSpec.describe "Mutations::CreatePokemonInstance" do
  def execute(query_str, variables: {})
    MyJobGlassesTestRailsBackendSchema.execute(query_str, variables: variables)
  end

  def create_base(overrides = {})
    PokemonBase.create!(
      poke_id:    overrides.fetch(:poke_id, 1),
      name:       overrides.fetch(:name, "bulbasaur"),
      slug:       overrides.fetch(:slug, "bulbasaur"),
      weight:     69, height: 7,
      image_url:  "https://example.com/b.png",
      stats: [ { "stat" => { "name" => "hp" }, "base_stat" => 45 } ],
      types: [], type_names: "grass"
    )
  end

  let(:base) { create_base }
  let(:base_gid) { base.to_gid_param }

  let(:real_mutation) do
    <<~GQL
      mutation CreateInstance($pokemonBaseId: ID, $nickname: String, $level: Int, $exp: Int) {
        createPokemonInstance(input: {
          pokemonBaseId: $pokemonBaseId, nickname: $nickname, level: $level, exp: $exp
        }) {
          pokemonInstance { id level exp nickname name isCustom artworkUrl stats { name baseStat } }
        }
      }
    GQL
  end

  it "creates a PokemonInstance with defaults" do
    result = execute(real_mutation, variables: { pokemonBaseId: base_gid })
    data = result.dig("data", "createPokemonInstance", "pokemonInstance")
    expect(data["level"]).to eq(1)
    expect(data["exp"]).to eq(0)
    expect(data["name"]).to eq("bulbasaur")
    expect(data["isCustom"]).to be false
    expect(PokemonInstance.count).to eq(1)
  end

  it "uses base name as nickname display when no nickname given" do
    result = execute(real_mutation, variables: { pokemonBaseId: base_gid })
    expect(result.dig("data", "createPokemonInstance", "pokemonInstance", "nickname")).to eq("bulbasaur")
  end

  it "creates with a custom nickname and level" do
    result = execute(real_mutation, variables: { pokemonBaseId: base_gid, nickname: "Buddy", level: 15, exp: 500 })
    data = result.dig("data", "createPokemonInstance", "pokemonInstance")
    expect(data["nickname"]).to eq("Buddy")
    expect(data["level"]).to eq(15)
    expect(data["exp"]).to eq(500)
  end

  it "returns computed stats at level 1 equal to base stats" do
    result = execute(real_mutation, variables: { pokemonBaseId: base_gid })
    stats = result.dig("data", "createPokemonInstance", "pokemonInstance", "stats")
    expect(stats.first["baseStat"]).to eq(45)
  end

  it "returns an error for an invalid pokemonBaseId" do
    result = execute(real_mutation, variables: { pokemonBaseId: "Z2lkOi8vaW52YWxpZC8xMjM=" })
    expect(result["errors"]).not_to be_nil
  end

  context "custom instance (no pokemonBaseId)" do
    it "creates a custom instance" do
      result = execute(real_mutation, variables: { nickname: "Origino", level: 5 })
      data = result.dig("data", "createPokemonInstance", "pokemonInstance")
      expect(data["isCustom"]).to be true
      expect(data["name"]).to be_nil
      expect(data["stats"]).to eq([])
      expect(data["artworkUrl"]).to include("/images/default.jpg")
      expect(PokemonInstance.count).to eq(1)
    end

    it "shows 'custom pokémon' as nickname when no nickname given" do
      result = execute(real_mutation, variables: {})
      expect(result.dig("data", "createPokemonInstance", "pokemonInstance", "nickname")).to eq("custom pokémon")
    end
  end

  context "custom instance with own base fields" do
    let(:mutation_with_own_fields) do
      <<~GQL
        mutation CreateCustom(
          $nickname: String
          $level: Int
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
          createPokemonInstance(input: {
            nickname: $nickname
            level: $level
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
              id isCustom nickname name slug pokeId height weight
              artworkUrl typeNames stats { name baseStat } rawStats { name baseStat }
            }
          }
        }
      GQL
    end

    it "creates a fully custom instance with all own fields" do
      result = execute(mutation_with_own_fields, variables: {
        nickname:  "Origino",
        level:     1,
        name:      "CustomMon",
        slug:      "custommon",
        pokeId:    999,
        height:    10,
        weight:    100,
        imageUrl:  "https://example.com/custom.png",
        typeNames: "dragon,flying",
        stats:     [ { statName: "hp", baseStat: 60 } ],
        types:     [ { typeName: "dragon" }, { typeName: "flying" } ]
      })
      data = result.dig("data", "createPokemonInstance", "pokemonInstance")
      expect(data["isCustom"]).to   be true
      expect(data["name"]).to       eq("CustomMon")
      expect(data["slug"]).to       eq("custommon")
      expect(data["pokeId"]).to     eq(1)   # client 999 ignored; auto-assigned as first custom
      expect(data["height"]).to     eq(10)
      expect(data["weight"]).to     eq(100)
      expect(data["artworkUrl"]).to eq("https://example.com/custom.png")
      expect(data["typeNames"]).to  eq(%w[dragon flying])
      expect(data["stats"].first["baseStat"]).to eq(60)
    end

    it "uses own imageUrl as artworkUrl when no custom_artwork is attached" do
      result = execute(mutation_with_own_fields, variables: {
        imageUrl: "https://example.com/my-art.png"
      })
      data = result.dig("data", "createPokemonInstance", "pokemonInstance")
      expect(data["artworkUrl"]).to eq("https://example.com/my-art.png")
    end

    it "falls back to default.jpg when neither imageUrl nor artwork is set" do
      result = execute(mutation_with_own_fields, variables: {})
      data = result.dig("data", "createPokemonInstance", "pokemonInstance")
      expect(data["artworkUrl"]).to include("/images/default.jpg")
    end

    it "applies growth formula to own stats" do
      # hp=60, attack=40, total=100
      # level 2: hp growth = floor(1 × (60/50 + 100/100)) = floor(2.2) = 2 → 62
      result = execute(mutation_with_own_fields, variables: {
        level: 2,
        stats: [ { statName: "hp", baseStat: 60 }, { statName: "attack", baseStat: 40 } ]
      })
      stats = result.dig("data", "createPokemonInstance", "pokemonInstance", "stats")
      hp = stats.find { |s| s["name"] == "hp" }["baseStat"]
      expect(hp).to eq(62)
    end

    it "rawStats returns the raw input values unchanged (not computed)" do
      result = execute(mutation_with_own_fields, variables: {
        level: 2,
        stats: [ { statName: "hp", baseStat: 60 }, { statName: "attack", baseStat: 40 } ]
      })
      raw_stats = result.dig("data", "createPokemonInstance", "pokemonInstance", "rawStats")
      hp_raw = raw_stats.find { |s| s["name"] == "hp" }["baseStat"]
      expect(hp_raw).to eq(60)
    end
  end

  context "poke_id auto-assignment for custom instances" do
    let(:poke_id_mutation) do
      <<~GQL
        mutation CreateCustomPokeId($nickname: String, $pokeId: Int) {
          createPokemonInstance(input: { nickname: $nickname, pokeId: $pokeId }) {
            pokemonInstance { pokeId isCustom }
          }
        }
      GQL
    end

    it "assigns poke_id 1 to the first custom instance" do
      result = execute(poke_id_mutation, variables: { nickname: "First" })
      data = result.dig("data", "createPokemonInstance", "pokemonInstance")
      expect(data["pokeId"]).to eq(1)
      expect(data["isCustom"]).to be true
    end

    it "assigns sequential poke_ids to successive custom instances" do
      execute(poke_id_mutation, variables: { nickname: "First" })
      execute(poke_id_mutation, variables: { nickname: "Second" })
      result = execute(poke_id_mutation, variables: { nickname: "Third" })
      data = result.dig("data", "createPokemonInstance", "pokemonInstance")
      expect(data["pokeId"]).to eq(3)
    end

    it "ignores any client-provided pokeId for custom instances" do
      result = execute(poke_id_mutation, variables: { nickname: "Fake", pokeId: 9999 })
      data = result.dig("data", "createPokemonInstance", "pokemonInstance")
      expect(data["pokeId"]).to eq(1)
    end

    it "does not auto-assign poke_id for base-linked instances" do
      result = execute(
        <<~GQL,
          mutation($pokemonBaseId: ID) {
            createPokemonInstance(input: { pokemonBaseId: $pokemonBaseId }) {
              pokemonInstance { pokeId isCustom }
            }
          }
        GQL
        variables: { pokemonBaseId: base_gid }
      )
      data = result.dig("data", "createPokemonInstance", "pokemonInstance")
      # base-linked instance: own poke_id column nil → falls through to base
      expect(data["pokeId"]).to eq(base.poke_id)
      expect(data["isCustom"]).to be false
    end

    it "custom sequence is independent from base-linked instances" do
      # A base-linked instance with poke_id 50 should not shift the custom sequence
      execute(real_mutation, variables: { pokemonBaseId: base_gid })
      result = execute(poke_id_mutation, variables: { nickname: "First Custom" })
      data = result.dig("data", "createPokemonInstance", "pokemonInstance")
      expect(data["pokeId"]).to eq(1)
    end
  end
end
