module RadiantDownloads
  # What this adds to the page editor's "Add from the site" menu, if the CKEditor
  # extension is installed. The words are in the locale file, under site_forms.
  module EditorForms
    def self.add(editor = defined?(::RadiantCkEditorFilter) && ::RadiantCkEditorFilter)
      return unless editor.respond_to?(:form)

      editor.form "group_files", group: :files, needs: "group:downloads:each",
        fields: { group: { type: :menu, list: "groups" } },
        code: %(<ul>\n<r:group id="%{group}">\n<r:downloads:each>\n  <li><r:download:link /></li>\n</r:downloads:each>\n</r:group>\n</ul>)
    end
  end
end
