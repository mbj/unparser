# frozen_string_literal: true

require 'tmpdir'

RSpec.describe Unparser::CLI do
  let(:target) { described_class.const_get(:Target) }

  describe 'Target::Path' do
    let(:dir) { Pathname.new(Dir.mktmpdir) }

    after { FileUtils.rm_rf(dir) }

    def path(source)
      dir.join('example.rb').tap { |file| file.write(source) }
    end

    it 'stores the path' do
      path = Pathname.new('foo.rb')

      expect(target::Path.new(path).path).to be(path)
    end

    it 'validates the file at the path' do
      path       = path('(a)')
      validation = target::Path.new(path).validation

      expect(validation).to be_instance_of(Unparser::Validation)
      expect(validation.identification).to eql(path.to_s)
      expect(validation.original_source).to eql(Unparser::Either::Right.new('(a)'))
      expect(validation.success?).to be(true)
    end

    it 'validates the file at the path literally' do
      path       = path('a')
      validation = target::Path.new(path).literal_validation

      expect(validation).to be_instance_of(Unparser::Validation::Literal)
      expect(validation.identification).to eql(path.to_s)
      expect(validation.original_source).to eql(Unparser::Either::Right.new('a'))
      expect(validation.success?).to be(true)
    end

    it 'fails literal validation for a file written back otherwise' do
      expect(target::Path.new(path('(a)')).literal_validation.success?).to be(false)
    end
  end

  describe 'Target::String' do
    it 'stores the string' do
      expect(target::String.new('1 + 1').string).to eql('1 + 1')
    end

    it 'validates the string' do
      validation = target::String.new('(a)').validation

      expect(validation).to be_instance_of(Unparser::Validation)
      expect(validation.original_source).to eql(Unparser::Either::Right.new('(a)'))
      expect(validation.success?).to be(true)
    end

    it 'validates the string literally' do
      validation = target::String.new('a').literal_validation

      expect(validation).to be_instance_of(Unparser::Validation::Literal)
      expect(validation.original_source).to eql(Unparser::Either::Right.new('a'))
      expect(validation.success?).to be(true)
    end

    it 'fails literal validation for a string written back otherwise' do
      expect(target::String.new('(a)').literal_validation.success?).to be(false)
    end
  end
end
