module Whoop
  class OAuthService
    AUTH_URL = "https://api.prod.whoop.com/oauth/oauth2/auth"
    TOKEN_URL = "https://api.prod.whoop.com/oauth/oauth2/token"
    SCOPES = "read:recovery read:cycles read:sleep read:workout read:profile read:body_measurement"

    def authorize_url(state:)
      params = {
        client_id: client_id,
        redirect_uri: redirect_uri,
        response_type: "code",
        scope: SCOPES,
        state: state
      }
      "#{AUTH_URL}?#{params.to_query}"
    end

    def exchange_code(code:)
      response = token_connection.post(TOKEN_URL) do |req|
        req.body = {
          grant_type: "authorization_code",
          code: code,
          client_id: client_id,
          client_secret: client_secret,
          redirect_uri: redirect_uri
        }
      end

      parse_token_response(response)
    end

    def refresh_token!(whoop_connection)
      response = token_connection.post(TOKEN_URL) do |req|
        req.body = {
          grant_type: "refresh_token",
          refresh_token: whoop_connection.refresh_token,
          client_id: client_id,
          client_secret: client_secret
        }
      end

      tokens = parse_token_response(response)

      whoop_connection.update!(
        access_token: tokens[:access_token],
        refresh_token: tokens[:refresh_token],
        access_token_expires_at: Time.current + tokens[:expires_in].to_i.seconds,
        scopes: tokens[:scope]
      )

      tokens
    end

    private

    def client_id
      ENV.fetch("WHOOP_CLIENT_ID")
    end

    def client_secret
      ENV.fetch("WHOOP_CLIENT_SECRET")
    end

    def redirect_uri
      ENV.fetch("WHOOP_REDIRECT_URI")
    end

    def token_connection
      Faraday.new do |f|
        f.request :url_encoded
        f.response :json, parser_options: { symbolize_names: true }
        f.response :raise_error
      end
    end

    def parse_token_response(response)
      body = response.body
      {
        access_token: body[:access_token],
        refresh_token: body[:refresh_token],
        expires_in: body[:expires_in],
        scope: body[:scope]
      }
    end
  end
end
