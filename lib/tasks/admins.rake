namespace :admins do
  desc 'Upsert admin users from Rails.application.credentials.admins'
  task sync: :environment do
    User.sync_admins!
  end
end
