module Whoop
  class ApiError < StandardError
    attr_reader :status, :body

    def initialize(message = nil, status: nil, body: nil)
      @status = status
      @body = body
      super(message || "WHOOP API error (#{status})")
    end
  end
end
