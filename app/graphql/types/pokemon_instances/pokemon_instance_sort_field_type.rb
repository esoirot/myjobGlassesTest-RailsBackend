# frozen_string_literal: true

module Types
  module PokemonInstances
    class PokemonInstanceSortFieldType < Types::Bases::BaseEnum
      description "Fields available for sorting the PokemonInstance list"

      value "POKE_ID",              value: "poke_id",        description: "Sort by Pokédex ID"
      value "NAME",                 value: "name",           description: "Sort alphabetically by name"
      value "WEIGHT",               value: "weight",         description: "Sort by weight (hectograms)"
      value "HEIGHT",               value: "height",         description: "Sort by height (decimetres)"
      value "STAT_HP",              value: "hp",             description: "Sort by base HP"
      value "STAT_ATTACK",          value: "attack",         description: "Sort by base Attack"
      value "STAT_DEFENSE",         value: "defense",        description: "Sort by base Defense"
      value "STAT_SPECIAL_ATTACK",  value: "special-attack", description: "Sort by base Special Attack"
      value "STAT_SPECIAL_DEFENSE", value: "special-defense", description: "Sort by base Special Defense"
      value "STAT_SPEED",           value: "speed",          description: "Sort by base Speed"
      value "LEVEL",                value: "level",          description: "Sort by level"
      value "NICKNAME",             value: "nickname",       description: "Sort alphabetically by nickname"
      value "EXP",                  value: "exp",            description: "Sort by experience points"
    end
  end
end
