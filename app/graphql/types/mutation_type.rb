# frozen_string_literal: true

module Types
  class MutationType < Types::BaseObject
    field :create_pokemon_instance,         mutation: Mutations::CreatePokemonInstance
    field :update_pokemon_instance,         mutation: Mutations::UpdatePokemonInstance
    field :delete_pokemon_instance,         mutation: Mutations::DeletePokemonInstance
    field :upload_pokemon_instance_artwork, mutation: Mutations::UploadPokemonInstanceArtwork

    field :create_trainer,             mutation: Mutations::CreateTrainer
    field :update_trainer,             mutation: Mutations::UpdateTrainer
    field :delete_trainer,             mutation: Mutations::DeleteTrainer
    field :upload_trainer_image,       mutation: Mutations::UploadTrainerImage
    field :add_pokemon_to_roster,      mutation: Mutations::AddPokemonToRoster
    field :remove_pokemon_from_roster, mutation: Mutations::RemovePokemonFromRoster
  end
end
