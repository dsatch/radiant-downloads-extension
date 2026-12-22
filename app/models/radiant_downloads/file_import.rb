module RadiantDownloads
  # Makes each of the old extension's downloads an asset, with its groups,
  # from the old secure_downloads folder (secure_downloads/12/rules.pdf).
  # The old files are only read, and one that's already an asset is left
  # alone, so it can be run again.
  #
  # A download with no groups was for anyone signed in, so it still is.
  # What was at public addresses isn't here: those were always assets.
  class FileImport
    Result = Struct.new(:imported, :already, :missing)

    def initialize(folder) = @folder = Pathname.new(folder)

    def run
      result = Result.new([], 0, [])
      OldDownload.order(:id).each do |old|
        next result.already += 1 if old.asset

        path = @folder.join(old.id.to_s, old.document_file_name.to_s)
        next result.missing << old unless old.document_file_name.present? && path.file? && path.dirname == @folder.join(old.id.to_s)

        bring_in(old, path)
        result.imported << old
      end
      result
    end

    private

    # Its size isn't checked: the limit is on new uploads.
    def bring_in(old, path)
      asset = RadiantClipped::Asset.new(title: old.name.presence&.truncate(255), caption: old.description.presence&.squish&.truncate(255),
                                        access: old.group_ids.any? ? "groups" : "signed_in",
                                        groups: RadiantReader::Group.where(id: old.group_ids).to_a)
      describe(asset, path)
      # The file is stored once the transaction ends, so stays open until then.
      File.open(path, "rb") do |io|
        RadiantClipped::Asset.transaction do
          asset.file = { io:, filename: asset.asset_file_name, content_type: asset.asset_content_type, identify: false,
                         metadata: { identified: true, analyzed: true } }
          asset.save!(validate: false)
          old.update_columns(asset_id: asset.id)
        end
      end
      # Last, as storing the file marks the asset as changed.
      asset.update_columns({ created_at: old.created_at, updated_at: old.updated_at, created_by_id: old.created_by_id }.compact)
    end

    def describe(asset, path)
      name = path.basename.to_s
      asset.asset_file_name = name.gsub(/[^A-Za-z0-9.\-_]+/, "_")
      asset.asset_content_type = Marcel::MimeType.for(path, name:)
      asset.asset_file_size = path.size
      asset.original_extension = path.extname
      asset.original_width, asset.original_height = RadiantClipped::Asset.dimensions(path.to_s) if asset.image?
    end
  end
end
