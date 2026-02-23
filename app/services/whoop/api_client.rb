module Whoop
  class ApiClient
    BASE_URL = "https://api.prod.whoop.com/developer/v2"

    def initialize(whoop_connection: nil, access_token: nil)
      if whoop_connection
        @whoop_connection = whoop_connection
        @access_token = whoop_connection.access_token
      elsif access_token
        @access_token = access_token
      else
        raise ArgumentError, "Provide whoop_connection or access_token"
      end
    end

    def profile
      get("/user/profile/basic")
    end

    def cycles(start_date:, end_date: nil)
      params = { start: start_date.iso8601 }
      params[:end] = end_date.iso8601 if end_date
      paginated_get("/cycle", params)
    end

    def recoveries(start_date:, end_date: nil)
      params = { start: start_date.iso8601 }
      params[:end] = end_date.iso8601 if end_date
      paginated_get("/recovery", params)
    end

    def sleeps(start_date:, end_date: nil)
      params = { start: start_date.iso8601 }
      params[:end] = end_date.iso8601 if end_date
      paginated_get("/activity/sleep", params)
    end

    def workouts(start_date:, end_date: nil)
      params = { start: start_date.iso8601 }
      params[:end] = end_date.iso8601 if end_date
      paginated_get("/activity/workout", params)
    end

    private

    def get(path, params = {})
      ensure_valid_token!
      response = connection.get("#{BASE_URL}#{path}", params)
      response.body
    rescue Faraday::ClientError => e
      raise Whoop::ApiError.new(
        e.message,
        status: e.response&.dig(:status),
        body: e.response&.dig(:body)
      )
    end

    def paginated_get(path, params = {})
      ensure_valid_token!
      records = []
      next_token = nil

      loop do
        request_params = params.dup
        request_params[:nextToken] = next_token if next_token

        response = connection.get("#{BASE_URL}#{path}", request_params)
        body = response.body

        records.concat(body[:records] || [])

        next_token = body[:next_token]
        break if next_token.nil?
      end

      records
    rescue Faraday::ClientError => e
      raise Whoop::ApiError.new(
        e.message,
        status: e.response&.dig(:status),
        body: e.response&.dig(:body)
      )
    end

    def ensure_valid_token!
      return unless @whoop_connection
      return unless @whoop_connection.token_expiring_soon?

      oauth = Whoop::OAuthService.new
      tokens = oauth.refresh_token!(@whoop_connection)
      @access_token = tokens[:access_token]
      @connection = nil
    end

    def connection
      @connection ||= Faraday.new do |f|
        f.request :json
        f.response :json, parser_options: { symbolize_names: true }
        f.request :retry, max: 3, interval: 1, backoff_factor: 2,
                          retry_statuses: [429, 500, 502, 503, 504]
        f.response :raise_error
        f.headers["Authorization"] = "Bearer #{@access_token}"
      end
    end
  end
end
