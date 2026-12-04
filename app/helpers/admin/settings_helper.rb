module Admin::SettingsHelper
  CSV_DOWNLOAD_TYPES = {
    'users_csv' => 'users_all',
    'current_digital_subscribers_csv' => 'users_current',
    'lapsed_digital_subscribers_csv' => 'users_lapsed',
    'lapsed_institution_subscribers_csv' => 'institutions_lapsed',
    'current_paper_subscribers_csv' => 'users_paper',
    'uk_export_csv' => 'uk_export'
  }.freeze

  def read_only_setting_path(name, updated_at)
    type = CSV_DOWNLOAD_TYPES[name]
    return admin_users_download_csv_path(format: :csv, type: type) if type && updated_at
    return admin_root_path(anchor: name) if type || name == 'subscriber_stats'

    admin_root_path
  end
end
