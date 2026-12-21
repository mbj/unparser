# frozen_string_literal: true

path_class   = Unparser::CLI.const_get(:Target).const_get(:Path)
string_class = Unparser::CLI.const_get(:Target).const_get(:String)

RSpec.describe path_class do
  describe '#initialize' do
    it 'stores the path' do
      path = Pathname.new('foo.rb')
      target = described_class.new(path)
      expect(target.path).to be(path)
    end
  end
end

RSpec.describe string_class do
  describe '#initialize' do
    it 'stores the string' do
      target = described_class.new('1 + 1')
      expect(target.string).to eql('1 + 1')
    end
  end

  describe '#validation' do
    it 'validates the string' do
      validation = described_class.new('(a)').validation

      expect(validation).to be_instance_of(Unparser::Validation)
      expect(validation.original_source).to eql(Unparser::Either::Right.new('(a)'))
      expect(validation.success?).to be(true)
    end
  end

  describe '#literal_validation' do
    it 'validates the string literally' do
      validation = described_class.new('a').literal_validation

      expect(validation).to be_instance_of(Unparser::Validation::Literal)
      expect(validation.original_source).to eql(Unparser::Either::Right.new('a'))
      expect(validation.success?).to be(true)
    end

    it 'fails for a string written back otherwise' do
      expect(described_class.new('(a)').literal_validation.success?).to be(false)
    end
  end
end
