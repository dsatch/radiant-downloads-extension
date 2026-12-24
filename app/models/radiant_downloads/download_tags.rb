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
      Renders the contained elements only if the group has any downloads: files limited to it,
      other than pictures.

      *Usage:*

      <pre><code><r:group:if_downloads>...</r:group:if_downloads></code></pre>
    }
    tag("group:if_downloads") { |tag| tag.expand if DownloadTags.for_group(tag).exists? }

    desc %{
      Renders the contained elements only if the group does not have any downloads.

      *Usage:*

      <pre><code><r:group:unless_downloads>...</r:group:unless_downloads></code></pre>
    }
    tag("group:unless_downloads") { |tag| tag.expand unless DownloadTags.for_group(tag).exists? }

    desc %{
      Gives access to the group's downloads. It renders nothing itself; see
      @<r:group:downloads:each>@.

      *Usage:*

      <pre><code><r:group:downloads><r:each>...</r:each></r:group:downloads></code></pre>
    }
    tag("group:downloads") { |tag| tag.expand if tag.locals.group }

    desc %{
      Cycles through the group's downloads, the latest changed first: the files limited to it in
      the Assets tab, other than pictures. Inside this tag, @<r:download>@ tags refer to each
      file in turn.

      See @<r:group>@ for which group that is; usually it is the one whose home page this is.
      Anyone who can see the page sees the list, but only those the files are limited to can
      open them.

      *Usage:*

      <pre><code><r:group:downloads:each>
        <r:download:link />
      </r:group:downloads:each></code></pre>
    }
    tag("group:downloads:each") { |tag| DownloadTags.each(tag, DownloadTags.for_group(tag)) }

    desc %{
      Renders the contained elements only if the reader has any downloads: files limited to one
      of their groups, or to anyone signed in, other than pictures.

      *Usage:*

      <pre><code><r:reader:if_downloads>...</r:reader:if_downloads></code></pre>
    }
    tag("reader:if_downloads") { |tag| tag.expand if DownloadTags.for_reader(tag).exists? }

    desc %{
      Renders the contained elements only if the reader does not have any downloads. Like every
      @<r:reader>@ tag, it renders nothing if nobody is signed in.

      *Usage:*

      <pre><code><r:reader:unless_downloads>...</r:reader:unless_downloads></code></pre>
    }
    tag("reader:unless_downloads") { |tag| tag.expand unless DownloadTags.for_reader(tag).exists? }

    desc %{
      Gives access to the reader's downloads. It renders nothing itself; see
      @<r:reader:downloads:each>@.

      *Usage:*

      <pre><code><r:reader:downloads><r:each>...</r:each></r:reader:downloads></code></pre>
    }
    tag("reader:downloads") { |tag| tag.expand }

    desc %{
      Cycles through the downloads the reader can open, the latest changed first: files limited
      to one of their groups, or to anyone signed in, other than pictures. Inside this tag,
      @<r:download>@ tags refer to each file in turn. See @<r:reader>@ for which pages know who
      is signed in.

      *Usage:*

      <pre><code><r:reader:downloads:each>
        <r:download:link />
      </r:reader:downloads:each></code></pre>
    }
    tag("reader:downloads:each") { |tag| DownloadTags.each(tag, DownloadTags.for_reader(tag)) }

    desc %{
      Gives access to one download. It renders nothing itself; join the names of the tags below
      to it, as in @<r:download:link />@.

      Inside a loop such as @<r:group:downloads:each>@ it is the download being listed. Outside
      one, each tag below needs the @id@ of a download from the old site, or the @title@ of a
      limited asset. For any other asset, use @<r:asset:link />@.

      *Usage:*

      <pre><code><r:download:link title="Newsletter 12" /></code></pre>
    }
    tag("download") { |tag| tag.expand }

    %w[title name].each do |name|
      desc %{
        Renders the title of the current download.

        *Usage:*

        <pre><code><r:download:#{name} [id="4"] /></code></pre>
      }
      tag("download:#{name}") { |tag| DownloadTags.escape(DownloadTags.find(tag)&.title) }
    end

    desc %{
      Renders the description of the current download: the one it had on the old site or, without
      one, the asset's caption.

      *Usage:*

      <pre><code><r:download:description [id="4" or title="download title"] /></code></pre>
    }
    tag "download:description" do |tag|
      download = DownloadTags.find(tag)
      # As it was typed, HTML included, as before: only Radiant users wrote them.
      download&.old_download&.description.presence || DownloadTags.escape(download&.caption)
    end

    desc %{
      Renders the address of the current download. Anyone who follows it must be signed in and
      allowed to open the file.

      *Usage:*

      <pre><code><a href="<r:download:url id="4" />">...</a></code></pre>
    }
    tag("download:url") { |tag| DownloadTags.find(tag)&.address }

    desc %{
      Renders a link to the current download. The link's text is the download's title or, in a
      double tag, what is between the tags. Attributes such as @class@ are passed on to the HTML
      @a@ tag.

      *Usage:*

      <pre><code><r:download:link [id="4" or title="download title"] [class="name"] /></code></pre>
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
