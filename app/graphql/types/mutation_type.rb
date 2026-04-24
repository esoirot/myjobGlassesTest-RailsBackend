# frozen_string_literal: true

module Types
  class MutationType < Types::BaseObject
    field :create_pokemon_instance,         mutation: Mutations::CreatePokemonInstance
    field :update_pokemon_instance,         mutation: Mutations::UpdatePokemonInstance
    field :delete_pokemon_instance,         mutation: Mutations::DeletePokemonInstance
    field :upload_pokemon_instance_artwork, mutation: Mutations::UploadPokemonInstanceArtwork
  end
end
