# Boots Radiant, from the radiant gem, with this extension and the reader
# loaded, on an empty database in a temporary folder.
require "tmpdir"
require "fileutils"
ENV["RAILS_ENV"] = "test"
database_dir = Dir.mktmpdir("radiant_downloads_test")
at_exit { FileUtils.remove_entry(database_dir) }
# On MySQL instead, if TEST_DATABASE_URL names an empty database.
ENV["DATABASE_URL"] = ENV["TEST_DATABASE_URL"] || "sqlite3:#{database_dir}/test.sqlite3"

radiant = Gem.loaded_specs.fetch("radiant").full_gem_path
require File.join(radiant, "config/environment")

# Radiant's tables, then each extension's (see the reader's test helper).
ActiveRecord.maintain_test_schema = false
ActiveRecord::Schema.verbose = false
ActiveRecord::Migration.verbose = false
load File.join(radiant, "db/schema.rb")
schema_migrations = ActiveRecord::SchemaMigration.new(ActiveRecord::Base.connection_pool)
[RadiantReader::Engine, RadiantClipped::Engine, RadiantPageReaderGroupPermissions::Engine, RadiantDownloads::Engine].each do |engine|
  migrations = ActiveRecord::MigrationContext.new(engine.root.join("db/migrate").to_s)
  migrations.migrations.each { schema_migrations.delete_version(_1.version.to_s) }
  migrations.migrate
end
Page.reset_column_information

# Uploaded files go in the temporary folder too, not in the radiant gem's.
ActiveStorage::Blob.services = ActiveStorage::Service::Registry.new({ test: { service: "Disk", root: "#{database_dir}/storage" } })
ActiveStorage::Blob.service = ActiveStorage::Blob.services.fetch(:test)

require "rails/test_help"

# Radiant keeps its settings in the cache, and a file in its own tmp folder
# to say when they change. Test runs at the same time would share both.
Rails.cache = ActiveSupport::Cache::MemoryStore.new
Radiant::Config.define_singleton_method(:cache_path) { File.dirname(ActiveRecord::Base.connection_db_config.database) }
ActiveSupport::TestCase.setup do
  Radiant::Config.initialize_cache
  UserActionObserver.instance.current_user = nil # left from the last test's requests
end

module DownloadFixtures
  Asset = RadiantClipped::Asset
  Group = RadiantReader::Group
  Reader = RadiantReader::Reader
  Old = RadiantDownloads::OldDownload
  FOLDER = File.dirname(ActiveRecord::Base.connection_db_config.database)
  AJAX = { "X-Requested-With" => "XMLHttpRequest" }.freeze

  def text_file(name = "rules.txt", content = "Hello") = "#{FOLDER}/#{name}".tap { File.binwrite(_1, content) }

  def picture(name = "photo.png")
    "#{FOLDER}/#{name}".tap { Vips::Image.black(300, 200).copy(interpretation: :srgb).write_to_file(_1) }
  end

  def upload(path = text_file) = Rack::Test::UploadedFile.new(path, "application/octet-stream")
  def asset(path = text_file, **attributes) = Asset.create!(upload: upload(path), **attributes)
  def limited(*groups, path: text_file, **attributes) = asset(path, access: "groups", groups:, **attributes)
  def group(name) = Group.create!(name:)

  def reader(name, groups: [], activated: true)
    Reader.create!(name:, email: "#{name.parameterize}@example.nz", password: "password", password_confirmation: "password").tap do |made|
      made.update_columns(activated_at: activated ? Time.current : nil)
      made.groups = groups
    end
  end

  def user(login, groups: [], **roles)
    User.create!(name: login.capitalize, login:, email: "#{login}@example.nz", password: "password", password_confirmation: "password", **roles)
        .tap { |made| Reader.for_user(made).groups = groups }
  end

  def page(title = "Home", parent: nil, body: "", groups: [], **attributes)
    made = Page.create!(title:, slug: parent ? title.parameterize : "/", breadcrumb: title, status_id: 100, parent:, **attributes)
    made.parts.create!(name: "body", content: body)
    made.groups = groups
    made
  end

  def sign_in(reader)
    post "/account/reader_session", params: { reader_session: { email: reader.email, password: "password" } }
    assert_response :redirect
  end

  def sign_in_user(user) = post("/admin/login", params: { username_or_email: user.login, password: "password" })
end
ActiveSupport::TestCase.include(DownloadFixtures)
