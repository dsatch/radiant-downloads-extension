module RadiantDownloads
  # Choosing an existing asset for a page: only one the user may see.
  module ShownAttachments
    def new
      asset = RadiantClipped::Asset.find_by(id: params[:asset_id])
      return head(:not_found) if asset && !Viewer.new(current_user).may_see?(asset)

      super
    end
  end
end
