require "json"

module Plan
  class DemoDataLoader
    LOCAL_PATH = Rails.root.join("config/demo/plan_demo.json")
    REMOTE_TIMEOUT_SECONDS = 5

    def self.call
      new.call
    end

    def call
      payload = remote_payload || local_payload
      normalize(payload)
    end

    private

    def remote_payload
      url = ENV["RETIREMENT_DATA_URL"].to_s.strip
      return nil if url.empty?

      response = HTTParty.get(url, timeout: REMOTE_TIMEOUT_SECONDS)
      return nil unless response.success?

      JSON.parse(response.body)
    rescue StandardError => e
      Rails.logger.warn("Plan::DemoDataLoader remote fetch failed: #{e.class}: #{e.message}")
      nil
    end

    def local_payload
      JSON.parse(File.read(LOCAL_PATH))
    end

    def normalize(payload)
      payload.deep_stringify_keys
    end
  end
end
