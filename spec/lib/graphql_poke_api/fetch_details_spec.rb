require "rails_helper"

RSpec.describe GraphqlPokeApi::FetchDetails do
  let(:client) { instance_double(GraphqlPokeApi::Client) }
  let(:logger) { StringIO.new }

  subject(:service) { described_class.new(client: client, batch_size: 2, logger: logger) }

  let(:list) do
    [
      { "name" => "bulbasaur", "artwork" => "url1" },
      { "name" => "ivysaur",   "artwork" => "url2" }
    ]
  end

  def pokemon_response(name, id)
    {
      "data" => {
        "pokemon" => {
          "id" => id, "name" => name, "weight" => 100,
          "stats" => [ { "base_stat" => 45 } ],
          "types" => [ { "type" => { "name" => "grass" } } ]
        }
      }
    }
  end

  before do
    allow(client).to receive(:post) do |args|
      name = args[:variables][:name]
      case name
      when "bulbasaur" then pokemon_response("bulbasaur", 1)
      when "ivysaur"   then pokemon_response("ivysaur", 2)
      end
    end
  end

  it "returns records for all successful fetches" do
    result = service.call(list)
    expect(result[:records].map { |r| r[:name] }).to contain_exactly("bulbasaur", "ivysaur")
  end

  it "returns an empty failed_names list when all succeed" do
    result = service.call(list)
    expect(result[:failed_names]).to be_empty
  end

  it "builds correct record structure" do
    result = service.call(list)
    record = result[:records].find { |r| r[:name] == "bulbasaur" }

    expect(record).to include(
      poke_id:   1,
      name:      "bulbasaur",
      weight:    100,
      image_url: "url1"
    )
    expect(record[:stats]).to eq([ { "base_stat" => 45 } ])
    expect(record[:types]).to eq([ { "type" => { "name" => "grass" } } ])
  end

  context "when the API returns nil for a pokemon" do
    before do
      allow(client).to receive(:post) do |args|
        name = args[:variables][:name]
        name == "bulbasaur" ? pokemon_response("bulbasaur", 1) : { "data" => { "pokemon" => nil } }
      end
    end

    it "excludes nil results from records" do
      result = service.call(list)
      expect(result[:records].map { |r| r[:name] }).to eq([ "bulbasaur" ])
    end

    it "adds the failed pokemon name to failed_names" do
      result = service.call(list)
      expect(result[:failed_names]).to eq([ "ivysaur" ])
    end
  end

  context "when the API raises a non-retriable error for a pokemon" do
    before do
      allow(client).to receive(:post) do |args|
        raise "unexpected error" if args[:variables][:name] == "ivysaur"
        pokemon_response("bulbasaur", 1)
      end
    end

    it "treats errored pokemon as failed" do
      result = service.call(list)
      expect(result[:failed_names]).to eq([ "ivysaur" ])
    end

    it "still returns successful records" do
      result = service.call(list)
      expect(result[:records].map { |r| r[:name] }).to eq([ "bulbasaur" ])
    end
  end

  context "when the API raises RetriableError (e.g. 504 throttle)" do
    before do
      allow(service).to receive(:sleep)  # skip actual waiting
    end

    context "and succeeds on retry" do
      before do
        attempts = Hash.new(0)
        allow(client).to receive(:post) do |args|
          name = args[:variables][:name]
          if name == "ivysaur"
            attempts[name] += 1
            raise GraphqlPokeApi::RetriableError, "HTTP 504" if attempts[name] == 1
          end
          pokemon_response(name, name == "bulbasaur" ? 1 : 2)
        end
      end

      it "returns the record after a successful retry" do
        result = service.call(list)
        expect(result[:records].map { |r| r[:name] }).to contain_exactly("bulbasaur", "ivysaur")
      end

      it "does not mark the pokemon as failed" do
        result = service.call(list)
        expect(result[:failed_names]).to be_empty
      end

      it "logs the retry attempt" do
        service.call(list)
        expect(logger.string).to include('retrying "ivysaur" (attempt 1/')
      end
    end

    context "and keeps failing past MAX_RETRIES" do
      before do
        allow(client).to receive(:post) do |args|
          raise GraphqlPokeApi::RetriableError, "HTTP 504" if args[:variables][:name] == "ivysaur"
          pokemon_response("bulbasaur", 1)
        end
      end

      it "marks the pokemon as failed after exhausting retries" do
        result = service.call(list)
        expect(result[:failed_names]).to eq([ "ivysaur" ])
      end

      it "logs the give-up message" do
        service.call(list)
        expect(logger.string).to include('gave up on "ivysaur"')
      end
    end
  end

  it "logs batch progress" do
    service.call(list)
    expect(logger.string).to include("Batch 1/1 | 2 concurrent requests")
    expect(logger.string).to include("Batch 1/1 done | ok=2 failed=0")
  end
end
