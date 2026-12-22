module RadiantDownloads
  # Fills in the assets extension's openings for limits (its AssetsHelper).
  module AssetsHelper
    def asset_note(asset)
      return super unless asset.limited?

      tag.span("🔒 #{limit_words(asset)}", class: "asset_limit", title: limit_words(asset))
    end

    def asset_filter
      tag.label(check_box_tag("filter[]", "limited", Array(params[:filter]).include?("limited"), id: nil) + tag.span(t("radiant_downloads.limited")))
    end

    def attachment_fields(attachment)
      render "radiant_downloads/admin/attachment_access", asset: attachment.asset, page: attachment.page, viewer: Viewer.new(current_user)
    end

    def upload_fields(page) = render("radiant_downloads/admin/upload_access", page:, viewer: Viewer.new(current_user))

    # Who can open it, in words.
    def limit_words(asset)
      return t("radiant_downloads.#{asset.access}") unless asset.access == "groups"

      asset.groups.map(&:name).sort.to_sentence.presence || t("radiant_downloads.nobody")
    end
  end
end
