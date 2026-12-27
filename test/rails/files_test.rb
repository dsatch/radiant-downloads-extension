require_relative "test_helper"

class FilesTest < ActionDispatch::IntegrationTest
  setup do
    @members, @council = group("Members"), group("Council")
    @file = limited(@members)
  end

  def refused_picture = get(@file.address, headers: { "Sec-Fetch-Dest" => "image" })

  test "a file is open to anyone unless it's limited" do
    get asset(text_file("open.txt")).address
    assert_response :success
    assert_match "public", response.headers["Cache-Control"]
    assert_nil response.headers["Set-Cookie"]
  end

  test "a visitor is asked to sign in, and comes back to the file" do
    get @file.address
    assert_redirected_to "http://www.example.com/account/login"
    refute_match "Hello", response.body
    sign_in reader("Ann", groups: [@members])
    assert_redirected_to @file.address
    follow_redirect!
    assert_equal "Hello", response.body
    assert_equal "text/plain", response.media_type
    assert_equal "private, no-cache", response.headers["Cache-Control"].split(", ").sort.reverse.join(", ")
  end

  test "a reader in none of its groups is told which can" do
    Radiant::Config["reader.directory_visibility"] = "public"
    Layout.create!(name: "Site", content: "<r:content />")
    Radiant::Config["reader.layout"] = "Site"
    sign_in reader("Bob", groups: [@council])
    get @file.address
    assert_response :forbidden
    assert_equal "text/html", response.media_type
    refute_match "Hello", response.body
    assert_select ".groups_with_access li", /Members/
    refused_picture
    assert_response :forbidden
  end

  test "someone not activated yet can't open one" do
    sign_in reader("New", groups: [@members], activated: false)
    get @file.address
    assert_response :redirect
    refused_picture
    assert_response :forbidden
  end

  test "a picture just isn't shown, at any size" do
    @file = limited(@members, path: picture)
    refused_picture
    assert_response :forbidden
    [nil, "thumbnail", "icon"].each do |style|
      get @file.thumbnail(style || "original")
      assert_response :redirect, style
    end
    sign_in reader("Ann", groups: [@members])
    get @file.thumbnail("thumbnail")
    assert_equal ["image/png", 200], [response.media_type, response.status]
  end

  test "leaving the group closes it, though the browser has a copy" do
    ann = reader("Ann", groups: [@members])
    sign_in ann
    2.times { get @file.address } # the first has the sign-in notice waiting
    etag = response.headers["ETag"]
    get @file.address, headers: { "If-None-Match" => etag }
    assert_response :not_modified
    ann.groups = []
    get @file.address, headers: { "If-None-Match" => etag, "Sec-Fetch-Dest" => "image" }
    assert_response :forbidden
  end

  test "a file for anyone signed in" do
    @file = asset(access: "signed_in")
    get @file.address
    assert_response :redirect
    sign_in reader("Bob")
    get @file.address
    assert_equal "Hello", response.body
  end

  test "a file whose group is deleted stays closed" do
    @members.destroy
    refused_picture
    assert_response :forbidden
    sign_in reader("Bob")
    refused_picture
    assert_response :forbidden
    assert_not @file.reload.public_file?
  end

  test "designers can open any, and others who work on the site only theirs" do
    ed = user("editor")
    mine = limited(@council, path: text_file("mine.txt"))
    mine.update_columns(created_by_id: ed.id)
    sign_in_user ed
    refused_picture
    assert_response :forbidden
    get mine.address
    assert_response :success
    reset!
    sign_in_user user("designer", designer: true)
    get @file.address
    assert_response :success
  end

  test "a file only administrators and designers can open" do
    @file = asset(text_file("people.txt", "Names"), access: "staff")
    refused_picture
    assert_response :forbidden
    sign_in reader("Ann", groups: [@members])
    get @file.address
    assert_response :forbidden
    refute_includes response.body, "Names"
    assert_empty Asset.limited_for(Reader.find_by(name: "Ann")).where(id: @file.id)
    ed = user("editor")
    @file.update_columns(created_by_id: user("other").id)
    { ed => 403, user("boss", admin: true) => 200, user("designer", designer: true) => 200 }.each do |who, status|
      reset!
      sign_in_user who
      get @file.address
      assert_equal status, response.status, who.login
    end
    viewer = RadiantDownloads::Viewer.new(ed)
    @file.update_columns(created_by_id: ed.id)
    refute viewer.may_limit?(@file), "nor can someone else open it up"
    refute_includes viewer.choices, "staff"
  end

  test "the assets extension won't serve one itself" do
    refute @file.public_file?
    routes = Rails.application.routes.recognize_path(asset.address)
    assert_equal "radiant_clipped/files", routes[:controller]
  end

  test "a wrong name or number isn't found" do
    get @file.address.sub("rules", "other")
    assert_response :not_found
    get "/system/assets/999999/original/rules.txt"
    assert_response :not_found
  end
end
