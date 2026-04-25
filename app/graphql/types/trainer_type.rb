# frozen_string_literal: true

module Types
  class TrainerType < Types::BaseObject
    include Rails.application.routes.url_helpers

    implements Types::NodeType
    description "A Pokémon Trainer with a team Roster"

    field :name,      String,           null: false
    field :image_url, String,           null: true
    field :roster,    Types::RosterType, null: false

    def image_url
      return nil unless object.image.attached?

      rails_blob_url(object.image, only_path: false)
    end
  end
end
