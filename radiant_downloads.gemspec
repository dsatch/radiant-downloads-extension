require_relative "lib/radiant_downloads/version"

Gem::Specification.new do |spec|
  spec.name        = "radiant_downloads"
  spec.version     = RadiantDownloads::VERSION
  spec.authors     = [ "William Ross", "Benny Degezelle", "Dean Satchell" ]
  spec.homepage    = "https://github.com/dsatch/radiant-downloads-extension"
  spec.summary     = "Files for reader groups in Radiant CMS."
  spec.description = "Limits who can open an asset to signed-in readers, or to readers in some groups, on Rails 8."
  spec.license     = "MIT"

  spec.required_ruby_version = ">= 3.3"

  spec.metadata["homepage_uri"]    = spec.homepage
  spec.metadata["source_code_uri"] = spec.homepage

  spec.add_dependency "radiant_clipped"
  spec.add_dependency "radiant_reader"

  spec.files = Dir.chdir(File.expand_path(__dir__)) do
    Dir["{app,config,db}/**/*", "lib/**/*", "LICENSE", "README.md"]
  end
end
