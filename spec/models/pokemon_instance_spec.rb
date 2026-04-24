require "rails_helper"

RSpec.describe PokemonInstance do
  def build_base(overrides = {})
    PokemonBase.create!(
      poke_id:    overrides.fetch(:poke_id, 1),
      name:       overrides.fetch(:name, "bulbasaur"),
      slug:       overrides.fetch(:slug, "bulbasaur"),
      weight:     overrides.fetch(:weight, 69),
      height:     overrides.fetch(:height, 7),
      image_url:  overrides.fetch(:image_url, "https://example.com/bulbasaur.png"),
      stats:      overrides.fetch(:stats, [ { "stat" => { "name" => "hp" }, "base_stat" => 45 } ]),
      types:      overrides.fetch(:types, [ { "type" => { "name" => "grass" } } ]),
      type_names: overrides.fetch(:type_names, "grass,poison")
    )
  end

  def build_instance(base: nil, **overrides)
    base ||= build_base
    PokemonInstance.create!(pokemon_base: base, **overrides)
  end

  describe "associations" do
    it "belongs to a PokemonBase" do
      expect(build_instance.pokemon_base).to be_a(PokemonBase)
    end

    it "can be created without a PokemonBase (custom)" do
      instance = PokemonInstance.create!(level: 1)
      expect(instance.pokemon_base).to be_nil
    end
  end

  describe "own base fields" do
    it "stores and retrieves name, slug, height, weight, image_url, type_names" do
      instance = PokemonInstance.create!(
        name: "CustomMon", slug: "custommon", height: 10, weight: 100,
        image_url: "https://example.com/custom.png", type_names: "dragon,flying", level: 1
      )
      instance.reload
      expect(instance.name).to       eq("CustomMon")
      expect(instance.slug).to       eq("custommon")
      expect(instance.height).to     eq(10)
      expect(instance.weight).to     eq(100)
      expect(instance.image_url).to  eq("https://example.com/custom.png")
      expect(instance.type_names).to eq("dragon,flying")
    end

    it "stores and retrieves stats as a Ruby Array (serialize :stats)" do
      stats = [ { "stat" => { "name" => "hp" }, "base_stat" => 60 } ]
      instance = PokemonInstance.create!(stats: stats, level: 1)
      expect(instance.reload.stats).to eq(stats)
    end

    it "stores and retrieves types as a Ruby Array (serialize :types)" do
      types = [ { "type" => { "name" => "dragon" } } ]
      instance = PokemonInstance.create!(types: types, level: 1)
      expect(instance.reload.types).to eq(types)
    end

    it "defaults type_names to empty string" do
      instance = PokemonInstance.create!(level: 1)
      expect(instance.type_names).to eq("")
    end
  end

  describe "#custom?" do
    it "returns false when pokemon_base is present" do
      expect(build_instance.custom?).to be false
    end

    it "returns true when pokemon_base_id is nil" do
      expect(PokemonInstance.create!(level: 1).custom?).to be true
    end

    it "returns true even when own fields are set (no base link)" do
      instance = PokemonInstance.create!(name: "CustomMon", level: 1)
      expect(instance.custom?).to be true
    end
  end

  describe "#effective_stats" do
    it "returns own stats when set (even for custom instances)" do
      stats = [ { "stat" => { "name" => "hp" }, "base_stat" => 60 } ]
      instance = PokemonInstance.create!(stats: stats, level: 1)
      expect(instance.effective_stats).to eq(stats)
    end

    it "falls back to pokemon_base stats when own stats are nil" do
      instance = build_instance(level: 1)
      expect(instance.effective_stats).to eq(instance.pokemon_base.stats)
    end

    it "returns [] when neither own stats nor a base are present" do
      instance = PokemonInstance.create!(level: 1)
      expect(instance.effective_stats).to eq([])
    end

    it "uses own empty array when explicitly set (does not fall back to base)" do
      instance = build_instance(stats: [], level: 1)
      expect(instance.effective_stats).to eq([])
    end
  end

  describe "#computed_stats" do
    it "returns [] for custom instances with no own stats" do
      expect(PokemonInstance.create!(level: 5).computed_stats).to eq([])
    end

    it "returns base stats unchanged at level 1" do
      instance = build_instance(level: 1)
      expect(instance.computed_stats.map { |s| s["base_stat"] })
        .to eq(instance.pokemon_base.stats.map { |s| s["base_stat"] })
    end

    it "grows stats correctly at level 2 using the formula" do
      base = build_base(
        poke_id: 99, name: "testmon", slug: "testmon",
        stats: [
          { "stat" => { "name" => "hp" },    "base_stat" => 35 },
          { "stat" => { "name" => "speed" }, "base_stat" => 90 }
        ]
      )
      # total_base = 35 + 90 = 125
      # HP growth    = floor(1 × (35/50 + 125/100)) = floor(0.70 + 1.25) = floor(1.95) = 1 → 36
      # Speed growth = floor(1 × (90/50 + 125/100)) = floor(1.80 + 1.25) = floor(3.05) = 3 → 93
      instance = build_instance(base: base, level: 2)
      computed  = instance.computed_stats
      hp_val    = computed.find { |s| s.dig("stat", "name") == "hp" }["base_stat"]
      speed_val = computed.find { |s| s.dig("stat", "name") == "speed" }["base_stat"]
      expect(hp_val).to eq(36)
      expect(speed_val).to eq(93)
    end

    it "applies growth formula to own stats for custom instances" do
      # total_base = 60 + 40 = 100
      # HP growth    = floor(1 × (60/50 + 100/100)) = floor(1.2 + 1.0) = floor(2.2) = 2 → 62
      # Attack growth = floor(1 × (40/50 + 100/100)) = floor(0.8 + 1.0) = floor(1.8) = 1 → 41
      stats    = [
        { "stat" => { "name" => "hp" },     "base_stat" => 60 },
        { "stat" => { "name" => "attack" }, "base_stat" => 40 }
      ]
      instance = PokemonInstance.create!(stats: stats, level: 2)
      computed = instance.computed_stats
      hp       = computed.find { |s| s.dig("stat", "name") == "hp" }["base_stat"]
      attack   = computed.find { |s| s.dig("stat", "name") == "attack" }["base_stat"]
      expect(hp).to eq(62)
      expect(attack).to eq(41)
    end

    it "stats are never below base values (level 1 is the minimum)" do
      instance  = build_instance(level: 1)
      base_vals = instance.pokemon_base.stats.map { |s| s["base_stat"] }
      comp_vals = instance.computed_stats.map { |s| s["base_stat"] }
      comp_vals.zip(base_vals).each { |c, b| expect(c).to be >= b }
    end

    it "preserves stat name structure so PokemonStatType can resolve correctly" do
      instance = build_instance(level: 3)
      stat = instance.computed_stats.first
      expect(stat.dig("stat", "name")).to be_a(String)
      expect(stat["base_stat"]).to be_a(Integer)
    end
  end

  describe "defaults" do
    it "defaults level to 1 and exp to 0" do
      instance = build_instance
      expect(instance.level).to eq(1)
      expect(instance.exp).to eq(0)
    end

    it "allows nickname to be nil" do
      expect(build_instance.nickname).to be_nil
    end
  end

  describe ".search_by_nickname" do
    let(:base1) { build_base(poke_id: 1, name: "bulbasaur",  slug: "bulbasaur") }
    let(:base2) { build_base(poke_id: 4, name: "charmander", slug: "charmander") }

    before do
      build_instance(base: base1, nickname: "Fluffy")
      build_instance(base: base2, nickname: "Spiky")
    end

    it "matches a partial nickname" do
      expect(PokemonInstance.search_by_nickname("luff").map(&:nickname)).to contain_exactly("Fluffy")
    end

    it "returns all when blank" do
      expect(PokemonInstance.search_by_nickname(nil).count).to eq(2)
      expect(PokemonInstance.search_by_nickname("").count).to eq(2)
    end
  end

  describe ".search_by_base_name" do
    before do
      PokemonInstance.create!(name: "CustomMon", level: 1)
      build_instance(base: build_base(poke_id: 4, name: "charmander", slug: "charmander"), level: 1)
    end

    it "finds instance by own name field" do
      expect(PokemonInstance.search_by_base_name("custom").count).to eq(1)
    end

    it "finds instance by pokemon_base name when own name is nil" do
      expect(PokemonInstance.search_by_base_name("charman").count).to eq(1)
    end

    it "returns all when blank" do
      expect(PokemonInstance.search_by_base_name(nil).count).to eq(2)
      expect(PokemonInstance.search_by_base_name("").count).to eq(2)
    end
  end

  describe ".filter_by_type" do
    before do
      PokemonInstance.create!(type_names: "dragon,flying", name: "DragonMon", level: 1)
      base = build_base(poke_id: 4, name: "charmander", slug: "charmander", type_names: "fire")
      PokemonInstance.create!(pokemon_base: base, level: 1)
    end

    it "finds instance by own type_names" do
      expect(PokemonInstance.filter_by_type("dragon").count).to eq(1)
    end

    it "finds instance by base type_names when own type_names is blank" do
      expect(PokemonInstance.filter_by_type("fire").count).to eq(1)
    end

    it "returns all when blank" do
      expect(PokemonInstance.filter_by_type(nil).count).to eq(2)
      expect(PokemonInstance.filter_by_type("").count).to eq(2)
    end
  end

  describe ".filter_poke_id_gt / filter_poke_id_lt / filter_poke_id_eq" do
    before do
      PokemonInstance.create!(poke_id: 10, level: 1)
      PokemonInstance.create!(poke_id: 20, level: 1)
      build_instance(base: build_base(poke_id: 30, name: "testmon30", slug: "testmon30"), level: 1)
    end

    it "filter_poke_id_gt uses own poke_id and falls back to base poke_id" do
      expect(PokemonInstance.filter_poke_id_gt(15).count).to eq(2)
    end

    it "filter_poke_id_lt filters correctly across own and base poke_ids" do
      expect(PokemonInstance.filter_poke_id_lt(25).count).to eq(2)
    end

    it "filter_poke_id_eq matches exact poke_id on own field" do
      expect(PokemonInstance.filter_poke_id_eq(10).count).to eq(1)
    end

    it "filter_poke_id_eq matches exact poke_id on base field" do
      expect(PokemonInstance.filter_poke_id_eq(30).count).to eq(1)
    end

    it "returns all when blank" do
      expect(PokemonInstance.filter_poke_id_gt(nil).count).to eq(3)
      expect(PokemonInstance.filter_poke_id_lt(nil).count).to eq(3)
      expect(PokemonInstance.filter_poke_id_eq(nil).count).to eq(3)
    end
  end

  describe ".filter_level_gt" do
    before do
      build_instance(base: build_base(poke_id: 1, slug: "bulbasaur"),  level: 5)
      build_instance(base: build_base(poke_id: 4, name: "charmander", slug: "charmander"), level: 10)
      build_instance(base: build_base(poke_id: 7, name: "squirtle",   slug: "squirtle"),   level: 50)
    end

    it "returns only instances with level greater than the threshold" do
      expect(PokemonInstance.filter_level_gt(9).map(&:level)).to contain_exactly(10, 50)
    end

    it "returns all when blank" do
      expect(PokemonInstance.filter_level_gt(nil).count).to eq(3)
    end
  end

  describe ".filter_level_lt" do
    before do
      build_instance(base: build_base(poke_id: 1, slug: "bulbasaur"),  level: 5)
      build_instance(base: build_base(poke_id: 4, name: "charmander", slug: "charmander"), level: 10)
      build_instance(base: build_base(poke_id: 7, name: "squirtle",   slug: "squirtle"),   level: 50)
    end

    it "returns only instances with level less than the threshold" do
      expect(PokemonInstance.filter_level_lt(11).map(&:level)).to contain_exactly(5, 10)
    end

    it "returns all when blank" do
      expect(PokemonInstance.filter_level_lt(nil).count).to eq(3)
    end
  end

  describe ".filter_level_eq" do
    before do
      build_instance(base: build_base(poke_id: 1, slug: "bulbasaur"),  level: 5)
      build_instance(base: build_base(poke_id: 4, name: "charmander", slug: "charmander"), level: 10)
    end

    it "returns only the instance with the exact level" do
      expect(PokemonInstance.filter_level_eq(10).map(&:level)).to contain_exactly(10)
    end

    it "returns all when blank" do
      expect(PokemonInstance.filter_level_eq(nil).count).to eq(2)
    end
  end

  describe ".apply_sort" do
    let(:base1) do
      build_base(poke_id: 1, name: "bulbasaur",  slug: "bulbasaur",  weight: 69,
                 stats: [ { "stat" => { "name" => "hp" }, "base_stat" => 45 } ])
    end
    let(:base2) do
      build_base(poke_id: 4, name: "charmander", slug: "charmander", weight: 85,
                 stats: [ { "stat" => { "name" => "hp" }, "base_stat" => 39 } ])
    end

    before do
      build_instance(base: base1, level: 10, exp: 100, nickname: "Zebra")
      build_instance(base: base2, level: 5,  exp: 200, nickname: "Alpha")
    end

    it "sorts by LEVEL ASC" do
      names = PokemonInstance.apply_sort("level", "ASC").map { |i| i.pokemon_base.name }
      expect(names).to eq(%w[charmander bulbasaur])
    end

    it "sorts by EXP DESC" do
      exps = PokemonInstance.apply_sort("exp", "DESC").map(&:exp)
      expect(exps).to eq([ 200, 100 ])
    end

    it "sorts by NICKNAME ASC" do
      nicks = PokemonInstance.apply_sort("nickname", "ASC").map(&:nickname)
      expect(nicks).to eq(%w[Alpha Zebra])
    end

    it "sorts by base WEIGHT ASC (COALESCE — uses base weight when own weight is nil)" do
      names = PokemonInstance.apply_sort("weight", "ASC").map { |i| i.pokemon_base.name }
      expect(names).to eq(%w[bulbasaur charmander])
    end

    it "sorts by base STAT HP DESC (JSON subquery on COALESCE of instance and base stats)" do
      names = PokemonInstance.apply_sort("hp", "DESC").map { |i| i.pokemon_base.name }
      expect(names).to eq(%w[bulbasaur charmander])
    end

    it "falls back to level ASC for unknown fields" do
      levels = PokemonInstance.apply_sort("unknown", "ASC").map(&:level)
      expect(levels).to eq([ 5, 10 ])
    end

    it "falls back to level ASC when field is nil" do
      levels = PokemonInstance.apply_sort(nil, "ASC").map(&:level)
      expect(levels).to eq([ 5, 10 ])
    end

    context "own field takes priority over base field" do
      let(:base_z) { build_base(poke_id: 99, name: "zzz-pokemon", slug: "zzz", weight: 999) }

      before do
        PokemonInstance.create!(name: "aaa-own", weight: 10, pokemon_base: base_z, level: 1)
        PokemonInstance.create!(name: "bbb-own", weight:  5, level: 1)
      end

      it "sorts by own NAME ASC (not base name)" do
        names = PokemonInstance.apply_sort("name", "ASC").map(&:name)
        expect(names.first(2)).to eq(%w[aaa-own bbb-own])
      end

      it "sorts by own WEIGHT ASC (not base weight)" do
        weights = PokemonInstance.apply_sort("weight", "ASC").map(&:weight)
        expect(weights.first(2)).to eq([ 5, 10 ])
      end
    end
  end
end
