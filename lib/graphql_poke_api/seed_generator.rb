require "json"
require_relative "client"
require_relative "fetch_list"
require_relative "fetch_details"
require_relative "run_log"

module GraphqlPokeApi
  class SeedGenerator
    def self.generate!(list_limit: 100, detail_batch_size: 50, logger: $stdout)
      new(list_limit: list_limit, detail_batch_size: detail_batch_size, logger: logger).generate!
    end

    def initialize(list_limit: 100, detail_batch_size: 50, logger: $stdout)
      @list_limit = list_limit
      @detail_batch_size = detail_batch_size
      @logger = logger
    end

    def generate!
      client  = Client.new
      fetched = FetchList.new(client: client, limit: @list_limit, logger: @logger).call
      details = FetchDetails.new(client: client, batch_size: @detail_batch_size, logger: @logger).call(fetched[:results])

      log = RunLog.new(
        total_declared: fetched[:count],
        succeeded:      details[:records].size,
        failed_names:   details[:failed_names]
      )
      log.print_summary(logger: @logger)

      path = Rails.root.join("db/seeds/pokemons.json")
      File.write(path, JSON.pretty_generate(details[:records]))
      @logger.puts "[PokeAPI] Written to #{path}"

      log
    end
  end
end
