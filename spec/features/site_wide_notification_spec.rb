require 'rails_helper'

RSpec.describe 'Site-wide notification', type: :feature do
  include Warden::Test::Helpers

  it 'lets an admin add and remove a page link without changing the message' do
    login_as FactoryBot.create(:admin_user), scope: :user
    visit admin_settings_path
    form = "form[action='#{admin_setting_path(:site_wide_notification)}']"
    within(form) do
      fill_in 'Site-wide notification', with: 'Closing dates'
      fill_in 'Page link (optional)', with: '/closing'
      click_button 'Save'
    end
    within('[data-site-wide-notification]') do
      expect(page).to have_link('Closing dates', href: '/closing')
    end
    within(form) do
      expect(page).to have_field('Page link (optional)', with: '/closing')
      fill_in 'Page link (optional)', with: ''
      click_button 'Save'
    end
    within('[data-site-wide-notification]') do
      expect(page).to have_text('Closing dates')
      expect(page).to have_no_link
    end
  end

  it 'links the banner padding and keeps the close button independent', js: true do
    page.driver.url_allowlist = [%r{\Ahttp://127\.0\.0\.1:\d+/}]
    Settings.site_wide_notification = 'Reset your password'
    Settings.site_wide_notification_path = new_user_password_path
    visit new_user_session_path
    notice = '[data-site-wide-notification]'
    banner = find(".flash-notifications #{notice}")
    banner.execute_script('this.getAnimations().forEach(animation => animation.finish())')
    link = banner.find('a')
    link.hover
    expect(link).to match_style('font-weight' => banner.style('font-weight')['font-weight'], 'text-decoration-line' => 'none')
    banner.click(x: 5, y: 5)
    expect(page).to have_current_path(new_user_password_path)
    within(notice) { find('button').click }
    expect(page).to have_no_css(notice)
    expect(page).to have_current_path(new_user_password_path)
  end

  it 'dismisses a linked notice when tapping beside the cross on a phone', js: true do
    page.driver.url_allowlist = [%r{\Ahttp://127\.0\.0\.1:\d+/}]
    page.current_window.resize_to(375, 667)
    Settings.site_wide_notification = 'Read our closing announcement'
    Settings.site_wide_notification_path = new_user_password_path
    visit new_user_session_path
    banner = find('.flash-notifications [data-site-wide-notification]')
    banner.execute_script('this.getAnimations().forEach(animation => animation.finish())')
    x, y = banner.find('button').evaluate_script(<<~JS)
      (() => {
        const box = this.getBoundingClientRect();
        return [box.left + box.width / 2 - 16, box.top + box.height / 2];
      })()
    JS
    browser = page.driver.browser.page
    browser.command('Input.dispatchTouchEvent', type: 'touchStart', touchPoints: [{ x: x, y: y }])
    browser.command('Input.dispatchTouchEvent', type: 'touchEnd', touchPoints: [])
    expect(page).to have_no_css('[data-site-wide-notification]')
    expect(page).to have_current_path(new_user_session_path)
  end

  it 'remembers dismissal across pages and shows a republication in the same tab', js: true do
    page.driver.url_allowlist = [%r{\Ahttp://127\.0\.0\.1:\d+/}]
    message = 'Scheduled maintenance'
    Settings.site_wide_notification = message
    visit new_user_session_path
    notice = '[data-site-wide-notification]'
    within(notice) { find('button[aria-label="Close site-wide notification"]').click }
    expect(page).to have_no_css(notice)

    visit new_user_password_path
    expect(page).to have_current_path(new_user_password_path)
    expect(page).to have_no_css(notice)

    Settings.site_wide_notification = ''
    Settings.site_wide_notification = message
    page.refresh
    expect(page).to have_css(notice, text: message)
  end

  it 'shows an unchanged saved message again in the same tab', js: true do
    page.driver.url_allowlist = [%r{\Ahttp://127\.0\.0\.1:\d+/}]
    message = 'Scheduled maintenance'
    Settings.site_wide_notification = message
    login_as FactoryBot.create(:admin_user), scope: :user
    visit admin_settings_path
    notice = '[data-site-wide-notification]'
    within(notice) { find('button[aria-label="Close site-wide notification"]').click }
    expect(page).to have_no_css(notice)

    within("form[action='#{admin_setting_path(:site_wide_notification)}']") do
      click_button 'Save'
    end
    expect(page).to have_css(notice, text: message)
  end

  it 'keeps a long pinned notice inside the viewport', js: true do
    page.driver.url_allowlist = [%r{\Ahttp://127\.0\.0\.1:\d+/}]
    page.current_window.resize_to(375, 500)
    Settings.site_wide_notification = 'Scheduled maintenance tonight. ' * 40
    visit new_user_session_path
    expect(page.evaluate_script(<<~JS)).to be(true)
      var notice = document.querySelector('[data-site-wide-notification]');
      var box = notice.getBoundingClientRect();
      return box.height <= window.innerHeight * 0.4 + 1 &&
        box.bottom < window.innerHeight &&
        notice.scrollHeight > notice.clientHeight;
    JS
  end

  it 'shows a published notice when the application script cannot load', js: true do
    page.driver.url_allowlist = [%r{\Ahttp://127\.0\.0\.1:\d+/(?!assets/application[^/]*\.js)}]
    page.current_window.resize_to(375, 500)
    Settings.site_wide_notification = 'Scheduled maintenance tonight. ' * 12
    visit new_user_session_path
    expect(page.evaluate_script('typeof window.jQuery')).to eq('undefined')
    expect(page).to have_css('[data-site-wide-notification]', text: 'Scheduled maintenance tonight.')
    expect(page).to have_no_css('[data-site-wide-notification] button')
    expect(page.evaluate_script(<<~JS)).to be(true)
      document.querySelector('[data-site-wide-notification]').getBoundingClientRect().bottom <=
        document.querySelector('body > .container').getBoundingClientRect().top
    JS
  end

  it 'lets an admin publish a plain-text notice across pages and clear it' do
    login_as FactoryBot.create(:admin_user), scope: :user
    visit admin_settings_path
    expect(page).to have_no_css('[data-site-wide-notification]')

    message = 'Maintenance at 17:00 <em>today</em>'
    within("form[action='#{admin_setting_path(:site_wide_notification)}']") do
      fill_in 'Site-wide notification', with: message
      click_button 'Save'
    end
    expect(page).to have_css('[data-site-wide-notification]', text: message)
    publication = find('[data-site-wide-notification]')['data-site-wide-notification']

    using_session(:visitor) do
      visit new_user_session_path
      expect(find('[data-site-wide-notification]')['data-site-wide-notification']).to eq(publication)
      within('[data-site-wide-notification]') do
        expect(page).to have_text(message)
      end
    end

    visit admin_settings_path
    within("form[action='#{admin_setting_path(:site_wide_notification)}']") do
      fill_in 'Site-wide notification', with: '   '
      click_button 'Save'
    end
    expect(page).to have_no_css('[data-site-wide-notification]')

    within("form[action='#{admin_setting_path(:site_wide_notification)}']") do
      fill_in 'Site-wide notification', with: message
      click_button 'Save'
    end
    expect(find('[data-site-wide-notification]')['data-site-wide-notification']).not_to eq(publication)
  end

  it 'renders a public page with a malformed legacy notice without reading all settings' do
    Settings.create!(var: 'site_wide_notification', value: ['Legacy notice'])
    expect(Settings).not_to receive(:_all_settings)
    visit new_user_session_path
    expect(page.status_code).to eq(200)
    expect(page).to have_no_css('[data-site-wide-notification]')
  end
end
