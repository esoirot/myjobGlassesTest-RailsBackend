require "rails_helper"

RSpec.describe PokemonBase do
  def build_pokemon(overrides = {})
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

  describe ".search_by_name" do
    before do
      build_pokemon(poke_id: 1, name: "bulbasaur", slug: "bulbasaur", type_names: "grass,poison")
      build_pokemon(poke_id: 4, name: "charmander", slug: "charmander", type_names: "fire")
    end

    it "returns records matching a substring" do
      expect(PokemonBase.search_by_name("saur").map(&:name)).to contain_exactly("bulbasaur")
    end

    it "is case-insensitive" do
      expect(PokemonBase.search_by_name("CHAR").map(&:name)).to contain_exactly("charmander")
    end

    it "returns all records when blank" do
      expect(PokemonBase.search_by_name(nil).count).to eq(2)
      expect(PokemonBase.search_by_name("").count).to eq(2)
    end
  end

  describe ".filter_by_type" do
    before do
      build_pokemon(poke_id: 1, name: "bulbasaur", slug: "bulbasaur", type_names: "grass,poison")
      build_pokemon(poke_id: 4, name: "charmander", slug: "charmander", type_names: "fire")
    end

    it "returns records matching the type" do
      expect(PokemonBase.filter_by_type("fire").map(&:name)).to contain_exactly("charmander")
    end

    it "matches multi-type pokemon" do
      expect(PokemonBase.filter_by_type("grass").map(&:name)).to contain_exactly("bulbasaur")
    end

    it "returns all records when blank" do
      expect(PokemonBase.filter_by_type(nil).count).to eq(2)
      expect(PokemonBase.filter_by_type("").count).to eq(2)
    end
  end

  describe ".filter_poke_id_gt" do
    before do
      build_pokemon(poke_id: 1, name: "bulbasaur", slug: "bulbasaur")
      build_pokemon(poke_id: 4, name: "charmander", slug: "charmander")
      build_pokemon(poke_id: 7, name: "squirtle",   slug: "squirtle")
    end

    it "returns only Pokémon with pokeId greater than the threshold" do
      expect(PokemonBase.filter_poke_id_gt(3).map(&:name)).to contain_exactly("charmander", "squirtle")
    end

    it "returns all records when blank" do
      expect(PokemonBase.filter_poke_id_gt(nil).count).to eq(3)
      expect(PokemonBase.filter_poke_id_gt("").count).to eq(3)
    end
  end

  describe ".filter_poke_id_lt" do
    before do
      build_pokemon(poke_id: 1, name: "bulbasaur", slug: "bulbasaur")
      build_pokemon(poke_id: 4, name: "charmander", slug: "charmander")
      build_pokemon(poke_id: 7, name: "squirtle",   slug: "squirtle")
    end

    it "returns only Pokémon with pokeId less than the threshold" do
      expect(PokemonBase.filter_poke_id_lt(5).map(&:name)).to contain_exactly("bulbasaur", "charmander")
    end

    it "returns all records when blank" do
      expect(PokemonBase.filter_poke_id_lt(nil).count).to eq(3)
    end
  end

  describe ".filter_poke_id_eq" do
    before do
      build_pokemon(poke_id: 1, name: "bulbasaur",  slug: "bulbasaur")
      build_pokemon(poke_id: 4, name: "charmander", slug: "charmander")
    end

    it "returns only the Pokémon with the exact pokeId" do
      expect(PokemonBase.filter_poke_id_eq(4).map(&:name)).to contain_exactly("charmander")
    end

    it "returns all records when blank" do
      expect(PokemonBase.filter_poke_id_eq(nil).count).to eq(2)
    end
  end

  describe ".apply_sort" do
    before do
      build_pokemon(poke_id: 1, name: "bulbasaur",  slug: "bulbasaur",  weight: 69,  height: 7,
                    stats: [ { "stat" => { "name" => "hp" }, "base_stat" => 45 },
                              { "stat" => { "name" => "speed" }, "base_stat" => 45 } ])
      build_pokemon(poke_id: 4, name: "charmander", slug: "charmander", weight: 85,  height: 6,
                    stats: [ { "stat" => { "name" => "hp" }, "base_stat" => 39 },
                              { "stat" => { "name" => "speed" }, "base_stat" => 65 } ])
      build_pokemon(poke_id: 7, name: "squirtle",   slug: "squirtle",   weight: 90,  height: 5,
                    stats: [ { "stat" => { "name" => "hp" }, "base_stat" => 44 },
                              { "stat" => { "name" => "speed" }, "base_stat" => 43 } ])
    end

    it "sorts by a column ASC" do
      expect(PokemonBase.apply_sort("weight", "ASC").map(&:name)).to eq(%w[bulbasaur charmander squirtle])
    end

    it "sorts by a column DESC" do
      expect(PokemonBase.apply_sort("weight", "DESC").map(&:name)).to eq(%w[squirtle charmander bulbasaur])
    end

    it "sorts by a stat ASC" do
      expect(PokemonBase.apply_sort("hp", "ASC").map(&:name)).to eq(%w[charmander squirtle bulbasaur])
    end

    it "sorts by a stat DESC" do
      expect(PokemonBase.apply_sort("speed", "DESC").map(&:name)).to eq(%w[charmander bulbasaur squirtle])
    end

    it "falls back to poke_id for unknown fields" do
      expect(PokemonBase.apply_sort("unknown", "ASC").map(&:name)).to eq(%w[bulbasaur charmander squirtle])
    end

    it "defaults to poke_id when field is nil" do
      expect(PokemonBase.apply_sort(nil, "ASC").map(&:name)).to eq(%w[bulbasaur charmander squirtle])
    end
  end

  describe "stats attribute" do
    it "round-trips through the database as an Array" do
      pokemon = PokemonBase.find(build_pokemon.id)
      expect(pokemon.stats).to be_an(Array)
      expect(pokemon.stats.first).to include("base_stat" => 45)
    end
  end
end
