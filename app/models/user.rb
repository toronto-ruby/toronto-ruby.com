class User < ApplicationRecord
  has_secure_password
  has_secure_token :session_token

  encrypts :password_digest
  encrypts :session_token, deterministic: true

  normalizes :username, with: ->(v) { v.to_s.strip.downcase }

  validates :username, presence: true, uniqueness: true

  # Upserts the admins listed in the encrypted credentials. Outside production a
  # missing list falls back to trbadmin, so a fresh checkout can sign in.
  def self.sync_admins!
    admins = Rails.application.credentials.admins ||
             (Rails.env.production? ? raise('admins missing from credentials') : [{ username: 'trbadmin', password: 'admin' }])

    admins.each do |attrs|
      user = find_or_initialize_by(username: attrs[:username])
      user.password = attrs[:password]
      user.save!
    end
  end
end
