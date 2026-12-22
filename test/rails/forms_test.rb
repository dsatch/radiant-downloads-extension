require_relative "test_helper"

class FormsTest < ActionDispatch::IntegrationTest
  setup do
    @members, @council, @north = group("Members"), group("Council"), group("Northland")
    @boss = user("boss", admin: true)
    @ed = user("editor", groups: [@north])
    @home = page
    @branch = page("Northland", parent: @home, group_id: @north.id, groups: [@members])
    @other = page("Council", parent: @home, groups: [@council])
  end

  def add(page: nil, name: "new.txt", **fields)
    post "/admin/assets", params: { for_attachment: 1, for_page: page&.id, asset: { files: [upload(text_file(name))], **fields } }, headers: AJAX
  end

  def limits(asset) = [asset.reload.access, asset.groups.map(&:name).sort]

  def save(page, asset, was: asset.limit_mark, **limit)
    put "/admin/pages/#{page.id}", params: { page: { title: page.title }, asset_limits: { asset.id => { was:, **limit } } }
  end

  test "an upload is open to anyone unless a limit is chosen" do
    sign_in_user @boss
    get "/admin/pages/#{@branch.id}/edit"
    assert_select "#upload_asset_form input[name='asset[access]'][value=anyone][checked]"
    assert_select "#upload_asset_form input[name='asset[access]'][checked]", 1
    assert_select "#upload_asset_form .desc", /only for some groups/
    get "/admin/pages/#{@home.id}/edit"
    assert_select "#upload_asset_form .desc", { text: /only for some groups/, count: 0 }
    add
    assert_equal ["anyone", []], limits(Asset.last)
    add(access: "anyone", group_ids: [@members.id])
    assert_equal ["anyone", []], limits(Asset.last), "ticks hidden by choosing anyone don't count"
    add(access: "signed_in")
    assert_equal ["signed_in", []], limits(Asset.last)
    add(access: "groups", group_ids: [@members.id, @council.id])
    assert_equal ["groups", %w[Council Members]], limits(Asset.last)
    assert_select "summary", /Council and Members/
  end

  test "choosing groups without ticking one is refused, not left open" do
    sign_in_user @boss
    assert_no_difference("Asset.count") do
      add(access: "groups")
      assert_response 422
      assert_match "Choose at least one group", response.body
      add(access: "groups", group_ids: [999_999])
      add(access: "rubbish")
    end
  end

  test "the Assets tab's forms" do
    sign_in_user @boss
    get "/admin/assets/new"
    assert_select "input[name='asset[access]'][value=anyone][checked]"
    post "/admin/assets", params: { asset: { files: [upload], access: "groups", group_ids: [@members.id] } }
    made = Asset.last
    assert_equal ["groups", %w[Members]], limits(made)
    open = asset(text_file("open.txt"), title: "Open")
    get "/admin/assets"
    assert_select ".asset_limit", 1
    assert_select "#asset_#{made.id} .asset_limit", /Members/
    get "/admin/assets", params: { filter: ["limited"] }
    assert_select "li.asset", 1
    get "/admin/assets/#{made.id}/edit"
    assert_select "input[name='asset[group_ids][]'][checked]", 1
    put "/admin/assets/#{made.id}", params: { asset: { title: "Rules", access: "groups", group_ids: [@council.id] } }
    assert_equal ["Rules", "groups", ["Council"]], [made.reload.title, *limits(made)]
    put "/admin/assets/#{made.id}", params: { asset: { title: "Lost", access: "groups" } }
    assert_response 422
    assert_equal ["Rules", "groups", ["Council"]], [made.reload.title, *limits(made)]
    put "/admin/assets/#{made.id}", params: { asset: { title: "x" * 256, access: "anyone" } }
    assert_response 422
    assert_equal ["groups", ["Council"]], limits(made), "nothing is saved if part is wrong"
    put "/admin/assets/#{made.id}", params: { asset: { title: "Rules" } }
    assert_equal ["groups", ["Council"]], limits(made)
    put "/admin/assets/#{made.id}", params: { asset: { access: "anyone" } }
    assert_equal ["anyone", []], limits(made)
    assert_equal ["anyone", []], limits(open)
  end

  test "a branch administrator chooses from their groups and those of the page" do
    sign_in_user @ed
    get "/admin/pages/#{@branch.id}/edit"
    names = css_select("#upload_asset_form .asset_access_groups label").map { _1.text.strip }
    assert_equal %w[Members Northland], names
    add(page: @branch, access: "groups", group_ids: [@members.id, @council.id])
    assert_equal ["groups", ["Members"]], limits(Asset.last), "a group not offered is left out"
    [@other, nil].each do |page|
      assert_no_difference("Asset.count") { add(page:, access: "groups", group_ids: [@council.id]) }
      assert_response 422
    end
  end

  test "a branch administrator is shown only files they could open or uploaded" do
    council = limited(@council, title: "Minutes")
    limited(@north, title: "Branch list", path: text_file("list.txt"))
    asset(text_file("open.txt"), title: "Open")
    mine = limited(@council, title: "Mine", path: text_file("mine.txt"))
    mine.update_columns(created_by_id: @ed.id)
    sign_in_user @ed
    get "/admin/assets", params: { picking: 1 }, headers: AJAX
    assert_equal ["Branch list", "Mine", "Open"], css_select(".asset .title").map(&:text).sort
    get "/admin/page_attachments/new", params: { asset_id: council.id }
    assert_response :not_found
    get "/admin/page_attachments/new", params: { asset_id: mine.id }
    assert_response :success
  end

  test "changing a file's limit on the page form" do
    file = asset
    theirs = asset(text_file("theirs.txt"))
    theirs.update_columns(created_by_id: @ed.id)
    elsewhere = asset(text_file("elsewhere.txt"))
    elsewhere.update_columns(created_by_id: @ed.id)
    [file, theirs].each { @branch.page_attachments.create!(asset: _1) }
    sign_in_user @ed
    get "/admin/pages/#{@branch.id}/edit"
    assert_select "[name='asset_limits[#{theirs.id}][access]']"
    assert_select "[name^='asset_limits[#{file.id}]']", 0
    save(@branch, theirs, access: "groups", group_ids: [@members.id])
    assert_equal ["groups", ["Members"]], limits(theirs)
    save(@branch, file, access: "groups", group_ids: [@members.id])
    assert_equal ["anyone", []], limits(file), "not one they uploaded"
    save(@branch, elsewhere, access: "signed_in")
    assert_equal ["anyone", []], limits(elsewhere), "not one on the page"
    save(@branch, theirs, access: "groups")
    assert_match "theirs", flash[:error]
    assert_equal ["groups", ["Members"]], limits(theirs)
    save(@other, theirs, access: "anyone")
    assert_equal ["groups", ["Members"]], limits(theirs), "not a page they can change"
    # An administrator limits it further, to a group they can't choose.
    theirs.limit("groups", [@council.id])
    save(@branch, theirs, access: "anyone")
    assert_equal ["groups", ["Council"]], limits(theirs)
  end

  test "a page form opened earlier doesn't undo a limit made since" do
    file = asset
    @branch.page_attachments.create!(asset: file)
    before = file.limit_mark
    file.limit("groups", [@council.id])
    sign_in_user @boss
    save(@branch, file, was: before, access: "anyone")
    assert_equal ["groups", ["Council"]], limits(file)
  end

  test "the page form says when its readers can't open a file" do
    fits, none = limited(@members, @council), limited(@council, path: text_file("minutes.txt"))
    [fits, none].each { @branch.page_attachments.create!(asset: _1) }
    sign_in_user @boss
    get "/admin/pages/#{@branch.id}/edit"
    assert_select "[data-attachment='#{fits.id}'] .asset_mismatch", 0
    assert_select "[data-attachment='#{none.id}'] .asset_mismatch", 1
    below = page("Below", parent: @branch, groups: [@council])
    assert none.open_to_all_of?(below)
    assert fits.open_to_all_of?(below)
    signed_in = asset(access: "signed_in")
    assert signed_in.open_to_all_of?(@branch)
    assert_not signed_in.open_to_all_of?(@home)
    assert asset.open_to_all_of?(@home)
  end

  test "without page permissions, the tab keeps hidden files from other users" do
    file = limited(@council)
    RadiantClipped::Admin::AssetsController.define_method(:require_page_form) { nil }
    sign_in_user @ed
    ["edit", "remove"].each do |action|
      get "/admin/assets/#{file.id}/#{action}"
      assert_redirected_to "/admin/assets"
    end
    delete "/admin/assets/#{file.id}"
    assert Asset.exists?(file.id)
    open = asset.tap { _1.update_columns(created_by_id: @boss.id) }
    put "/admin/assets/#{open.id}", params: { asset: { title: "Changed", access: "signed_in" } }
    assert_equal ["Changed", "anyone"], [open.reload.title, open.access]
  ensure
    RadiantClipped::Admin::AssetsController.send(:remove_method, :require_page_form)
  end
end
