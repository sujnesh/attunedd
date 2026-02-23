FactoryBot.define do
  factory :whoop_connection do
    user
    whoop_user_id { SecureRandom.uuid }
    access_token { "test_access_token" }
    refresh_token { "test_refresh_token" }
    access_token_expires_at { 1.hour.from_now }
    scopes { "read:recovery read:cycles read:sleep read:workout read:profile" }
    status { :connected }
  end
end
