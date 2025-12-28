# frozen_string_literal: true

module Folio
  module UI
    # Dialog for creating or editing a notebook
    class NotebookCreatePopup < Adw::Dialog
      attr_accessor :title

      def initialize(window, notebook = nil)
        super()

        @window = window
        @notebook = notebook
        @is_edit = !notebook.nil?

        self.title = @is_edit ? Strings::EDIT_NOTEBOOK : Strings::NEW_NOTEBOOK
        self.content_width = 400

        setup_ui
      end

      private

      def setup_ui
        box = Gtk::Box.new(:vertical, 12)
        box.margin_top = 24
        box.margin_bottom = 24
        box.margin_start = 24
        box.margin_end = 24

        # Header
        header = Adw::HeaderBar.new
        header.show_end_title_buttons = false
        header.show_start_title_buttons = false

        title_label = Gtk::Label.new(@is_edit ? Strings::EDIT_NOTEBOOK : Strings::NEW_NOTEBOOK)
        title_label.add_css_class('title')
        header.title_widget = title_label

        cancel_button = Gtk::Button.new(label: Strings::CANCEL)
        cancel_button.signal_connect('clicked') { close }
        header.pack_start(cancel_button)

        apply_button = Gtk::Button.new(label: @is_edit ? Strings::APPLY : Strings::NEW_NOTEBOOK)
        apply_button.add_css_class('suggested-action')
        apply_button.signal_connect('clicked') { on_apply }
        header.pack_end(apply_button)

        box.append(header)

        # Preview
        @preview = NotebookPreview.new
        @preview.halign = Gtk::Align::CENTER
        @preview.margin_bottom = 12
        box.append(@preview)

        # Name entry
        name_group = Adw::PreferencesGroup.new
        @name_row = Adw::EntryRow.new
        @name_row.title = 'Name'
        @name_row.text = @notebook&.name || ''
        @name_row.signal_connect('changed') { update_preview }
        name_group.add(@name_row)
        box.append(name_group)

        # Color selector
        color_group = Adw::PreferencesGroup.new
        color_group.title = 'Color'

        @theme_selector = ThemeSelector.new(@notebook&.color)
        color_group.add(@theme_selector)
        box.append(color_group)

        # Icon type
        icon_group = Adw::PreferencesGroup.new
        icon_group.title = 'Icon'

        @icon_combo = Adw::ComboRow.new
        @icon_combo.title = 'Icon Style'

        icon_model = Gtk::StringList.new(%w[First\ Letter Initials CamelCase snake_case Custom])
        @icon_combo.model = icon_model
        @icon_combo.selected = @notebook&.icon_type || 0
        @icon_combo.signal_connect('notify::selected') { update_preview }
        icon_group.add(@icon_combo)

        # Custom icon label
        @custom_label_row = Adw::EntryRow.new
        @custom_label_row.title = 'Custom Label'
        @custom_label_row.text = @notebook&.info&.custom_icon_label || ''
        @custom_label_row.visible = @icon_combo.selected == NotebookIconType::CUSTOM_ICON
        @custom_label_row.signal_connect('changed') { update_preview }
        icon_group.add(@custom_label_row)

        box.append(icon_group)

        self.child = box
        update_preview
      end

      def update_preview
        @preview.notebook_name = @name_row.text.empty? ? 'Notebook' : @name_row.text
        @preview.color = @theme_selector.selected_color
        @preview.icon_type = @icon_combo.selected
        @preview.custom_label = @custom_label_row.text
        @preview.update

        @custom_label_row.visible = @icon_combo.selected == NotebookIconType::CUSTOM_ICON
      end

      def on_apply
        name = @name_row.text

        if name.strip.empty?
          return
        end

        info = NotebookInfo.new(
          name: name,
          color: @theme_selector.selected_color,
          icon_type: @icon_combo.selected,
          custom_icon_label: @custom_label_row.text
        )

        if @is_edit
          @window.try_change_notebook(@notebook, info)
        else
          @window.try_create_notebook(info)
        end

        close
      end
    end
  end
end
