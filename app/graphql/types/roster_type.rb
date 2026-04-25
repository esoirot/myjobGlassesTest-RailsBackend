# frozen_string_literal: true

module Types
  class RosterType < Types::BaseObject
    implements Types::NodeType
    description "A Trainer's team of up to 6 PokémonInstances"

    field :trainer,           Types::TrainerType,           null: false
    field :pokemon_instances, [ Types::PokemonInstanceType ], null: false
    field :member_count,      Integer,                      null: false

    def member_count = object.pokemon_instances.count
  end
end
