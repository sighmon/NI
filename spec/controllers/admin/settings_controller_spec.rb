require 'rails_helper'

describe Admin::SettingsController, type: :controller do

  context "as an admin user" do
    render_views

    it 'lists generated settings without their contents and rejects edits' do
      sign_in FactoryBot.create(:admin_user)
      Settings.users_csv = 'private export contents'
      get :index
      expect(response.body).to include('Users CSV', 'Subscriber stats', 'Not generated yet')
      expect(response.body).to have_link('Users CSV', href: admin_users_download_csv_path(format: :csv, type: 'users_all'))
      expect(response.body).to have_link('Subscriber stats', href: admin_root_path(anchor: 'subscriber_stats'))
      expect(response.body).to have_link('Current digital subscribers CSV', href: admin_root_path(anchor: 'current_digital_subscribers_csv'))
      expect(response.body).not_to include('private export contents', admin_setting_path('users_csv'))
      put :update, params: { id: 'users_csv', value: '0' }
      expect(response).to have_http_status(:forbidden)
      expect(Settings.find_by!(var: 'users_csv').value).to eq('private export contents')
    end

    it 'rejects a non-string notice and preserves the current publication' do
      sign_in FactoryBot.create(:admin_user)
      Settings.site_wide_notification = 'Scheduled maintenance'
      put :update, params: { id: 'site_wide_notification', value: ['Replacement'] }
      expect(response).to have_http_status(:bad_request)
      expect(Settings.published_site_notice.value).to eq('Scheduled maintenance')
    end

    describe "GET 'index'" do
      it "returns http success" do
        user = FactoryBot.create(:admin_user)
        sign_in user
        get 'index'
        expect(response).to be_successful
      end
    end
  end

  context "as a manager user" do
    describe "GET 'index'" do
      it "returns http success" do
        user = FactoryBot.create(:manager_user)
        sign_in user
        get 'index'
        expect(response).to be_successful
      end
    end
  end

  context "as a guest user" do
    describe "GET 'index'" do
      it "returns http success" do
        user = FactoryBot.create(:user)
        sign_in user
        get 'index'
        expect(response).not_to be_successful
      end
    end
  end

end
