class Admin::SettingsController < Admin::BaseController

  # Cancan authorisation
  # load_and_authorize_resource

  def index
    @updated_at_by_name = Settings.pluck(:var, :updated_at).to_h
    names = @updated_at_by_name.keys
    @read_only_names = (Settings.keys | names).grep(Settings::ADMIN_READ_ONLY_KEY).sort
    @settings = Settings.where(var: names - @read_only_names - ['site_wide_notification']).order(:var)
  end

  def update
    if params[:id] == 'site_wide_notification'
      return head :bad_request unless params[:value].is_a?(String)

      Settings.site_wide_notification = params[:value]
    else
      return head :forbidden if Settings::ADMIN_READ_ONLY_KEY.match?(params[:id])

      setting = Settings.find_by!(var: params[:id])
      setting.update!(value: params[:value].to_i)
    end
    redirect_to admin_settings_path, notice: 'Setting was successfully updated.'
  end  

end
