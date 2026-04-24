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

  # ---------------------------------------------------------------------------
  # PokemonInstance queries
  # ---------------------------------------------------------------------------

  describe "pokemonInstance(id:)" do
    let(:base) { create_pokemon(poke_id: 1, name: "bulbasaur", slug: "bulbasaur") }
    let!(:instance) { PokemonInstance.create!(pokemon_base: base, level: 10, nickname: "Bud") }
    let(:gid) { instance.to_gid_param }

    it "returns the PokemonInstance by global ID" do
      result = execute("{ pokemonInstance(id: \"#{gid}\") { level nickname name artworkUrl isCustom } }")
      data = result.dig("data", "pokemonInstance")
      expect(data["level"]).to eq(10)
      expect(data["nickname"]).to eq("Bud")
      expect(data["name"]).to eq("bulbasaur")
      expect(data["artworkUrl"]).to eq("https://example.com/bulbasaur.png")
      expect(data["isCustom"]).to be false
    end

    it "returns nil for an unknown id" do
      result = execute('{ pokemonInstance(id: "Z2lkOi8vaW52YWxpZC8x") { level } }')
      expect(result.dig("data", "pokemonInstance")).to be_nil
    end

    it "returns computed stats greater than base at level 10" do
      result = execute("{ pokemonInstance(id: \"#{gid}\") { stats { name baseStat } } }")
      hp = result.dig("data", "pokemonInstance", "stats").find { |s| s["name"] == "hp" }
      expect(hp["baseStat"]).to be > 45
    end

    context "custom instance (no PokemonBase)" do
      let!(:custom_inst) { PokemonInstance.create!(level: 1, nickname: "Origino") }
      let(:custom_gid) { custom_inst.to_gid_param }

      it "returns isCustom: true, empty stats, and default.jpg artworkUrl" do
        result = execute("{ pokemonInstance(id: \"#{custom_gid}\") { isCustom stats { name baseStat } artworkUrl name } }")
        data = result.dig("data", "pokemonInstance")
        expect(data["isCustom"]).to be true
        expect(data["stats"]).to eq([])
        expect(data["artworkUrl"]).to include("/images/default.jpg")
        expect(data["name"]).to be_nil
      end

      it "shows 'custom pokémon' nickname when no nickname stored and no artwork" do
        result = execute("{ pokemonInstance(id: \"#{PokemonInstance.create!(level: 1).to_gid_param}\") { nickname } }")
        expect(result.dig("data", "pokemonInstance", "nickname")).to eq("custom pokémon")
      end
    end
  end

  describe "pokemonInstances connection" do
    let(:base1) { create_pokemon(poke_id: 1, name: "bulbasaur",  slug: "bulbasaur",  weight: 69, type_names: "grass,poison") }
    let(:base2) { create_pokemon(poke_id: 4, name: "charmander", slug: "charmander", weight: 85, type_names: "fire") }

    before do
      PokemonInstance.create!(pokemon_base: base1, level: 5,  nickname: "Bud",  exp: 100)
      PokemonInstance.create!(pokemon_base: base2, level: 50, nickname: "Char", exp: 9999)
    end

    it "paginates with first" do
      result = execute("{ pokemonInstances(first: 1, sortBy: LEVEL, sortDirection: ASC) { nodes { level } pageInfo { hasNextPage } } }")
      expect(result.dig("data", "pokemonInstances", "nodes", 0, "level")).to eq(5)
      expect(result.dig("data", "pokemonInstances", "pageInfo", "hasNextPage")).to be true
    end

    it "filters by levelGt" do
      result = execute("{ pokemonInstances(levelGt: 10) { nodes { nickname } } }")
      nicks = result.dig("data", "pokemonInstances", "nodes").map { |n| n["nickname"] }
      expect(nicks).to contain_exactly("Char")
    end

    it "filters by levelLt" do
      result = execute("{ pokemonInstances(levelLt: 10) { nodes { nickname } } }")
      nicks = result.dig("data", "pokemonInstances", "nodes").map { |n| n["nickname"] }
      expect(nicks).to contain_exactly("Bud")
    end

    it "filters by levelEq" do
      result = execute("{ pokemonInstances(levelEq: 50) { nodes { nickname } } }")
      nicks = result.dig("data", "pokemonInstances", "nodes").map { |n| n["nickname"] }
      expect(nicks).to contain_exactly("Char")
    end

    it "filters by nickname (partial match)" do
      result = execute('{ pokemonInstances(nickname: "Bu") { nodes { nickname } } }')
      nicks = result.dig("data", "pokemonInstances", "nodes").map { |n| n["nickname"] }
      expect(nicks).to contain_exactly("Bud")
    end

    it "filters by base Pokémon name via search" do
      result = execute('{ pokemonInstances(search: "char") { nodes { name } } }')
      names = result.dig("data", "pokemonInstances", "nodes").map { |n| n["name"] }
      expect(names).to contain_exactly("charmander")
    end

    it "filters by pokemon type via PokemonBase join" do
      result = execute('{ pokemonInstances(pokemonType: "fire") { nodes { name } } }')
      names = result.dig("data", "pokemonInstances", "nodes").map { |n| n["name"] }
      expect(names).to contain_exactly("charmander")
    end

    it "sorts by EXP DESC" do
      result = execute("{ pokemonInstances(sortBy: EXP, sortDirection: DESC) { nodes { exp } } }")
      exps = result.dig("data", "pokemonInstances", "nodes").map { |n| n["exp"] }
      expect(exps).to eq([ 9999, 100 ])
    end

    it "sorts by base WEIGHT ASC via JOIN" do
      result = execute("{ pokemonInstances(sortBy: WEIGHT, sortDirection: ASC) { nodes { name } } }")
      names = result.dig("data", "pokemonInstances", "nodes").map { |n| n["name"] }
      expect(names).to eq(%w[bulbasaur charmander])
    end

    context "custom instances with own fields" do
      before do
        PokemonInstance.create!(name: "CustomMon", type_names: "dragon,flying",
                                image_url: "https://example.com/own.png", level: 1, nickname: "Custom")
      end

      it "includes custom instances in the list (no hard inner join)" do
        result = execute("{ pokemonInstances { nodes { nickname isCustom } } }")
        nicks = result.dig("data", "pokemonInstances", "nodes").map { |n| n["nickname"] }
        expect(nicks).to include("Custom")
        custom_node = result.dig("data", "pokemonInstances", "nodes").find { |n| n["nickname"] == "Custom" }
        expect(custom_node["isCustom"]).to be true
      end

      it "filters by own name via search" do
        result = execute('{ pokemonInstances(search: "custom") { nodes { name } } }')
        names = result.dig("data", "pokemonInstances", "nodes").map { |n| n["name"] }
        expect(names).to contain_exactly("CustomMon")
      end

      it "filters by own type_names via pokemonType" do
        result = execute('{ pokemonInstances(pokemonType: "dragon") { nodes { name } } }')
        names = result.dig("data", "pokemonInstances", "nodes").map { |n| n["name"] }
        expect(names).to contain_exactly("CustomMon")
      end

      it "returns own imageUrl as artworkUrl" do
        inst = PokemonInstance.find_by(name: "CustomMon")
        result = execute("{ pokemonInstance(id: \"#{inst.to_gid_param}\") { artworkUrl } }")
        expect(result.dig("data", "pokemonInstance", "artworkUrl"))
          .to eq("https://example.com/own.png")
      end
    end
  end
end
