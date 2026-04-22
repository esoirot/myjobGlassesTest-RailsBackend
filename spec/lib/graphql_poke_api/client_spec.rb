require "rails_helper"

RSpec.describe GraphqlPokeApi::Client do
  subject(:client) { described_class.new }

  let(:response_body) { { "data" => { "pokemons" => { "results" => [] } } }.to_json }
  let(:http_response) { instance_double(Net::HTTPResponse, body: response_body) }
  let(:http) { instance_double(Net::HTTP, request: http_response) }

  before do
    allow(Net::HTTP).to receive(:start).and_yield(http)
  end

  it "posts a graphql query and returns parsed JSON" do
    result = client.post(query: "{ pokemons { results { name } } }")
    expect(result).to include("data")
  end

  it "sends the query and variables as JSON body" do
    expect(http).to receive(:request) do |req|
      body = JSON.parse(req.body)
      expect(body["query"]).to include("pokemons")
      expect(body["variables"]).to eq({ "limit" => 10 })
      http_response
    end

    client.post(query: "{ pokemons { results { name } } }", variables: { limit: 10 })
  end

  it "uses HTTPS" do
    expect(Net::HTTP).to receive(:start).with(
      anything, anything, hash_including(use_ssl: true)
    ).and_yield(http)

    client.post(query: "{ pokemons { results { name } } }")
  end

  context "when the response body is not valid JSON" do
    def stub_non_json(code, body)
      allow(http).to receive(:request).and_return(
        instance_double(Net::HTTPResponse, code: code, body: body)
      )
    end

    it "raises RetriableError for 504" do
      stub_non_json("504", "An error occurred with your deployment\n\nFUNCTION_INVOCATION_TIMEOUT")
      expect { client.post(query: "q") }.to raise_error(GraphqlPokeApi::RetriableError, /Non-JSON response \(HTTP 504\)/)
    end

    it "raises RetriableError for 429" do
      stub_non_json("429", "Too Many Requests")
      expect { client.post(query: "q") }.to raise_error(GraphqlPokeApi::RetriableError)
    end

    it "raises a plain RuntimeError for non-retriable non-JSON responses" do
      stub_non_json("400", "Bad Request")
      expect { client.post(query: "q") }.to raise_error(RuntimeError, /Non-JSON response \(HTTP 400\)/)
    end

    it "includes the raw body in the error message" do
      stub_non_json("504", "FUNCTION_INVOCATION_TIMEOUT")
      expect { client.post(query: "q") }.to raise_error(/FUNCTION_INVOCATION_TIMEOUT/)
    end
  end
end
