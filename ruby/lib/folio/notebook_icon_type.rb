# frozen_string_literal: true

module Folio
  # Enum for notebook icon types
  module NotebookIconType
    FIRST = 0
    INITIALS = 1
    INITIALS_CAMEL_CASE = 2
    INITIALS_SNAKE_CASE = 3
    PREDEFINED_ICON = 4
    CUSTOM_ICON = 5

    DEFAULT = FIRST

    NAMES = {
      FIRST => 'first',
      INITIALS => 'initials',
      INITIALS_CAMEL_CASE => 'camel_case',
      INITIALS_SNAKE_CASE => 'snake_case',
      PREDEFINED_ICON => 'predefined_icon',
      CUSTOM_ICON => 'custom_icon'
    }.freeze

    class << self
      def to_s(type)
        NAMES[type] || 'first'
      end

      def from_string(text)
        NAMES.key(text) || DEFAULT
      end

      def from_int(integer)
        return integer if NAMES.key?(integer)

        DEFAULT
      end
    end
  end
end
