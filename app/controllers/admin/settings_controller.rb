class Admin::SettingsController < Admin::BaseController

  # Cancan authorisation
  # load_and_authorize_resource

  def index
    @updated_at_by_name = Settings.pluck(:var, :updated_at).to_h
    names = @updated_at_by_name.keys
    @read_only_names = (Settings.keys | names).grep(Settings::ADMIN_READ_ONLY_KEY).sort
    @settings = Settings.where(var: names - @read_only_names - Settings::SITE_NOTICE_KEYS).order(:var)
  end

  def update
    if params[:id] == 'site_wide_notification'
      update_site_wide_notification
    else
      return head :forbidden if Settings::SITE_NOTICE_KEYS.include?(params[:id])
      return head :forbidden if Settings::ADMIN_READ_ONLY_KEY.match?(params[:id])

      setting = Settings.find_by!(var: params[:id])
      setting.update!(value: params[:value].to_i)
      redirect_to admin_settings_path, notice: 'Setting was successfully updated.'
    end
  end

  private

  def update_site_wide_notification
    return head :bad_request unless params[:value].is_a?(String)

    if params[:value].length > Settings::SITE_WIDE_NOTIFICATION_MAX_LENGTH
      return redirect_to admin_settings_path,
        alert: "Site-wide notification must be #{Settings::SITE_WIDE_NOTIFICATION_MAX_LENGTH} characters or fewer."
    end

    path = params.fetch(:notification_path, '')
    return head :bad_request unless path.is_a?(String)

    path = params[:value].blank? ? '' : path.strip
    if path.present? && !Settings.valid_notice_path?(path)
      return redirect_to admin_settings_path, alert: 'Use a page path such as /closing or leave the link blank.'
    end

    Settings.transaction do
      # An unchanged message still needs a new publication id when only the link changes.
      previous_publication = Settings.find_by(var: 'site_wide_notification')&.updated_at
      Settings.site_wide_notification = params[:value]
      Settings.site_wide_notification_path = path
      notice = Settings.find_by!(var: 'site_wide_notification')
      notice.touch if notice.updated_at == previous_publication
    end
    redirect_to admin_settings_path, notice: 'Setting was successfully updated.'
  end

end
