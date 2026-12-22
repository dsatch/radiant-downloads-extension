module RadiantDownloads
  # A Radiant user, for what they may do with limited assets.
  # Administrators and designers can do anything. Anyone else, such as a
  # branch administrator, sees the files their reader can open and those
  # they uploaded, and can limit the ones they uploaded, to groups they're
  # in or groups of a page they can edit.
  class Viewer
    attr_reader :user

    def initialize(user) = @user = user
    def staff? = user.admin? || user.designer?
    def reader = @reader ||= RadiantReader::Reader.for_user(user)

    # The groups they can choose, for a file on page.
    def groups(page = nil)
      return RadiantReader::Group.reorder(:name) if staff?

      RadiantReader::Group.where(id: reader.group_ids | page_group_ids(page)).reorder(:name)
    end

    def may_see?(asset) = RadiantClipped::Asset.shown_to(self).exists?(id: asset.id)

    # Not one an administrator has limited to a group they can't choose, as
    # they'd remove it without knowing.
    def may_limit?(asset, page = nil)
      return true if staff?

      asset.created_by_id == user.id && (asset.group_ids - groups(page).map(&:id)).empty? && !(asset.access == "groups" && asset.group_ids.empty?)
    end

    private

    def page_group_ids(page)
      return [] unless page
      return [] if page.respond_to?(:editable_by_reader?) && !page.editable_by_reader?(reader)

      page.group_chain.flatten
    end
  end
end
