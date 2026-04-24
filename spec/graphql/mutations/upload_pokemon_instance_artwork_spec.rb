require "rails_helper"
require "tempfile"

RSpec.describe "Mutations::UploadPokemonInstanceArtwork" do
  def execute(query_str, variables: {})
    MyJobGlassesTestRailsBackendSchema.execute(query_str, variables: variables)
  end

  let(:base) do
    PokemonBase.create!(
      poke_id: 1, name: "bulbasaur", slug: "bulbasaur",
      weight: 69, height: 7, image_url: "https://example.com/b.png",
      stats: [], types: [], type_names: "grass"
    )
  end
  let!(:instance) { PokemonInstance.create!(pokemon_base: base, level: 5) }
  let(:instance_gid) { instance.to_gid_param }

  def fake_upload(filename: "test.png", content_type: "image/png")
    tempfile = Tempfile.new([ "test_upload", ".png" ])
    tempfile.write("\x89PNG\r\n")
    tempfile.rewind
    ActionDispatch::Http::UploadedFile.new(
      tempfile:     tempfile,
      filename:     filename,
      content_type: content_type
    )
  end

  let(:mutation) do
    <<~GQL
      mutation UploadArtwork($id: ID!, $image: Upload!) {
        uploadPokemonInstanceArtwork(input: { id: $id, image: $image }) {
          pokemonInstance { id artworkUrl nickname }
        }
      }
    GQL
  end

  it "attaches the image and returns a blob artworkUrl" do
    upload = fake_upload
    result = execute(mutation, variables: { id: instance_gid, image: upload })
    data = result.dig("data", "uploadPokemonInstanceArtwork", "pokemonInstance")
    expect(data["artworkUrl"]).to include("rails/active_storage")
    expect(instance.reload.custom_artwork.attached?).to be true
  end

  it "switches nickname display to 'custom pokémon' after artwork upload (no stored nickname)" do
    upload = fake_upload
    result = execute(mutation, variables: { id: instance_gid, image: upload })
    expect(result.dig("data", "uploadPokemonInstanceArtwork", "pokemonInstance", "nickname")).to eq("custom pokémon")
  end

  it "falls back to pokemon_base image_url when no artwork is attached" do
    query_str = <<~GQL
      { pokemonInstance(id: "#{instance_gid}") { artworkUrl } }
    GQL
    result = execute(query_str)
    expect(result.dig("data", "pokemonInstance", "artworkUrl")).to eq("https://example.com/b.png")
  end

  it "falls back to base name for nickname when no artwork and no stored nickname" do
    query_str = <<~GQL
      { pokemonInstance(id: "#{instance_gid}") { nickname } }
    GQL
    result = execute(query_str)
    expect(result.dig("data", "pokemonInstance", "nickname")).to eq("bulbasaur")
  end

  context "file type validation — duck typing (respond_to?(:tempfile))" do
    # apollo_upload_server wraps uploaded files in Wrappers::UploadedFile, which is a
    # DelegateClass of ActionDispatch::Http::UploadedFile — not a subclass.
    # is_a?(ActionDispatch::Http::UploadedFile) returns false for that wrapper, so type-checking
    # via is_a? would reject every real upload from the Apollo client.
    # The validation uses respond_to?(:tempfile) instead to accept any duck-typed upload object.

    it "accepts a duck-typed upload object that is NOT a ActionDispatch::Http::UploadedFile subclass" do
      tempfile = Tempfile.new([ "duck", ".png" ])
      tempfile.write("\x89PNG\r\n")
      tempfile.rewind

      # Simulates apollo_upload_server Wrappers::UploadedFile — a DelegateClass wrapper
      duck_typed_upload = Object.new.tap do |obj|
        obj.define_singleton_method(:tempfile)          { tempfile }
        obj.define_singleton_method(:original_filename) { "duck.png" }
        obj.define_singleton_method(:content_type)      { "image/png" }
      end

      expect(duck_typed_upload.is_a?(ActionDispatch::Http::UploadedFile)).to be false
      expect(duck_typed_upload.respond_to?(:tempfile)).to be true

      result = execute(mutation, variables: { id: instance_gid, image: duck_typed_upload })
      expect(result["errors"]).to be_nil
      expect(instance.reload.custom_artwork.attached?).to be true
    end

    it "rejects objects that do not respond to :tempfile" do
      result = execute(mutation, variables: { id: instance_gid, image: "not-a-file" })
      expect(result["errors"]).not_to be_nil
      expect(result["errors"].first["message"]).to eq("image must be a file upload")
    end

    it "rejects nil" do
      result = execute(mutation, variables: { id: instance_gid, image: nil })
      # graphql-ruby rejects null for a required Upload argument before reaching resolve
      expect(result["errors"]).not_to be_nil
    end
  end
end
