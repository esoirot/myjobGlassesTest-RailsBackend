require "net/http"
require "json"

module GraphqlPokeApi
  # Raised for transient server-side failures (5xx, 429) — safe to retry.
  class RetriableError < StandardError; end

  class Client
    URL = "https://graphql-pokeapi.graphcdn.app/"

    RETRIABLE_CODES = %w[429 500 502 503 504].freeze

    def post(query:, variables: {})
      uri = URI(URL)
      Net::HTTP.start(uri.host, uri.port, use_ssl: true) do |http|
        req = Net::HTTP::Post.new(uri)
        req["Content-Type"] = "application/json"
        req.body = { query: query, variables: variables }.to_json

        response = http.request(req)
        body = response.body

        begin
          JSON.parse(body)
        rescue JSON::ParserError
          message = "Non-JSON response (HTTP #{response.code}): #{body.to_s.strip}"
          if RETRIABLE_CODES.include?(response.code)
            raise RetriableError, message
          else
            raise message
          end
        end
      end
    end
  end
end
