module RadiantDownloads
  # A file in the old extension's own library. Its row is kept for its
  # number, which is in its address and in r:download tags, and for its
  # description, which can be longer than an asset's caption.
  class OldDownload < ActiveRecord::Base
    self.table_name = "downloads"
    # lock_version is only data now.
    self.locking_column = "unused_lock"
    def self.polymorphic_name = "Download"

    belongs_to :asset, class_name: "RadiantClipped::Asset", optional: true, inverse_of: :old_download

    def group_ids
      RadiantReader::Permission.where(permitted_type: self.class.polymorphic_name, permitted_id: id).pluck(:group_id).uniq
    end
  end
end
