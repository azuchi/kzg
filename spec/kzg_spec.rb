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

  describe KZG::Setting do
    let(:points) { KZG.setup_params(11, 3) }

    it "rejects a non-array" do
      expect { described_class.new(nil, points.g2_points) }.to raise_error(
        KZG::Error,
        "g1_points must be array."
      )
      expect { described_class.new(points.g1_points, nil) }.to raise_error(
        KZG::Error,
        "g2_points must be array."
      )
    end

    it "rejects a setup with nothing to verify against" do
      # valid_proof? pairs against g2_points[1], so one point is one short.
      expect { described_class.new([], points.g2_points[0..0]) }.to raise_error(
        KZG::Error,
        "g2_points must have at least 2 elements."
      )
    end

    it "is unequal to anything that is not a setting" do
      expect(points == 42).to be false
      expect(points == KZG.setup_params(11, 3)).to be true
    end
  end

  describe "#setup_params" do
    it "rejects an n too small to verify with" do
      [1, 0, -1, nil].each do |n|
        expect { described_class.setup_params(11, n) }.to raise_error(
          KZG::Error,
          "n must be 2 or more."
        )
      end
    end

    it "rejects a secret that is a multiple of the group order" do
      # Every point above [s^0] would be the point at infinity.
      [0, BLS::Curve::R, BLS::Curve::R * 2].each do |secret|
        expect { described_class.setup_params(secret, 4) }.to raise_error(
          KZG::Error,
          "secret must not be a multiple of the group order."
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
