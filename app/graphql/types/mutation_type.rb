# frozen_string_literal: true

module Types
  class MutationType < Types::Bases::BaseObject
    field :create_pokemon_instance,         mutation: Mutations::PokemonInstances::CreatePokemonInstance
    field :update_pokemon_instance,         mutation: Mutations::PokemonInstances::UpdatePokemonInstance
    field :delete_pokemon_instance,         mutation: Mutations::PokemonInstances::DeletePokemonInstance
    field :upload_pokemon_instance_artwork, mutation: Mutations::PokemonInstances::UploadPokemonInstanceArtwork

    field :create_trainer,             mutation: Mutations::Trainers::CreateTrainer
    field :update_trainer,             mutation: Mutations::Trainers::UpdateTrainer
    field :delete_trainer,             mutation: Mutations::Trainers::DeleteTrainer
    field :upload_trainer_image,       mutation: Mutations::Trainers::UploadTrainerImage
    field :add_pokemon_to_roster,      mutation: Mutations::Rosters::AddPokemonToRoster
    field :remove_pokemon_from_roster, mutation: Mutations::Rosters::RemovePokemonFromRoster
  end
end
