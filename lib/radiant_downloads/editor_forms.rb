module RadiantDownloads
  # What this adds to the page editor's "Add from the site" menu, if the CKEditor
  # extension is installed. The words are in the locale file, under site_forms.
  module EditorForms
    def self.add(editor = defined?(::RadiantCkEditorFilter) && ::RadiantCkEditorFilter)
      return unless editor.respond_to?(:form)

      editor.form "group_files", group: :files, needs: "group:downloads:each",
        fields: { group: { type: :menu, list: "groups" } },
        code: %(<ul>\n<r:group id="%{group}">\n<r:downloads:each>\n  <li><r:download:link /></li>\n</r:downloads:each>\n</r:group>\n</ul>)
      tags(editor) if editor.respond_to?(:tag)
    end

    # What its tags do, for the outline of tags inside tags. The words are under
    # site_tags.
    def self.tags(editor)
      editor.tag "group:downloads:each", job: :each, in: :group, to: :download, write: "downloads:each"
      editor.tag "group:if_downloads", job: :if, in: :group, write: "if_downloads", opposite: true
      %w[link name description].each { editor.tag "download:#{_1}", job: :show, in: :download, write: "download:#{_1}" }
    end
  end
end
