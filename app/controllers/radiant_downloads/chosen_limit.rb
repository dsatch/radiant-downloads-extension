module RadiantDownloads
  # Reading a limit from a form: access, and group_ids of the groups the
  # user can choose.
  module ChosenLimit
    private

    def viewer = @viewer ||= Viewer.new(current_user)

    def chosen_limit(fields, page)
      return unless fields.is_a?(ActionController::Parameters) && LimitedAsset::CHOICES.include?(fields[:access])

      ids = fields[:access] == "groups" ? Array(fields[:group_ids]).map(&:to_i) & viewer.groups(page).map(&:id) : []
      { access: fields[:access], group_ids: ids }
    end
  end
end
