# frozen_string_literal: true

module Folio
  # Interface for notebook implementations
  module Notebook
    include NoteContainer

    def color
      info&.color
    end

    def icon_type
      info&.icon_type
    end

    def info
      raise NotImplementedError
    end

    def path
      raise NotImplementedError
    end

    def new_note(_name, _extension = 'md')
      raise NotImplementedError
    end

    def change_note(_note, _name, _extension = nil)
      raise NotImplementedError
    end

    def delete_note(_note)
      raise NotImplementedError
    end

    def get_index_of(_note)
      raise NotImplementedError
    end

    def sort_notes(_order)
      raise NotImplementedError
    end

    def ==(other)
      other.is_a?(Notebook) && name == other.name
    end

    alias eql? ==

    def hash
      name.hash
    end
  end
end
