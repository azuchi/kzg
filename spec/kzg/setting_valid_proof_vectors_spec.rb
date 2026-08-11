# frozen_string_literal: true

require "spec_helper"
require "yaml"

# The EIP-4844 reference vectors for verify_kzg_proof.
#
# That function verifies with the same pairing equation as KZG::Setting#valid_proof?, and the
# only part of the ceremony's trusted setup it reads is [s]_2, so the vectors apply here
# unchanged. What they exercise beyond the round trip specs is the degenerate and the
# malformed: 42 of them put the point at infinity somewhere, and 20 are inputs an
# implementation is required to reject rather than answer.
RSpec.describe KZG::Setting, "#valid_proof?" do
  def fixture(name)
    File.read(File.expand_path("../fixtures/#{name}", __dir__))
  end

  let(:setting) do
    g2 =
      fixture("trusted_setup_g2.txt")
        .lines
        .reject { |l| l.start_with?("#") }
        .map { |l| BLS::PointG2.from_hex(l.strip) }
    described_class.new([], g2)
  end
  let(:vectors) { YAML.safe_load(fixture("verify_kzg_proof.yml")) }

  # Follows the structure of the spec itself: the encoding is decoded first, and one that is
  # not canonical is refused before any verification happens. nil stands for that refusal,
  # which is what an output of ~ in the vectors asks for.
  def verify(v)
    setting.valid_proof?(
      BLS::PointG1.from_hex(v["commitment"].delete_prefix("0x")),
      BLS::PointG1.from_hex(v["proof"].delete_prefix("0x")),
      KZG.decode_field_element(v["z"].delete_prefix("0x")),
      KZG.decode_field_element(v["y"].delete_prefix("0x"))
    )
  rescue BLS::PointError, KZG::Error
    nil
  end

  it "reads [1]_2 as the first setup point" do
    expect(setting.g2_points[0]).to eq(BLS::PointG2::BASE)
  end

  it "covers the true, the false and the rejected" do
    expect(vectors.map { |v| v["output"] }.tally).to eq(
      { true => 54, false => 48, nil => 20 }
    )
  end

  it "agrees with every vector" do
    # Collected rather than asserted one by one: an expectation inside a Parallel worker
    # would be raised in a forked process, and a failure has to name its case anyway.
    mismatches =
      Parallel
        .map(vectors) do |v|
          got = verify(v)
          next if got == v["output"]
          "#{v["name"]}: want #{v["output"].inspect}, got #{got.inspect}"
        end
        .compact
    expect(mismatches).to be_empty
  end
end
