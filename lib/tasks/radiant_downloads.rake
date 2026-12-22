namespace :radiant_downloads do
  desc "Bring in the old site's downloads: rake 'radiant_downloads:import_files[/path/to/old/secure_downloads]'"
  task :import_files, [:folder] => :environment do |_task, args|
    abort "Give the old site's secure_downloads folder." if args[:folder].blank?

    result = RadiantDownloads::FileImport.new(args[:folder]).run
    puts "#{result.imported.size} files brought in, #{result.already} already here, #{result.missing.size} missing."
    result.missing.each { |old| puts "Missing: download #{old.id}, #{old.document_file_name}" }
  end
end
