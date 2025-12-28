# frozen_string_literal: true

module Folio
  # Interface for anything that contains notes
  module NoteContainer
    attr_reader :name, :loaded_notes

    def load
      raise NotImplementedError
    end

    def unload
      raise NotImplementedError
    end

    def get_n_items
      loaded_notes&.size || 0
    end

    def get_item(index)
      loaded_notes&.[](index)
    end
  end

  # Simple container with a custom loader function
  class SimpleNoteContainer
    include NoteContainer

    attr_reader :name, :loaded_notes

    def initialize(name, &loader)
      @name = name
      @loader = loader
      @loaded_notes = nil
    end

    def load
      return if @loaded_notes

      @loaded_notes = @loader.call
    end

    def unload
      @loaded_notes = nil
    end

    def get_n_items
      load
      @loaded_notes&.size || 0
    end

    def get_item(index)
      load
      @loaded_notes&.[](index)
    end
  end
end
