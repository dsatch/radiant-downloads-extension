module RadiantDownloads
  # The Assets tab, and uploads from the page form: a user is shown only
  # the assets they may see, and can choose who can open a file.
  module AssetLimitForms
    extend ActiveSupport::Concern
    include ChosenLimit

    prepended do
      before_action :require_shown_asset, only: %i[edit update remove destroy refresh]
      helper_method :viewer
    end

    # Saved together, so a new private file is never open under an old limit.
    def update
      limit = chosen_limit(params[:asset], nil) if viewer.may_limit?(@asset)
      RadiantClipped::Asset.transaction do
        if limit && !@asset.limit(limit[:access], limit[:group_ids])
          @asset.errors.add(:base, :no_groups)
          raise ActiveRecord::RecordInvalid, @asset
        end
        super
      end
    end

    private

    def require_shown_asset
      raise ActiveRecord::RecordNotFound unless viewer.may_see?(@asset)
    end

    def listed
      assets = super.shown_to(viewer)
      Array(params[:filter]).include?("limited") ? assets.limited : assets
    end

    def details
      page = ::Page.find_by(id: params[:for_page]) if params[:for_page].present?
      limit = chosen_limit(params[:asset], page) || (params.dig(:asset, :access).present? ? { access: "groups", group_ids: [] } : {})
      super.merge(limit)
    end
  end
end
