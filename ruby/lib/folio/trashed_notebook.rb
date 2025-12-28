# frozen_string_literal: true

module Folio
  # A notebook in the trash
  class TrashedNotebook
    include Notebook

    attr_reader :info, :loaded_notes, :trash

    def initialize(trash, info)
      @trash = trash
      @info = info
      @loaded_notes = nil
    end

    def name
      @info.name
    end

    def path
      "#{@trash.path}/#{name}"
    end

    def load
      # Trashed notebooks don't load independently
    end

    def unload
      @loaded_notes = nil
    end

    def new_note(_name, _extension = 'md')
      raise ProviderError::CouldntCreateFile, "Cannot create notes in trash"
    end

    def change_note(_note, _name, _extension = nil)
      raise ProviderError::CouldntCreateFile, "Cannot modify notes in trash"
    end

    def delete_note(note)
      @trash.delete_note(note)
    end

    def get_n_items
      0
    end

    def get_item(_index)
      nil
    end

    def get_index_of(_note)
      -1
    end

    def sort_notes(_order)
      # No-op for trashed notebooks
    end
  end
end
