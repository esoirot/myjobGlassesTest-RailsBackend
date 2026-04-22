require "rails_helper"

RSpec.describe PokemonBase do
  def build_pokemon(overrides = {})
    PokemonBase.create!(
      poke_id:    overrides.fetch(:poke_id, 1),
      name:       overrides.fetch(:name, "bulbasaur"),
      slug:       overrides.fetch(:slug, "bulbasaur"),
      weight:     overrides.fetch(:weight, 69),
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

  describe "stats attribute" do
    it "is parsed as an Array, not a raw JSON string" do
      pokemon = build_pokemon
      expect(pokemon.stats).to be_an(Array)
      expect(pokemon.stats.first).to include("base_stat" => 45)
    end
  end
end
