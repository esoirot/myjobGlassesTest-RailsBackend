require "rails_helper"

RSpec.describe "GraphQL QueryType" do
  def execute(query_str, variables: {})
    MyJobGlassesTestRailsBackendSchema.execute(query_str, variables: variables)
  end

  def create_pokemon(attrs = {})
    defaults = {
      poke_id:    1,
      name:       "bulbasaur",
      slug:       "bulbasaur",
      weight:     69,
      image_url:  "https://example.com/bulbasaur.png",
      stats:      [ { "stat" => { "name" => "hp" }, "base_stat" => 45 } ],
      types:      [ { "type" => { "name" => "grass" } }, { "type" => { "name" => "poison" } } ],
      type_names: "grass,poison"
    }
    PokemonBase.create!(defaults.merge(attrs))
  end

  describe "pokemon(slug:)" do
    it "returns the matching Pokémon" do
      create_pokemon
      result = execute("{ pokemon(slug: \"bulbasaur\") { name slug permalink } }")
      data = result.dig("data", "pokemon")
      expect(data).to include("name" => "bulbasaur", "slug" => "bulbasaur", "permalink" => "/pokemon/bulbasaur")
    end

    it "returns null for an unknown slug" do
      result = execute("{ pokemon(slug: \"unknown-xyz\") { name } }")
      expect(result.dig("data", "pokemon")).to be_nil
    end
  end

  describe "pokemons connection" do
    before do
      create_pokemon(poke_id: 1, name: "bulbasaur",  slug: "bulbasaur",  type_names: "grass,poison")
      create_pokemon(poke_id: 4, name: "charmander", slug: "charmander", type_names: "fire")
      create_pokemon(poke_id: 7, name: "squirtle",   slug: "squirtle",   type_names: "water")
    end

    it "paginates with first" do
      result = execute("{ pokemons(first: 2) { nodes { name } pageInfo { hasNextPage } } }")
      nodes = result.dig("data", "pokemons", "nodes")
      expect(nodes.map { |n| n["name"] }).to eq(%w[bulbasaur charmander])
      expect(result.dig("data", "pokemons", "pageInfo", "hasNextPage")).to be true
    end

    it "paginates with after cursor" do
      first_result = execute("{ pokemons(first: 1) { pageInfo { endCursor } } }")
      cursor = first_result.dig("data", "pokemons", "pageInfo", "endCursor")

      result = execute("{ pokemons(first: 1, after: \"#{cursor}\") { nodes { name } } }")
      expect(result.dig("data", "pokemons", "nodes", 0, "name")).to eq("charmander")
    end

    it "filters by name search" do
      result = execute("{ pokemons(search: \"saur\") { nodes { name } } }")
      names = result.dig("data", "pokemons", "nodes").map { |n| n["name"] }
      expect(names).to contain_exactly("bulbasaur")
    end

    it "filters by pokemon type" do
      result = execute("{ pokemons(pokemonType: \"fire\") { nodes { name } } }")
      names = result.dig("data", "pokemons", "nodes").map { |n| n["name"] }
      expect(names).to contain_exactly("charmander")
    end

    it "exposes typeNames as an array" do
      result = execute("{ pokemons(first: 1) { nodes { typeNames } } }")
      type_names = result.dig("data", "pokemons", "nodes", 0, "typeNames")
      expect(type_names).to eq(%w[grass poison])
    end

    it "exposes stats with name and baseStat" do
      result = execute("{ pokemons(first: 1) { nodes { stats { name baseStat } } } }")
      stats = result.dig("data", "pokemons", "nodes", 0, "stats")
      expect(stats.first).to include("name" => "hp", "baseStat" => 45)
    end
  end
end
