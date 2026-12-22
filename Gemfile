source "https://rubygems.org"

gemspec

# Radiant on Rails 8, from the fork's integration branch (upstream rails8
# plus the fork's open pull requests). Radiant isn't on rubygems.org as a
# Rails 8 gem yet.
gem "radiant", github: "dsatch/radiant", branch: "integration"
gem "radiant_layouts", github: "dsatch/radiant-share-layouts-extension", branch: "rails8"
gem "radiant_reader", github: "dsatch/radiant-reader-extension", branch: "rails8"
gem "radiant_clipped", github: "dsatch/radiant-clipped-extension", branch: "rails8"
# Users limited to their group's pages, tested with it.
gem "radiant_page_reader_group_permissions", github: "dsatch/radiant-page_reader_group_permissions-extension", branch: "rails8"
gem "sqlite3", ">= 2.1"

gem "minitest", "~> 5.25"
gem "rake"
