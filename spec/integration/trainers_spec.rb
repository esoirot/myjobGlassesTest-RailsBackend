require "swagger_helper"

RSpec.describe "GET /api/v1/trainers/top_stats.csv", type: :request do
  def make_base(attrs = {})
    defaults = {
      poke_id:    1,
      name:       "bulbasaur",
      slug:       "bulbasaur",
      weight:     69,
      height:     7,
      image_url:  "https://example.com/bulbasaur.png",
      stats:      [
        { "stat" => { "name" => "hp" },     "base_stat" => 45 },
        { "stat" => { "name" => "attack" }, "base_stat" => 49 }
      ],
      types:      [ { "type" => { "name" => "grass" } } ],
      type_names: "grass"
    }
    PokemonBase.create!(defaults.merge(attrs))
  end

  path "/api/v1/trainers/top_stats" do
    get "Export top trainers by total roster stats as CSV" do
      tags        "Trainers"
      produces    "text/csv"
      description "Returns trainers sorted by total computed roster stats (highest first). " \
                  "One row per roster member per trainer. " \
                  "Columns: Trainer, Trainer Total Stats, Pokémon Name, Nickname, Level, Pokémon Stats Sum."

      parameter name: :limit, in: :query, type: :integer, required: false,
                description: "Maximum number of trainers to include (default: all)"

      response "200", "CSV attachment" do
        schema type: :string, format: :binary

        let(:limit) { nil }

        before do
          base_a = make_base(poke_id: 1, name: "bulbasaur",  slug: "bulbasaur",
                             stats: [ { "stat" => { "name" => "hp" }, "base_stat" => 45 },
                                      { "stat" => { "name" => "attack" }, "base_stat" => 49 } ])
          base_b = make_base(poke_id: 4, name: "charmander", slug: "charmander",
                             stats: [ { "stat" => { "name" => "hp" }, "base_stat" => 39 },
                                      { "stat" => { "name" => "attack" }, "base_stat" => 52 } ])
          trainer_a = Trainer.create!(name: "Ash")
          trainer_b = Trainer.create!(name: "Gary")
          trainer_a.roster.add_pokemon(PokemonInstance.create!(pokemon_base: base_a, level: 5,  nickname: "Bulby"))
          trainer_b.roster.add_pokemon(PokemonInstance.create!(pokemon_base: base_b, level: 10, nickname: "Charmy"))
        end

        run_test! do |response|
          expect(response.content_type).to include("text/csv")
          expect(response.headers["Content-Disposition"]).to include("best-trainers.csv")

          rows = CSV.parse(response.body, headers: true)
          expect(rows.headers).to eq([ "Trainer", "Trainer Total Stats", "Pokémon Name", "Nickname", "Level", "Pokémon Stats Sum" ])
          expect(rows.size).to be >= 2

          # First row should be the trainer with higher computed stats (Gary at level 10)
          expect(rows[0]["Trainer"]).to eq("Gary")
          expect(rows[0]["Pokémon Name"]).to eq("charmander")
          expect(rows[0]["Nickname"]).to eq("Charmy")
          expect(rows[0]["Level"].to_i).to eq(10)
          expect(rows[0]["Pokémon Stats Sum"].to_i).to be > rows[1]["Pokémon Stats Sum"].to_i
        end
      end

      response "200", "CSV — trainer with empty roster emits a nil-Pokémon row" do
        schema type: :string, format: :binary

        let(:limit) { nil }

        before do
          base = make_base
          t = Trainer.create!(name: "Solo")
          t.roster.add_pokemon(PokemonInstance.create!(pokemon_base: base, level: 1))
          Trainer.create!(name: "Empty")
        end

        run_test! do |response|
          rows = CSV.parse(response.body, headers: true)
          trainer_names = rows.map { |r| r["Trainer"] }.uniq
          # limit parameter was removed from the controller (all trainers are always returned)
          expect(trainer_names).to include("Solo", "Empty")

          empty_row = rows.find { |r| r["Trainer"] == "Empty" }
          expect(empty_row["Pokémon Name"]).to be_nil
          expect(empty_row["Level"]).to be_nil
        end
      end
    end
  end
end
