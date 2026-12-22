require_relative "test_helper"

class OldDownloadsTest < ActionDispatch::IntegrationTest
  setup do
    @members = group("Members")
    @folder = "#{FOLDER}/secure"
    FileUtils.rm_rf(@folder)
  end

  def old(id, name, groups: [], file: "file #{id}.txt", content: "old #{id}", **attributes)
    Old.create!(id:, name:, document_file_name: file, created_at: 9.years.ago, updated_at: 8.years.ago, **attributes).tap do
      groups.each { |g| RadiantReader::Permission.create!(group_id: g.id, permitted_type: "Download", permitted_id: id) }
      next unless content

      FileUtils.mkdir_p("#{@folder}/#{id}")
      File.binwrite("#{@folder}/#{id}/#{file}", content)
    end
  end

  def import = RadiantDownloads::FileImport.new(@folder).run

  test "old downloads become assets with their groups, at their old addresses" do
    boss = user("boss", admin: true)
    rules = old(12, "Rules", groups: [@members], description: "<p>#{"Long " * 80}</p>", created_by_id: boss.id)
    old(13, "", content: "for anyone signed in")
    old(14, "Gone", content: nil)
    gone = group("Gone")
    old(15, "Orphan", groups: [gone])
    gone.delete
    Radiant::Config["assets.max_asset_size"] = 0
    result = import
    assert_equal [[12, 13, 15], 0, [14]], [result.imported.map(&:id), result.already, result.missing.map(&:id)]
    made = rules.reload.asset
    assert_equal ["Rules", "groups", [@members], boss.id, "file_12.txt"], [made.title, made.access, made.groups.to_a, made.created_by_id, made.asset_file_name]
    assert_in_delta 8.years.ago, made.updated_at, 60
    assert_equal "signed_in", Old.find(13).asset.access
    assert_equal "file_13", Old.find(13).asset.title
    assert_not Old.find(15).asset.open_to?(reader("Bob"))
    again = import
    assert_equal [0, 3], [again.imported.size, again.already]

    sign_in reader("Ann", groups: [@members])
    get "/downloads/12"
    assert_redirected_to made.address
    follow_redirect!
    assert_equal "old 12", response.body
    ["/downloads/14", "/downloads/99"].each do |address|
      get address
      assert_response :not_found
    end
  end

  test "a folder in a file's name can't lead elsewhere" do
    File.binwrite("#{FOLDER}/outside.txt", "no")
    FileUtils.mkdir_p("#{@folder}/20")
    old(20, "Bad", file: "../../outside.txt", content: nil)
    assert_equal [20], import.missing.map(&:id)
  end

  test "the tags" do
    old(12, "Rules & more", groups: [@members], description: "<b>All</b> of them")
    old(16, "Logo", groups: [@members], file: "logo.png", content: File.binread(picture))
    import
    list = limited(@members, title: "List", caption: "A <list>")
    limited(@members, title: "Photo", path: picture)
    asset(text_file("open.txt"), title: "Open")
    home = page
    say = ->(text) { home.reload.send(:parse, text) }
    rules = Old.find(12).asset
    assert_equal "List,Rules &amp; more,Logo,", say.(%(<r:group name="Members"><r:group:downloads:each><r:download:title />,</r:group:downloads:each></r:group>)).then { |t| t.split(",").sort_by { %w[List Rules Logo].index(_1[/\w+/]) }.join(",") + "," }
    assert_equal "yes", say.(%(<r:group name="Members"><r:group:if_downloads>yes</r:group:if_downloads><r:group:unless_downloads>no</r:group:unless_downloads></r:group>))
    group("Empty")
    assert_equal "no", say.(%(<r:group name="Empty"><r:group:if_downloads>yes</r:group:if_downloads><r:group:unless_downloads>no</r:group:unless_downloads></r:group>))
    assert_equal rules.address, say.(%(<r:download:url id="12" />))
    assert_equal %(<a href="#{rules.address}" class="pdf">Rules &amp; more</a>), say.(%(<r:download:link id="12" class="pdf" />))
    assert_equal %(<a href="#{list.address}">here</a>), say.(%(<r:download:link title="List">here</r:download:link>))
    assert_equal "<b>All</b> of them", say.(%(<r:download:description id="12" />))
    assert_equal "A &lt;list&gt;", say.(%(<r:download:description title="List" />))
    assert_equal "Rules &amp; more", say.(%(<r:download:name id="12" />))
    assert_equal "", say.(%(<r:download:link id="99" /><r:download:url title="Open" />))
  end

  test "a signed-in reader's own list" do
    limited(@members, title: "Rules")
    asset(text_file("signed.txt"), title: "Handbook", access: "signed_in")
    limited(group("Council"), title: "Minutes", path: text_file("minutes.txt"))
    page(body: %(<r:reader><r:reader:if_downloads>some:</r:reader:if_downloads><r:reader:downloads:each>[<r:download:title />]</r:reader:downloads:each><r:reader:unless_downloads>none</r:reader:unless_downloads></r:reader>),
         layout: Layout.create!(name: "Plain", content: "<r:content />"), groups: [@members])
    sign_in reader("Ann", groups: [@members])
    get "/"
    assert_equal "some:[Handbook][Rules]", response.body.strip
  end
end
