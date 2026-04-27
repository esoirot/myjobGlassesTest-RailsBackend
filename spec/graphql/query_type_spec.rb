require "rails_helper"
require "support/query_counter"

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

  include QueryCounter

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
  # topTrainers
  # ---------------------------------------------------------------------------

  describe "topTrainers" do
    def make_stats(hp:, attack:)
      [
        { "stat" => { "name" => "hp" },     "base_stat" => hp },
        { "stat" => { "name" => "attack" }, "base_stat" => attack }
      ]
    end

    let!(:base_a) { create_pokemon(poke_id: 1, name: "bulbasaur",  slug: "bulbasaur",  stats: make_stats(hp: 45, attack: 49)) }
    let!(:base_b) { create_pokemon(poke_id: 4, name: "charmander", slug: "charmander", stats: make_stats(hp: 39, attack: 52)) }

    let!(:trainer_low)  { Trainer.create!(name: "Low")  }
    let!(:trainer_high) { Trainer.create!(name: "High") }

    before do
      # trainer_low: one weak member (total_stats = 45+49 = 94 at level 1)
      PokemonInstance.create!(pokemon_base: base_a, level: 1).tap do |i|
        trainer_low.roster.add_pokemon(i)
      end
      # trainer_high: one stronger member (total_stats = 39+52 = 91) but at level 10
      # level 10 growth on base_b: total_base = 91, hp growth = floor(9*(39/50+91/100)) = floor(9*1.69) = 15
      #   attack growth = floor(9*(52/50+91/100)) = floor(9*1.95) = 17
      # total_stats = (39+15)+(52+17) = 54+69 = 123
      PokemonInstance.create!(pokemon_base: base_b, level: 10).tap do |i|
        trainer_high.roster.add_pokemon(i)
      end
    end

    it "returns trainers sorted by total_roster_stats DESC" do
      result = execute("{ topTrainers { name totalRosterStats } }")
      data = result.dig("data", "topTrainers")
      expect(data.map { |t| t["name"] }).to eq(%w[High Low])
      expect(data[0]["totalRosterStats"]).to be > data[1]["totalRosterStats"]
    end

    it "respects the limit argument" do
      result = execute("{ topTrainers(limit: 1) { name } }")
      expect(result.dig("data", "topTrainers").size).to eq(1)
      expect(result.dig("data", "topTrainers", 0, "name")).to eq("High")
    end

    it "returns totalStats on pokemonInstances" do
      result = execute("{ topTrainers(limit: 1) { roster { pokemonInstances { totalStats } } } }")
      total = result.dig("data", "topTrainers", 0, "roster", "pokemonInstances", 0, "totalStats")
      expect(total).to be_a(Integer)
      expect(total).to be > 0
    end

    it "returns 0 totalRosterStats for a trainer with an empty roster" do
      empty_trainer = Trainer.create!(name: "Empty")
      result = execute("{ topTrainers { name totalRosterStats } }")
      empty_data = result.dig("data", "topTrainers").find { |t| t["name"] == "Empty" }
      expect(empty_data["totalRosterStats"]).to eq(0)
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

    it "rawStats returns the raw base values unchanged while stats returns level-scaled values" do
      result = execute("{ pokemonInstance(id: \"#{gid}\") { stats { name baseStat } rawStats { name baseStat } } }")
      stats     = result.dig("data", "pokemonInstance", "stats")
      raw_stats = result.dig("data", "pokemonInstance", "rawStats")
      hp_computed = stats.find     { |s| s["name"] == "hp" }["baseStat"]
      hp_raw      = raw_stats.find { |s| s["name"] == "hp" }["baseStat"]
      expect(hp_raw).to eq(45)                  # raw = stored base stat from PokemonBase
      expect(hp_computed).to be > hp_raw        # computed grows with level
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

      it "returns empty rawStats when no stats are stored" do
        result = execute("{ pokemonInstance(id: \"#{custom_gid}\") { rawStats { name baseStat } } }")
        expect(result.dig("data", "pokemonInstance", "rawStats")).to eq([])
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

  # ---------------------------------------------------------------------------
  # trainer(id:) — single record
  # ---------------------------------------------------------------------------

  describe "trainer(id:)" do
    let!(:trainer) { Trainer.create!(name: "Ash") }
    let(:gid) { trainer.to_gid_param }

    it "returns the trainer by global ID" do
      result = execute("{ trainer(id: \"#{gid}\") { name } }")
      expect(result.dig("data", "trainer", "name")).to eq("Ash")
    end

    it "returns nil for a non-Trainer global ID" do
      base = create_pokemon(poke_id: 1, name: "bulbasaur", slug: "bulbasaur")
      result = execute("{ trainer(id: \"#{base.to_gid_param}\") { name } }")
      expect(result.dig("data", "trainer")).to be_nil
    end
  end

  # ---------------------------------------------------------------------------
  # trainers connection
  # ---------------------------------------------------------------------------

  describe "trainers connection" do
    let!(:trainer_a) { Trainer.create!(name: "Ash") }
    let!(:trainer_b) { Trainer.create!(name: "Gary") }

    it "returns all trainers" do
      result = execute("{ trainers { nodes { name } } }")
      names = result.dig("data", "trainers", "nodes").map { |t| t["name"] }
      expect(names).to include("Ash", "Gary")
    end

    it "filters by name search" do
      result = execute('{ trainers(search: "Ash") { nodes { name } } }')
      names = result.dig("data", "trainers", "nodes").map { |t| t["name"] }
      expect(names).to contain_exactly("Ash")
    end

    it "sorts by NAME DESC" do
      result = execute("{ trainers(sortBy: NAME, sortDirection: DESC) { nodes { name } } }")
      names = result.dig("data", "trainers", "nodes").map { |t| t["name"] }
      expect(names.first).to eq("Gary")
    end

    it "exposes roster and memberCount" do
      result = execute("{ trainers { nodes { name roster { memberCount } } } }")
      trainer_data = result.dig("data", "trainers", "nodes").find { |t| t["name"] == "Ash" }
      expect(trainer_data["roster"]["memberCount"]).to eq(0)
    end
  end

  # ---------------------------------------------------------------------------
  # Relay node / nodes interface
  # ---------------------------------------------------------------------------

  describe "node(id:) and nodes(ids:)" do
    let!(:base) { create_pokemon(poke_id: 1, name: "bulbasaur", slug: "bulbasaur") }

    it "node returns the correct object by global ID" do
      result = execute(<<~GQL)
        { node(id: "#{base.to_gid_param}") { id ... on PokemonBase { name } } }
      GQL
      expect(result.dig("data", "node", "name")).to eq("bulbasaur")
    end

    it "nodes returns multiple objects by global IDs" do
      base2 = create_pokemon(poke_id: 4, name: "charmander", slug: "charmander")
      ids_arg = [ base.to_gid_param, base2.to_gid_param ].map { |id| "\"#{id}\"" }.join(", ")
      result = execute("{ nodes(ids: [#{ids_arg}]) { id ... on PokemonBase { name } } }")
      names = result.dig("data", "nodes").map { |n| n["name"] }
      expect(names).to contain_exactly("bulbasaur", "charmander")
    end
  end

  # ---------------------------------------------------------------------------
  # PokemonInstanceType — permalink nil branch
  # ---------------------------------------------------------------------------

  describe "PokemonInstanceType#permalink" do
    it "returns nil when the instance has no slug and no base" do
      custom = PokemonInstance.create!(level: 1)
      result = execute("{ pokemonInstance(id: \"#{custom.to_gid_param}\") { permalink } }")
      expect(result.dig("data", "pokemonInstance", "permalink")).to be_nil
    end
  end

  # ---------------------------------------------------------------------------
  # N+1 regression tests
  # ---------------------------------------------------------------------------

  describe "N+1 query prevention" do
    let(:base_stats) do
      [
        { "stat" => { "name" => "hp" },     "base_stat" => 45 },
        { "stat" => { "name" => "attack" }, "base_stat" => 49 }
      ]
    end

    def make_base(n)
      create_pokemon(poke_id: n, name: "pokemon-#{n}", slug: "pokemon-#{n}", stats: base_stats)
    end

    def make_trainer_with_instances(name, base, count: 2)
      trainer = Trainer.create!(name: name)
      count.times { trainer.roster.add_pokemon(PokemonInstance.create!(pokemon_base: base, level: 5)) }
      trainer
    end

    describe "trainers connection" do
      it "does not issue queries proportional to the number of trainers" do
        base = make_base(1)
        3.times { |i| make_trainer_with_instances("Trainer #{i}", base) }

        query = <<~GQL
          { trainers { nodes { name totalRosterStats
              roster { memberCount pokemonInstances { name stats { name baseStat } artworkUrl nickname } }
          } } }
        GQL

        q_count = count_queries { execute(query) }
        # Without fix: 1 + 3 (rosters) + 3 (instances) + 6 (bases) + 6 (artwork checks) ≈ 19+
        # With fix: bounded set of batch queries regardless of N
        expect(q_count).to be <= 12
      end
    end

    describe "pokemonInstances connection" do
      it "does not issue queries proportional to the number of instances" do
        base = make_base(1)
        4.times { PokemonInstance.create!(pokemon_base: base, level: 5) }

        query = "{ pokemonInstances { nodes { name stats { name baseStat } artworkUrl nickname typeNames } } }"

        q_count = count_queries { execute(query) }
        # Without fix: 1 + 4 (bases) + 4 (artwork checks) = 9+
        # With fix: bounded set of batch queries
        expect(q_count).to be <= 8
      end
    end

    describe "topTrainers" do
      it "does not issue queries proportional to the number of trainers" do
        base = make_base(1)
        3.times { |i| make_trainer_with_instances("Top #{i}", base) }

        query = "{ topTrainers { name totalRosterStats roster { memberCount pokemonInstances { name artworkUrl } } } }"

        q_count = count_queries { execute(query) }
        expect(q_count).to be <= 12
      end
    end
  end
end
