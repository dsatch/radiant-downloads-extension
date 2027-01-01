require "radiant/extension"
require "radiant_downloads/editor_forms"

module RadiantDownloads
  # Downloads as a Radiant extension (Rails engine): assets that only
  # signed-in readers, or readers in some groups, can open.
  class Engine < Rails::Engine
    include Radiant::Extension

    extension_name "Downloads"
    description    "Limits who can open an asset to signed-in readers or reader groups."
    version        RadiantDownloads::VERSION
    url            "https://github.com/dsatch/radiant-downloads-extension"

    # Limited files are at the same addresses as the rest, but served by a
    # controller that knows who's signed in. This route has to be ahead of
    # the assets extension's; if it weren't, that would refuse them
    # (Asset#public_file?).
    initializer "radiant_downloads.routes", before: "radiant_clipped.routes" do |app|
      app.routes.prepend do
        constraints LimitedFile do
          get "system/assets/:id/:style/:filename", to: "radiant_downloads/files#show", format: false, as: :limited_asset_file,
                                                    constraints: { id: /\d+/, filename: %r{[^/]+} }
        end
        # The old extension's addresses.
        get "downloads/:id", to: "radiant_downloads/files#old", as: :download, constraints: { id: /\d+/ }
      end
    end

    # Whether an address is a limited file's.
    module LimitedFile
      def self.matches?(request)
        RadiantClipped::Asset.limited.exists?(id: request.path_parameters[:id])
      end
    end

    # Where the extension reaches into the others:
    # - assets have a limit (LimitedAsset), set in the Assets tab and the
    #   page form's upload popup (AssetLimitForms), and saved with a page
    #   (PageAssetLimits); the forms are drawn by AssetsHelper;
    # - ::Page gains the r:download tags.
    config.to_prepare do
      RadiantClipped::Asset.include(LimitedAsset) unless RadiantClipped::Asset < LimitedAsset
      { RadiantClipped::Admin::AssetsController => AssetLimitForms, ::Admin::PagesController => PageAssetLimits,
        RadiantClipped::Admin::PageAttachmentsController => ShownAttachments, RadiantClipped::AssetsHelper => AssetsHelper
      }.each { |place, addition| place.prepend(addition) unless place < addition }
      ::Page.include(DownloadTags) unless ::Page < DownloadTags
      Engine.add_admin_regions
      EditorForms.add
    end

    def self.add_admin_regions(admin = ::Radiant::AdminUI.instance)
      RadiantClipped::Engine.add_admin_regions(admin)
      region = admin.asset.edit[:extended_metadata]
      partial = "radiant_downloads/admin/asset_access"
      region << partial unless region.include?(partial)
    end
  end
end
