# frozen_string_literal: true

RSpec.describe KZG do
  describe "#decode_field_element" do
    let(:hex) { format("%064x", 42) }

    it "decodes a canonical encoding" do
      expect(described_class.decode_field_element(hex)).to eq(BLS::Fr.new(42))
    end

    it "rejects a value at or above the group order" do
      # BLS::Fr.new would reduce these to 0 and 1, leaving one claim with two encodings.
      [BLS::Curve::R, BLS::Curve::R + 1].each do |v|
        expect do
          described_class.decode_field_element(format("%064x", v))
        end.to raise_error(
          KZG::Error,
          "Field element must be less than the group order."
        )
      end
    end

    it "rejects an encoding that is not 32 whole bytes of hex" do
      short = "0" * 62
      ["", "2a", "#{hex}00", hex.chop, "0x#{hex}", "#{short}2g", 42].each do |v|
        expect { described_class.decode_field_element(v) }.to raise_error(
          KZG::Error,
          "Field element must be 32 bytes in hex."
        )
      end
    end
  end

  describe "#setup" do
    it do
      secret = 11
      n = 3
      setup1 = described_class.setup_params(secret, n)
      setup2 = described_class.setup_params(secret, n)
      expect(setup1).to eq(setup2)
      expect(setup1.g1_points.length).to eq(n)
    end
  end
end
