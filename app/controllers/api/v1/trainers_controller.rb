# frozen_string_literal: true

require "csv"

module Api
  module V1
    class TrainersController < ApplicationController
      def top_stats
        limit = params[:limit]&.to_i
        limit = nil if limit.to_i <= 0

        trainers = Trainer
          .includes(roster: { pokemon_instances: [ :pokemon_base, :custom_artwork_attachment ] })
          .sort_by { |t| -t.total_roster_stats }
        trainers = trainers.first(limit) if limit

        csv_data = CSV.generate(headers: true) do |csv|
          csv << [ "Trainer", "Trainer Total Stats", "Pokémon Name", "Nickname", "Level", "Pokémon Stats Sum" ]
          trainers.each do |trainer|
            trainer_total = trainer.total_roster_stats
            members = trainer.roster&.pokemon_instances.to_a
            if members.empty?
              csv << [ trainer.name, trainer_total, nil, nil, nil, nil ]
            else
              members.each do |inst|
                csv << [
                  trainer.name,
                  trainer_total,
                  inst.name || inst.pokemon_base&.name,
                  display_nickname(inst),
                  inst.level,
                  inst.total_stats
                ]
              end
            end
          end
        end

        send_data csv_data,
          type: "text/csv; charset=utf-8",
          disposition: 'attachment; filename="best-trainers.csv"'
      end

      private

      def display_nickname(inst)
        return inst.nickname if inst.nickname.present?
        inst.custom_artwork.attached? ? "custom pokémon" : (inst.pokemon_base&.name || "custom pokémon")
      end
    end
  end
end
