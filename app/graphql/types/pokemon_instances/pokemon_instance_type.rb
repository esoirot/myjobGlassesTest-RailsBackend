# frozen_string_literal: true

module Types
  module PokemonInstances
    class PokemonInstanceType < Types::Bases::BaseObject
      include Rails.application.routes.url_helpers

      implements Types::NodeType
      description "A user-owned Pokémon instance"

      # These fields resolve from the instance's own columns first, then fall back to the linked PokemonBase.
      field :poke_id,    Integer, null: true
      field :name,       String,  null: true
      field :slug,       String,  null: true
      field :weight,     Integer, null: true
      field :height,     Integer, null: true
      field :permalink,  String,  null: true

      # Always non-null (empty array when neither own nor base data is available)
      field :stats,      [ Types::PokemonBases::PokemonStatType ], null: false
      field :raw_stats,  [ Types::PokemonBases::PokemonStatType ], null: false, description: "Raw base stats as stored (before level-based computation)"
      field :type_names, [ String ],                 null: false

      # Own instance fields
      field :nickname,     String,  null: false
      field :level,        Integer, null: false
      field :exp,          Integer, null: false
      field :is_custom,    Boolean, null: false
      field :artwork_url,  String,  null: false
      field :total_stats,  Integer, null: false, description: "Sum of all computed stat values at current level"

      def poke_id   = object.poke_id   || object.pokemon_base&.poke_id
      def name      = object.name      || object.pokemon_base&.name
      def slug      = object.slug      || object.pokemon_base&.slug
      def weight    = object.weight    || object.pokemon_base&.weight
      def height    = object.height    || object.pokemon_base&.height

      def permalink
        s = object.slug || object.pokemon_base&.slug
        s ? "/pokemon/#{s}" : nil
      end

      def type_names
        own = object.type_names
        if own.present?
          own.split(",")
        elsif object.pokemon_base
          object.pokemon_base.type_names.split(",")
        else
          []
        end
      end

      def is_custom   = object.custom?
      def total_stats = object.total_stats

      # Computed stats at current level; uses own stats if set, else base stats, else []
      def stats = object.computed_stats

      # Raw base stats before level computation; uses own stats if set, else base stats, else []
      def raw_stats = object.effective_stats

      # Nickname display: stored value → "custom pokémon" if artwork attached → base name → "custom pokémon"
      def nickname
        return object.nickname if object.nickname.present?
        object.custom_artwork.attached? ? "custom pokémon" : (object.pokemon_base&.name || "custom pokémon")
      end

      # Artwork priority: custom upload → own image_url → base image_url → local default.jpg
      def artwork_url
        if object.custom_artwork.attached?
          rails_blob_url(object.custom_artwork, only_path: false)
        elsif object.image_url.present?
          object.image_url
        elsif object.pokemon_base
          object.pokemon_base.image_url
        else
          opts = Rails.application.routes.default_url_options
          port = opts[:port]
          base = port ? "http://#{opts[:host]}:#{port}" : "http://#{opts[:host]}"
          "#{base}/images/default.jpg"
        end
      end
    end
  end
end
