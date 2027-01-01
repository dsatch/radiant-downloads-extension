require_relative "test_helper"

# What this adds to the page editor's "Add from the site" menu.
class EditorFormsTest < ActionDispatch::IntegrationTest
  # Stands in for the CKEditor extension, which isn't loaded with its forms here.
  class Editor
    attr_reader :forms, :lists

    def initialize = (@forms, @lists = {}, {})
    def form(name, **given) = @forms[name] = given
    def list(name, &block) = @lists[name] = block
  end

  def editor = @editor ||= Editor.new.tap { RadiantDownloads::EditorForms.add(_1) }

  def assert_worded(name)
    words, fields = I18n.t("site_forms.#{name}"), editor.forms[name][:fields]
    assert words.values_at(:name, :about, :said).all?(String), name
    assert_equal fields.keys.sort, words[:fields].keys.sort
    fields.each { |key, field| assert_equal field[:options].keys.sort, words[:fields][key][:options].keys.sort, key if field[:options] }
  end

  test "the form for a group's files is worded, and its code lists them" do
    assert_worded "group_files"
    members = group("Members")
    file = limited(members)
    page = Page.find_by(parent_id: nil) || Page.create!(title: "Home", slug: "/", breadcrumb: "Home", status_id: 100)
    shown = page.send(:parse, editor.forms["group_files"][:code].sub("%{group}", members.id.to_s))
    assert_match %(<a href="#{file.address}">), shown
  end
end
