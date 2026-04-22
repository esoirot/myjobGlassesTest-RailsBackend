# This file should ensure the existence of records required to run the application in every environment (production,
# development, test). The code here should be idempotent so that it can be executed at any point in every environment.
# The data can then be loaded with the bin/rails db:seed command (or created alongside the database with db:setup).
#
# Example:
#
#   ["Action", "Comedy", "Drama", "Horror"].each do |genre_name|
#     MovieGenre.find_or_create_by!(name: genre_name)
#   end

require 'json'

file_path = Rails.root.join("db", "seeds", "pokemons.json")
pokemons = JSON.parse(File.read(file_path))

PokemonBase.delete_all

time = Time.current

records = pokemons.map do |p|
  {
    poke_id:    p["poke_id"],
    name:       p["name"],
    slug:       p["name"].parameterize,
    weight:     p["weight"],
    image_url:  p["image_url"],
    stats:      p["stats"].to_json,
    types:      p["types"].to_json,
    type_names: p["types"].map { |t| t.dig("type", "name") }.compact.join(","),
    created_at: time,
    updated_at: time
  }
end

PokemonBase.insert_all(records)

puts "Seeded #{records.size} pokémons"
