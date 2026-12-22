module RadiantDownloads
  # Changing who can open a page's assets, on the page form. It's saved with
  # the page, for assets on that page the user may limit. An asset whose
  # limit wasn't changed on the form is left alone: someone may have limited
  # it since the form was opened.
  module PageAssetLimits
    extend ActiveSupport::Concern
    include ChosenLimit

    prepended do
      after_action :save_asset_limits, only: %i[create update]
    end

    private

    def save_asset_limits
      forms = params[:asset_limits]
      return unless forms.is_a?(ActionController::Parameters) && @page&.persisted? && @page.errors.none?

      refused = @page.assets.reload.includes(:groups).reject { |asset| limit_from_form(asset, forms[asset.id.to_s]) }
      flash[:error] = t("radiant_downloads.not_limited", files: refused.map(&:title).to_sentence) if refused.any?
    end

    # False if it couldn't be done.
    def limit_from_form(asset, form)
      limit = chosen_limit(form, @page)
      return true if limit.nil? || form[:was] == [limit[:access], *limit[:group_ids].sort].join("-")

      viewer.may_limit?(asset, @page) && asset.limit(limit[:access], limit[:group_ids])
    end
  end
end
