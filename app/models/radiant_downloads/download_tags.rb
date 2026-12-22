module RadiantDownloads
  # The old extension's r:download tags, for limited assets. An id is an
  # old download's number: for an asset's, use r:asset:link.
  module DownloadTags
    include ::Radiant::Taggable

    # A group's files: those limited to it, but not pictures, which are
    # usually in a page, unless they were downloads on the old site.
    def self.of(assets)
      pictures = RadiantClipped::Asset.of_types(["image"]).where.not(id: OldDownload.where.not(asset_id: nil).select(:asset_id))
      assets.where.not(id: pictures.select(:id)).order(updated_at: :desc, created_at: :desc, id: :desc)
    end

    def self.for_group(tag) = tag.locals.group ? of(RadiantClipped::Asset.limited_to(tag.locals.group.id)) : RadiantClipped::Asset.none
    def self.for_reader(tag) = of(RadiantClipped::Asset.limited_for(tag.locals.reader))

    def self.each(tag, assets)
      assets.to_a.map do |asset|
        tag.locals.download = asset
        tag.expand
      end.join
    end

    def self.find(tag)
      return tag.locals.download if tag.locals.download

      if (id = tag.attr["id"]) then OldDownload.find_by(id:)&.asset
      elsif (title = tag.attr["title"]) then RadiantClipped::Asset.limited.order(:id).find_by(title:)
      end
    end

    def self.escape(text) = ERB::Util.html_escape(text.to_s).to_str

    desc %{
      Expands if this group has any downloads: files limited to it, other than pictures.

      <pre><code><r:group:if_downloads>...</r:group:if_downloads></code></pre>
    }
    tag("group:if_downloads") { |tag| tag.expand if DownloadTags.for_group(tag).exists? }

    desc %{
      Expands if this group does not have any downloads.

      <pre><code><r:group:unless_downloads>...</r:group:unless_downloads></code></pre>
    }
    tag("group:unless_downloads") { |tag| tag.expand unless DownloadTags.for_group(tag).exists? }

    tag("group:downloads") { |tag| tag.expand if tag.locals.group }

    desc %{
      Cycles through all downloads for the current group.
      (which will only be defined if this is the home page for a group)

      *Usage:*
      <pre><code><r:group:downloads:each>...</r:group:downloads:each></code></pre>
    }
    tag("group:downloads:each") { |tag| DownloadTags.each(tag, DownloadTags.for_group(tag)) }

    desc %{
      Expands if the current reader has any downloads: files for their groups, or for anyone signed in, other than pictures.

      <pre><code><r:reader:if_downloads>...</r:reader:if_downloads></code></pre>
    }
    tag("reader:if_downloads") { |tag| tag.expand if DownloadTags.for_reader(tag).exists? }

    desc %{
      Expands if the current reader does not have any downloads.

      <pre><code><r:reader:unless_downloads>...</r:reader:unless_downloads></code></pre>
    }
    tag("reader:unless_downloads") { |tag| tag.expand unless DownloadTags.for_reader(tag).exists? }

    tag("reader:downloads") { |tag| tag.expand }

    desc %{
      Cycles through all downloads for the current reader.

      *Usage:*
      <pre><code><r:reader:downloads:each>...</r:reader:downloads:each></code></pre>
    }
    tag("reader:downloads:each") { |tag| DownloadTags.each(tag, DownloadTags.for_reader(tag)) }

    desc %{
      The root 'download' tag is not meant to be called directly.
      Use the tags below it, such as <pre><code><r:download:url /></code></pre>
      Outside a loop they take the id of a download from the old site, or the title of a limited asset.
      For any other asset, use r:asset:link.
    }
    tag("download") { |tag| tag.expand }

    %w[title name].each do |name|
      desc %{
        Returns title of current download.

        *Usage:*
        <pre><code><r:download:#{name} /></code></pre>
      }
      tag("download:#{name}") { |tag| DownloadTags.escape(DownloadTags.find(tag)&.title) }
    end

    desc %{
      Returns description of current download.

      *Usage:*
      <pre><code><r:download:description /></code></pre>
    }
    tag "download:description" do |tag|
      download = DownloadTags.find(tag)
      # As it was typed, HTML included, as before: only Radiant users wrote them.
      download&.old_download&.description.presence || DownloadTags.escape(download&.caption)
    end

    desc %{
      Returns the secure url of the current download.

      *Usage:*
      <pre><code><a href="<r:download:url id="4" />">...</a></code></pre>
    }
    tag("download:url") { |tag| DownloadTags.find(tag)&.address }

    desc %{
      Returns a link to the current download.
      Attributes and enclosed link text are passed through in the usual way.

      *Usage:*
      <pre><code><r:download:link /></code></pre>
    }
    tag "download:link" do |tag|
      next unless (download = DownloadTags.find(tag))

      tag.locals.download = download
      attributes = tag.attr.except("id", "title").map { |name, value| %( #{name.downcase}="#{DownloadTags.escape(value)}") }.join
      text = tag.double? ? tag.expand : DownloadTags.escape(download.title)
      %(<a href="#{download.address}"#{attributes}>#{text}</a>)
    end
  end
end
