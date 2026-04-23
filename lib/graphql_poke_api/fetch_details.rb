require "parallel"

module GraphqlPokeApi
  class FetchDetails
    QUERY = <<~GRAPHQL
      query($name: String!) {
        pokemon(name: $name) {
          id name weight height
          stats {
            stat { name }
            base_stat
          }
          types { type { name } }
        }
      }
    GRAPHQL

    def initialize(client:, batch_size: 50, logger: $stdout)
      @client = client
      @batch_size = batch_size
      @logger = logger
    end

    # Returns { records: Array<Hash>, failed_names: Array<String> }
    def call(list)
      records = []
      failed_names = []
      batches = list.each_slice(@batch_size).to_a
      total_batches = batches.size

      batches.each_with_index do |batch, idx|
        label = "Batch #{idx + 1}/#{total_batches}"
        log("[FetchDetails] #{label} | #{batch.size} concurrent requests...")

        results = Parallel.map(batch, in_threads: batch.size) do |pokemon|
          fetch_one(pokemon)
        end

        ok = results.compact
        failed = batch.map { |p| p["name"] }.zip(results).filter_map { |name, r| name if r.nil? }
        failed_suffix = failed.any? ? " (#{failed})" : ""
        log("[FetchDetails] #{label} done | ok=#{ok.size} failed=#{failed.size}#{failed_suffix}")

        records.concat(ok)
        failed_names.concat(failed)
      end

      { records: records, failed_names: failed_names }
    end

    private

    MAX_RETRIES = 3

    def fetch_one(pokemon, attempt: 1)
      response = @client.post(query: QUERY, variables: { name: pokemon["name"] })
      pkm = response.dig("data", "pokemon")
      return nil if pkm.nil?

      {
        poke_id:   pkm["id"].to_i,
        name:      pkm["name"],
        weight:    pkm["weight"],
        height:    pkm["height"],
        image_url: pokemon["artwork"],
        stats:     pkm["stats"],
        types:     pkm["types"]
      }
    rescue RetriableError => e
      if attempt <= MAX_RETRIES
        wait = 2 ** attempt
        log("[FetchDetails] retrying #{pokemon["name"].inspect} (attempt #{attempt}/#{MAX_RETRIES}, wait #{wait}s) — #{e.message}")
        sleep(wait)
        fetch_one(pokemon, attempt: attempt + 1)
      else
        log("[FetchDetails] gave up on #{pokemon["name"].inspect} after #{MAX_RETRIES} retries — #{e.message}")
        nil
      end
    rescue => e
      log("[FetchDetails] error fetching #{pokemon["name"].inspect}: #{e.message}")
      nil
    end

    def log(msg) = @logger.puts(msg)
  end
end
