module RadiantDownloads
  # Serves limited assets, to the readers who can open them, at the
  # assets' usual addresses. A visitor is asked to sign in, and comes back
  # to the file; a reader is told which groups can open it.
  class FilesController < RadiantReader::ApplicationController
    include RadiantClipped::ServingAssets

    skip_before_action :require_reader

    def show
      asset = asset_at_address or return head(:not_found)
      check(asset) unless staff? || uploader?(asset)
      send_asset(asset, params[:style], shared: false)
    end

    # The old extension's address for a download, such as /downloads/12.
    def old
      asset = OldDownload.find_by(id: params[:id])&.asset
      asset ? redirect_to(asset.address) : head(:not_found)
    end

    private

    def staff? = !!(current_user && Viewer.new(current_user).staff?)
    def uploader?(asset) = !!(current_user && asset.created_by_id == current_user.id)

    def check(asset)
      raise RadiantReader::ReaderError::LoginRequired, t("radiant_downloads.sign_in") unless current_reader
      raise RadiantReader::ReaderError::ActivationRequired, t("reader_extension.activation_required") unless current_reader.activated?
      return if asset.open_to?(current_reader)

      @groups_with_access = RadiantReader::Group.visible_to(current_reader).where(id: asset.group_ids)
      raise RadiantReader::ReaderError::AccessDenied, t("radiant_downloads.denied")
    end

    # A picture in a page or email has nobody to ask to sign in, and would
    # be where they were sent once they did.
    %i[login_required activation_required].each do |refusal|
      define_method(refusal) do |error|
        next head(:forbidden) if in_a_page?

        # The address ends in the file's own type, not a page's.
        request.format = :html
        super(error)
      end
    end

    # Drawn by the reader's controller, whose links the page uses, as on
    # the site's pages (its SiteControllerExtensions).
    def access_denied(error)
      return head(:forbidden) if in_a_page?

      flash.now[:explanation] = t("reader_extension.access_denied")
      flash.now[:notice] = error.message
      expires_now
      render status: :forbidden, content_type: "text/html", html: RadiantReader::ApplicationController.renderer.new(request.env).render(
        template: "radiant_reader/shared/not_allowed", layout: "radiant",
        assigns: { message: error.message, radiant_layout: Radiant::Config["reader.layout"], groups_with_access: @groups_with_access }
      )
    end

    def in_a_page? = %w[image audio video].include?(request.headers["Sec-Fetch-Dest"])
  end
end
