module GraphqlPokeApi
  class FetchList
    QUERY = <<~GRAPHQL
      query($limit: Int, $offset: Int) {
        pokemons(limit: $limit, offset: $offset) {
          count
          results { name artwork }
        }
      }
    GRAPHQL

    def initialize(client:, limit: 100, logger: $stdout)
      @client = client
      @limit = limit
      @logger = logger
    end

    # Returns { count: Integer, results: Array<{name, artwork}> }
    def call
      offset = 0
      total_count = nil
      results = []
      page = 1

      loop do
        data = @client.post(query: QUERY, variables: { limit: @limit, offset: offset })
        pokemons_data = data.dig("data", "pokemons")
        total_count ||= pokemons_data["count"].to_i
        batch = pokemons_data["results"] || []

        break if batch.empty?

        valid = batch.reject { |p| p["name"].nil? }
        skipped = batch.size - valid.size
        suffix = skipped > 0 ? " | skipped #{skipped} nil names" : ""
        log("[FetchList] Page #{page} | offset=#{offset} limit=#{@limit} | fetched=#{results.size + valid.size}/#{total_count}#{suffix}")

        results.concat(valid)
        offset += @limit
        page += 1

        break if offset >= total_count
      end

      { count: total_count, results: results }
    end

    private

    def log(msg) = @logger.puts(msg)
  end
end
