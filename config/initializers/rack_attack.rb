class Rack::Attack
  # Throttle login/register attempts to 5 requests per 20 seconds per IP
  throttle("auth/ip", limit: 5, period: 20.seconds) do |req|
    if req.path.start_with?("/api/auth/") && req.post?
      req.ip
    end
  end

  # Throttle all API requests to 60 per minute per token
  throttle("api/token", limit: 60, period: 1.minute) do |req|
    if req.path.start_with?("/api/")
      req.get_header("HTTP_AUTHORIZATION")&.delete_prefix("Bearer ")
    end
  end

  self.throttled_responder = lambda do |_env|
    [429, { "Content-Type" => "application/json" }, [{ error: "Rate limit exceeded. Try again later." }.to_json]]
  end
end
