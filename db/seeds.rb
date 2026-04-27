require "json"

# =============================================================================
# TEARDOWN — wipe everything in FK-safe order before rebuilding
# =============================================================================
PokemonInstance.delete_all   # remove FK references to bases and rosters first
Trainer.destroy_all          # destroy_all fires dependent: :destroy → cascades to Rosters
PokemonBase.delete_all

# =============================================================================
# POKEMON BASES — load from JSON seed file
# =============================================================================
file_path = Rails.root.join("db", "seeds", "pokemons.json")
pokemons  = JSON.parse(File.read(file_path))

records = pokemons.map do |p|
  {
    poke_id:    p["poke_id"],
    name:       p["name"],
    slug:       p["name"].parameterize,
    weight:     p["weight"],
    height:     p["height"],
    image_url:  p["image_url"],
    stats:      p["stats"],
    types:      p["types"],
    type_names: p["types"].map { |t| t.dig("type", "name") }.compact.join(",")
  }
end

PokemonBase.transaction { records.each { |attrs| PokemonBase.create!(attrs) } }

puts "Seeded #{records.size} pokémon bases"

# =============================================================================
# TRAINERS — 40 trainers, each auto-gets an empty Roster via after_create
# =============================================================================
trainers = (1..40).map do |i|
  Trainer.find_or_create_by!(name: format("Trainer %02d", i))
end

puts "Seeded #{trainers.size} trainers"

# =============================================================================
# REAL POKEMON INSTANCES — one per each of the first 30 PokémonBases
# =============================================================================
bases = PokemonBase.where(poke_id: 1..30).order(:poke_id).to_a

real_instances = bases.each_with_index.map do |base, idx|
  level = (idx * 99.0 / (bases.size - 1)).round + 1
  PokemonInstance.find_or_create_by!(pokemon_base_id: base.id) { |i| i.level = level }
end

puts "Seeded #{real_instances.size} real PokémonInstances (poke_id 1–30)"

# =============================================================================
# CUSTOM POKEMON INSTANCES — chatounoir × 2, grotadgraiss × 4, grifmou × 2
# All stats set to 50. Pass Ruby Array directly — never pre-serialize to String.
# =============================================================================
CUSTOM_STATS = [
  { "stat" => { "name" => "hp"              }, "base_stat" => 50 },
  { "stat" => { "name" => "attack"          }, "base_stat" => 50 },
  { "stat" => { "name" => "defense"         }, "base_stat" => 50 },
  { "stat" => { "name" => "special-attack"  }, "base_stat" => 50 },
  { "stat" => { "name" => "special-defense" }, "base_stat" => 50 },
  { "stat" => { "name" => "speed"           }, "base_stat" => 50 }
].freeze

custom_specs = [
  { name: "chatounoir",   count: 2 },
  { name: "grotadgraiss", count: 4 },
  { name: "grifmou",      count: 2 }
]

custom_instances = []

custom_specs.each do |spec|
  spec[:count].times do
    next_poke_id = PokemonInstance.where(pokemon_base_id: nil).maximum(:poke_id).to_i + 1
    inst = PokemonInstance.find_or_create_by!(
      pokemon_base_id: nil,
      name:            spec[:name],
      poke_id:         next_poke_id
    ) do |i|
      i.stats = CUSTOM_STATS
      i.level = 1
    end
    custom_instances << inst
  end
end

puts "Seeded #{custom_instances.size} custom PokémonInstances " \
     "(#{custom_specs.map { |s| "#{s[:count]} × #{s[:name]}" }.join(", ")})"

# =============================================================================
# ROSTER ASSIGNMENTS
#   Trainer 01: poke_id 1–4 (real[0..3]) + chatounoir #1 + grotadgraiss #1
#   Trainer 02: poke_id 5–8 (real[4..7]) + chatounoir #2 + grotadgraiss #2
#   Trainers 03–40: empty rosters
# =============================================================================
chatousnoirs = custom_instances.select { |i| i.name == "chatounoir"   }
grotadgraiss = custom_instances.select { |i| i.name == "grotadgraiss" }

roster_assignments = [
  [ trainers[0].roster, real_instances[0..3] + [ chatousnoirs[0], grotadgraiss[0] ] ],
  [ trainers[1].roster, real_instances[4..7] + [ chatousnoirs[1], grotadgraiss[1] ] ]
]

roster_assignments.each do |roster, members|
  roster.reload
  members.each do |inst|
    next if inst.roster_id.present?
    next if roster.pokemon_instances.reload.count >= Roster::MAX_MEMBERS
    roster.add_pokemon(inst)
  end
end

# =============================================================================
# SUMMARY
# =============================================================================
puts ""
puts "=== Seed complete ==="
puts "  PokémonBases    : #{PokemonBase.count}"
puts "  Trainers        : #{Trainer.count}"
puts "  PokémonInstances: #{PokemonInstance.count} " \
     "(#{PokemonInstance.where.not(pokemon_base_id: nil).count} real, " \
     "#{PokemonInstance.where(pokemon_base_id: nil).count} custom)"
puts "  Roster 01       : #{trainers[0].roster.reload.pokemon_instances.count}/6 members"
puts "  Roster 02       : #{trainers[1].roster.reload.pokemon_instances.count}/6 members"
puts "  Rosters 03–40   : empty"
