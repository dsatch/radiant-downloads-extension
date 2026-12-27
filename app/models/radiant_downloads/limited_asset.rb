module RadiantDownloads
  # Who can open an asset (Dean, 22 December 2026): anyone, unless someone
  # chooses otherwise.
  #
  # It's stored apart from the groups, so a file limited to a group that's
  # later deleted stays closed, rather than opening to everyone.
  module LimitedAsset
    extend ActiveSupport::Concern

    CHOICES = %w[anyone signed_in groups staff].freeze
    # Only administrators and designers, who alone can choose it (Dean, 28
    # December 2026), for a file such as a list of people.
    STAFF = "staff".freeze

    # In place of the asset's own answer, which is always yes.
    module Closed
      def public_file? = !limited?
    end

    included do
      prepend Closed
      has_many :permissions, as: :permitted, dependent: :destroy, class_name: "RadiantReader::Permission"
      has_many :groups, through: :permissions, class_name: "RadiantReader::Group"
      has_one :old_download, class_name: "RadiantDownloads::OldDownload", foreign_key: :asset_id, inverse_of: :asset, dependent: :nullify

      validates :access, inclusion: { in: CHOICES }
      validate(on: :create) { errors.add(:base, :no_groups) if access == "groups" && groups.empty? }

      scope :limited, -> { where.not(access: "anyone") }
      scope :limited_to, lambda { |group_ids|
        permitted = RadiantReader::Permission.where(permitted_type: polymorphic_name, group_id: group_ids)
        where(access: "groups", id: permitted.select(:permitted_id))
      }
      # What the reader can open that isn't open to anyone.
      scope :limited_for, ->(reader) { reader ? where(access: "signed_in").or(limited_to(reader.group_ids)) : none }
      # What a user is shown in the admin (see Viewer).
      scope :shown_to, lambda { |viewer|
        next all if viewer.staff?

        where(access: "anyone").or(limited_for(viewer.reader)).or(where(created_by_id: viewer.user.id))
      }
    end

    def limited? = access != "anyone"

    def open_to?(reader)
      return true unless limited?
      return false unless reader&.activated?

      return reader.is_admin? if access == STAFF

      reader.is_admin? || access == "signed_in" || group_ids.intersect?(reader.group_ids)
    end

    # Sets the limit of a saved asset. False, and nothing changes, if it's
    # for groups and there are none.
    def limit(access, group_ids)
      return false unless CHOICES.include?(access)
      return false if access == "groups" && group_ids.empty?

      transaction do
        self.group_ids = access == "groups" ? group_ids : []
        update_columns(access:)
      end
      true
    end

    # Its limit in brief, to tell whether it's been changed.
    def limit_mark = [access, *group_ids.sort].join("-")

    # Whether everyone who can see the page can open the file.
    def open_to_all_of?(page)
      return true unless limited?

      levels = page.group_chain.reject(&:empty?)
      return levels.any? if access == "signed_in"

      levels.any? { |level| (level - group_ids).empty? }
    end
  end
end
