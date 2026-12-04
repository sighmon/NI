require 'rails_helper'

RSpec.describe 'Admin report links', type: :feature do
  include Warden::Test::Helpers

  it 'positions the linked export controls below the fixed navbar', js: true do
    FactoryBot.create(:published_issue)
    login_as FactoryBot.create(:admin_user), scope: :user
    page.driver.url_allowlist = [%r{\Ahttp://127\.0\.0\.1:\d+/}]
    page.current_window.resize_to(800, 400)
    visit admin_settings_path
    click_link 'Users CSV'
    expect(page).to have_current_path(admin_root_path)
    expect(page.evaluate_script('location.hash')).to eq('#users_csv')
    expect(page.evaluate_script(<<~JS)).to be(true)
      document.querySelector('#users_csv a').getBoundingClientRect().top >=
        document.querySelector('.navbar.fixed-top').getBoundingClientRect().bottom
    JS
  end
end
