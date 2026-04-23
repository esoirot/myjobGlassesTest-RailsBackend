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
      height:     7,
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

    it "exposes height" do
      result = execute("{ pokemons(first: 1) { nodes { height } } }")
      expect(result.dig("data", "pokemons", "nodes", 0, "height")).to eq(7)
    end
  end

  describe "pokemons — poke_id filters" do
    before do
      create_pokemon(poke_id: 1,   name: "bulbasaur",  slug: "bulbasaur")
      create_pokemon(poke_id: 4,   name: "charmander", slug: "charmander")
      create_pokemon(poke_id: 7,   name: "squirtle",   slug: "squirtle")
      create_pokemon(poke_id: 152, name: "chikorita",  slug: "chikorita")
    end

    it "filters with pokeIdGt" do
      result  = execute("{ pokemons(pokeIdGt: 4) { nodes { name } } }")
      names   = result.dig("data", "pokemons", "nodes").map { |n| n["name"] }
      expect(names).to contain_exactly("squirtle", "chikorita")
    end

    it "filters with pokeIdLt" do
      result = execute("{ pokemons(pokeIdLt: 7) { nodes { name } } }")
      names  = result.dig("data", "pokemons", "nodes").map { |n| n["name"] }
      expect(names).to contain_exactly("bulbasaur", "charmander")
    end

    it "filters with pokeIdEq" do
      result = execute("{ pokemons(pokeIdEq: 4) { nodes { name } } }")
      names  = result.dig("data", "pokemons", "nodes").map { |n| n["name"] }
      expect(names).to contain_exactly("charmander")
    end

    it "combines pokeIdGt and pokeIdLt as a range" do
      result = execute("{ pokemons(pokeIdGt: 1, pokeIdLt: 10) { nodes { name } } }")
      names  = result.dig("data", "pokemons", "nodes").map { |n| n["name"] }
      expect(names).to contain_exactly("charmander", "squirtle")
    end
  end

  describe "pokemons — sorting" do
    before do
      create_pokemon(poke_id: 1, name: "bulbasaur",  slug: "bulbasaur",  weight: 69,  height: 7,
                     stats: [ { "stat" => { "name" => "hp" }, "base_stat" => 45 } ])
      create_pokemon(poke_id: 4, name: "charmander", slug: "charmander", weight: 85,  height: 6,
                     stats: [ { "stat" => { "name" => "hp" }, "base_stat" => 39 } ])
      create_pokemon(poke_id: 7, name: "squirtle",   slug: "squirtle",   weight: 90,  height: 5,
                     stats: [ { "stat" => { "name" => "hp" }, "base_stat" => 44 } ])
    end

    it "sorts by WEIGHT ASC" do
      result = execute("{ pokemons(sortBy: WEIGHT, sortDirection: ASC) { nodes { name } } }")
      names  = result.dig("data", "pokemons", "nodes").map { |n| n["name"] }
      expect(names).to eq(%w[bulbasaur charmander squirtle])
    end

    it "sorts by WEIGHT DESC" do
      result = execute("{ pokemons(sortBy: WEIGHT, sortDirection: DESC) { nodes { name } } }")
      names  = result.dig("data", "pokemons", "nodes").map { |n| n["name"] }
      expect(names).to eq(%w[squirtle charmander bulbasaur])
    end

    it "sorts by HEIGHT DESC" do
      result = execute("{ pokemons(sortBy: HEIGHT, sortDirection: DESC) { nodes { name } } }")
      names  = result.dig("data", "pokemons", "nodes").map { |n| n["name"] }
      expect(names).to eq(%w[bulbasaur charmander squirtle])
    end

    it "sorts by STAT_HP DESC" do
      result = execute("{ pokemons(sortBy: STAT_HP, sortDirection: DESC) { nodes { name } } }")
      names  = result.dig("data", "pokemons", "nodes").map { |n| n["name"] }
      expect(names).to eq(%w[bulbasaur squirtle charmander])
    end

    it "defaults to POKE_ID ASC when no sort args given" do
      result = execute("{ pokemons { nodes { pokeId } } }")
      ids    = result.dig("data", "pokemons", "nodes").map { |n| n["pokeId"] }
      expect(ids).to eq([ 1, 4, 7 ])
    end
  end
end
